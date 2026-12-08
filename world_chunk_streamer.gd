@tool
extends Node3D
class_name WorldChunkStreamer

@export_tool_button("Refresh Editor Preview") var refresh_editor_button = _build_editor_preview

@export_group("Streaming")
@export var chunk_size: float = 64.0
@export_range(2, 6) var view_radius_chunks: int = 3
@export_range(1, 2) var collision_radius_chunks: int = 1
@export_range(1, 4) var max_chunks_applied_per_frame: int = 2
@export_range(2, 12) var editor_preview_radius_chunks: int = 11
@export var player_path: NodePath = NodePath("../ProtoController")

@export_group("World Generation")
@export var world_seed: int = 42
@export var world_size: float = 1500.0
@export var water_level: float = -3.2

@export_group("Biome Presets")
@export var forest_settings: BiomeSettings = preload("res://biomes/forest_biome.tres")
@export var snow_settings: BiomeSettings = preload("res://biomes/snow_biome.tres")
@export var desert_settings: BiomeSettings = preload("res://biomes/desert_biome.tres")
@export var plains_settings: BiomeSettings = preload("res://biomes/plains_biome.tres")

var _active_chunks: Dictionary = {}      # Vector2i -> Dictionary {node, lod, has_col}
var _pending_coords: Dictionary = {}     # Vector2i -> bool (in worker queue)
var _completed_queue: Array[Dictionary] = []
var _queue_mutex := Mutex.new()
var _last_player_chunk := Vector2i(999999, 999999)
var _shared_terrain_mat: StandardMaterial3D
var _shared_water_mat: ShaderMaterial


func _ready() -> void:
	_shared_terrain_mat = WorldBiomeMath.build_shared_terrain_material(world_seed, 0.94)
	_shared_water_mat = WorldBiomeMath.build_water_material()
	_prewarm_meshes()

	if Engine.is_editor_hint():
		_build_editor_preview()
		return

	# Preload the immediate 3x3 around spawn synchronously so player never falls on frame 1
	var p_pos := _get_player_pos()
	var pc := _world_to_chunk(p_pos)
	_last_player_chunk = pc
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(pc.x + dx, pc.y + dz)
			var payload := _build_chunk_data(c, 0, true)
			_apply_chunk_payload(payload)

	_update_streaming(pc)


func _build_editor_preview() -> void:
	for coord in _active_chunks.keys():
		var info: Dictionary = _active_chunks[coord]
		var n: Node3D = info["node"]
		if is_instance_valid(n):
			n.queue_free()
	_active_chunks.clear()
	_last_player_chunk = Vector2i.ZERO

	var pc := _world_to_chunk(_get_player_pos())
	var r := editor_preview_radius_chunks
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(dx, dz)
			var near_spawn := maxi(absi(dx - pc.x), absi(dz - pc.y)) <= 2
			var payload := _build_chunk_data(c, 0 if near_spawn else 2, false)
			_apply_chunk_payload(payload)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# Apply at most N completed chunks per frame to avoid main-thread hitches
	var applied := 0
	while applied < max_chunks_applied_per_frame:
		var payload: Dictionary = {}
		_queue_mutex.lock()
		if not _completed_queue.is_empty():
			payload = _completed_queue.pop_front()
		_queue_mutex.unlock()
		if payload.is_empty():
			break
		_apply_chunk_payload(payload)
		applied += 1

	var pc := _world_to_chunk(_get_player_pos())
	if pc != _last_player_chunk:
		_last_player_chunk = pc
		_update_streaming(pc)


func _get_player_pos() -> Vector3:
	var player := get_node_or_null(player_path) as Node3D
	if player != null:
		return player.global_position
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		return cam.global_position
	return Vector3.ZERO


func _world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / chunk_size), roundi(pos.z / chunk_size))


func _update_streaming(pc: Vector2i) -> void:
	var needed: Dictionary = {}
	var requests: Array[Dictionary] = []

	for dz in range(-view_radius_chunks, view_radius_chunks + 1):
		for dx in range(-view_radius_chunks, view_radius_chunks + 1):
			var dist := maxi(absi(dx), absi(dz))
			var coord := Vector2i(pc.x + dx, pc.y + dz)
			needed[coord] = true

			var target_lod := 0 if dist <= 1 else (1 if dist == 2 else 2)
			var want_col := dist <= collision_radius_chunks

			if _active_chunks.has(coord):
				var info: Dictionary = _active_chunks[coord]
				if info["lod"] == target_lod and info["has_col"] == want_col:
					continue
			if _pending_coords.has(coord):
				continue

			requests.append({"coord": coord, "lod": target_lod, "col": want_col, "dist": dist})

	# Unload chunks outside view radius
	var to_remove: Array[Vector2i] = []
	for coord in _active_chunks.keys():
		if not needed.has(coord):
			to_remove.append(coord)
	for coord in to_remove:
		var info: Dictionary = _active_chunks[coord]
		var node: Node3D = info["node"]
		if is_instance_valid(node):
			node.queue_free()
		_active_chunks.erase(coord)

	# Sort closest chunks first so near terrain always loads before far terrain
	requests.sort_custom(func(a, b): return a["dist"] < b["dist"])
	for req in requests:
		var coord: Vector2i = req["coord"]
		_pending_coords[coord] = true
		var lod: int = req["lod"]
		var want_col: bool = req["col"]
		WorkerThreadPool.add_task(func():
			var payload := _build_chunk_data(coord, lod, want_col)
			_queue_mutex.lock()
			_completed_queue.append(payload)
			_queue_mutex.unlock()
		)


func _build_chunk_data(coord: Vector2i, lod: int, want_col: bool) -> Dictionary:
	var math := WorldBiomeMath.new(world_seed, world_size, water_level)
	var res := 32 if lod == 0 else (16 if lod == 1 else 8)
	var half := chunk_size * 0.5
	var step := chunk_size / float(res)
	var cx_world := float(coord.x) * chunk_size
	var cz_world := float(coord.y) * chunk_size

	var grid_w := res + 3
	var heights := PackedFloat32Array()
	heights.resize(grid_w * grid_w)
	for gz in range(grid_w):
		var wz := cz_world - half + (gz - 1) * step
		for gx in range(grid_w):
			var wx := cx_world - half + (gx - 1) * step
			heights[gz * grid_w + gx] = math.get_height(wx, wz)

	var vert_count := (res + 1) * (res + 1)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var map_data := PackedFloat32Array()
	var river_masks := PackedFloat32Array()
	verts.resize(vert_count)
	normals.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)
	map_data.resize(vert_count)
	river_masks.resize(vert_count)

	var inv_2step := 2.0 * step
	var idx := 0
	for iz in range(res + 1):
		var lz := -half + iz * step
		var wz := cz_world + lz
		var gz := iz + 1
		for ix in range(res + 1):
			var lx := -half + ix * step
			var wx := cx_world + lx
			var gx := ix + 1
			var g_idx := gz * grid_w + gx

			var y := heights[g_idx]
			var n := Vector3(
				heights[g_idx - 1] - heights[g_idx + 1],
				inv_2step,
				heights[g_idx - grid_w] - heights[g_idx + grid_w]
			).normalized()

			var data := math.sample(wx, wz)
			verts[idx] = Vector3(lx, y, lz)
			normals[idx] = n
			uvs[idx] = Vector2(float(ix) / float(res), float(iz) / float(res))
			map_data[idx] = y
			river_masks[idx] = data["river_mask"]
			colors[idx] = math.get_vertex_color(data, n)
			idx += 1

	var indices := PackedInt32Array()
	indices.resize(res * res * 6)
	var water_indices := PackedInt32Array()
	var ptr := 0
	var row := res + 1
	for iz in range(res):
		for ix in range(res):
			var v00 := iz * row + ix
			var v10 := v00 + 1
			var v01 := v00 + row
			var v11 := v01 + 1
			indices[ptr] = v00; indices[ptr + 1] = v10; indices[ptr + 2] = v11
			indices[ptr + 3] = v00; indices[ptr + 4] = v11; indices[ptr + 5] = v01
			ptr += 6

			if maxf(maxf(river_masks[v00], river_masks[v10]), maxf(river_masks[v01], river_masks[v11])) > 0.25:
				water_indices.append_array(PackedInt32Array([v00, v10, v11, v00, v11, v01]))

	var water_verts := PackedVector3Array()
	if not water_indices.is_empty():
		water_verts.resize(vert_count)
		for wi in range(vert_count):
			water_verts[wi] = Vector3(verts[wi].x, water_level, verts[wi].z)

	# Compute deterministic prop transforms off the main thread
	var prop_batches := _build_prop_batches(math, coord, cx_world, cz_world, lod, want_col)

	return {
		"coord": coord,
		"lod": lod,
		"want_col": want_col,
		"res": res,
		"step": step,
		"cx": cx_world,
		"cz": cz_world,
		"verts": verts,
		"normals": normals,
		"uvs": uvs,
		"colors": colors,
		"indices": indices,
		"map_data": map_data,
		"water_verts": water_verts,
		"water_indices": water_indices,
		"prop_batches": prop_batches,
	}


func _build_prop_batches(
	math: WorldBiomeMath, coord: Vector2i, cx: float, cz: float, lod: int, want_col: bool
) -> Array[Dictionary]:
	var batches: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ (coord.x * 73856093) ^ (coord.y * 19349663)

	var area_scale := (chunk_size * chunk_size) / (250.0 * 250.0)
	var half := chunk_size * 0.49
	var center_data := math.sample(cx, cz)

	var biome_entries := [
		{"key": "w_forest", "settings": forest_settings},
		{"key": "w_snow", "settings": snow_settings},
		{"key": "w_desert", "settings": desert_settings},
		{"key": "w_plains", "settings": plains_settings},
	]

	var occupied: Array[Vector2] = []
	var noise_cache: Dictionary = {}

	for b_entry in biome_entries:
		var b_key: String = b_entry["key"]
		var b_weight: float = center_data.get(b_key, 0.0)
		var bs: BiomeSettings = b_entry["settings"]
		if bs == null or b_weight < 0.05:
			continue

		for layer in bs.prop_layers:
			if layer == null or layer.count <= 0 or layer.assets.is_empty():
				continue
			# LOD filtering: far chunks only keep trees; mid chunks keep trees, rocks & bushes
			if lod == 2 and layer.collision_type != "tree":
				continue
			if lod == 1 and layer.collision_type == "none" and not ("Bush" in layer.layer_name):
				continue

			var scaled_count := int(roundf(float(layer.count) * area_scale * clampf(b_weight * 1.15, 0.0, 1.0)))
			if scaled_count <= 0:
				continue

			var c_noise: FastNoiseLite = null
			if layer.cluster_frequency > 0.0:
				var n_key := "%s_%.4f_%d" % [b_key, layer.cluster_frequency, layer.seed_offset]
				if noise_cache.has(n_key):
					c_noise = noise_cache[n_key]
				else:
					c_noise = FastNoiseLite.new()
					c_noise.seed = world_seed + layer.seed_offset
					c_noise.frequency = layer.cluster_frequency
					c_noise.fractal_octaves = 2
					noise_cache[n_key] = c_noise

			var asset_xforms: Array = []
			asset_xforms.resize(layer.assets.size())
			for i in range(layer.assets.size()):
				asset_xforms[i] = [] as Array[Transform3D]

			var col_xforms: Array[Transform3D] = []
			var col_assets: Array[String] = []
			var spacing_sq := layer.spacing * layer.spacing
			var clear_sq := layer.clear_radius * layer.clear_radius
			var placed := 0
			var tries := 0
			var max_tries := scaled_count * (14 if layer.min_river_mask > 0.0 else 5)

			while placed < scaled_count and tries < max_tries:
				tries += 1
				var lx := rng.randf_range(-half, half)
				var lz := rng.randf_range(-half, half)
				var wx := cx + lx
				var wz := cz + lz
				var p2 := Vector2(lx, lz)

				if layer.clear_radius > 0.0 and Vector2(wx, wz).length_squared() < clear_sq:
					continue
				if not layer.ignore_paths and math.is_near_landmark_or_path(wx, wz):
					continue
				if c_noise != null:
					if c_noise.get_noise_2d(wx, wz) < layer.cluster_threshold and rng.randf() > 0.12:
						continue

				var data := math.sample(wx, wz)
				if rng.randf() > data.get(b_key, 0.0):
					continue
				# Keep Snow and Forest mountains free of blocking rocks so sides & middle are traversable
				if layer.collision_type == "rock" and (b_key == "w_snow" or b_key == "w_forest"):
					if data.get("interior_mountain", 0.0) > 0.08 or data.get("mountain_mask", 0.0) > 0.12:
						continue
				var y: float = data["y"]
				if y < water_level + layer.above_water_offset or y > layer.max_elevation:
					continue
				if layer.min_river_mask > 0.0 and data["river_mask"] < layer.min_river_mask:
					continue

				var normal := math.get_normal(wx, wz)
				if normal.y < layer.min_normal_y:
					continue
				if layer.spacing >= 2.0 and WorldPropScatterer._too_close(p2, occupied, spacing_sq):
					continue

				var pick := rng.randi_range(0, layer.assets.size() - 1)
				var sc := rng.randf_range(layer.min_scale, layer.max_scale)
				var up := Vector3.UP.lerp(normal, layer.slope_align).normalized()
				var prop_basis := Basis(Quaternion(Vector3.UP, up) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))).scaled(Vector3.ONE * sc)
				var xform := Transform3D(prop_basis, Vector3(lx, y - layer.y_sink, lz))

				(asset_xforms[pick] as Array[Transform3D]).append(xform)
				if want_col and layer.collision_type != "none":
					col_xforms.append(xform)
					col_assets.append(layer.assets[pick])
				if layer.spacing >= 2.0:
					occupied.append(p2)
				placed += 1

			batches.append({
				"layer_name": layer.layer_name,
				"assets": layer.assets,
				"asset_xforms": asset_xforms,
				"snow_tint": layer.snow_tint,
				"cast_shadows": layer.cast_shadows and lod == 0,
				"vis_end": layer.visibility_end,
				"collision_type": layer.collision_type,
				"col_xforms": col_xforms,
				"col_assets": col_assets,
			})

	return batches


func _apply_chunk_payload(payload: Dictionary) -> void:
	var coord: Vector2i = payload["coord"]
	_pending_coords.erase(coord)

	# Check if chunk was already scrolled out of view while building
	var pc := _last_player_chunk
	var limit := editor_preview_radius_chunks if Engine.is_editor_hint() else view_radius_chunks
	if maxi(absi(coord.x - pc.x), absi(coord.y - pc.y)) > limit:
		return

	if _active_chunks.has(coord):
		var old_info: Dictionary = _active_chunks[coord]
		var old_node: Node3D = old_info["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()

	var chunk_node := Node3D.new()
	chunk_node.name = "Chunk_%d_%d" % [coord.x, coord.y]
	chunk_node.position = Vector3(payload["cx"], 0.0, payload["cz"])
	add_child(chunk_node)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = payload["verts"]
	arrays[Mesh.ARRAY_NORMAL] = payload["normals"]
	arrays[Mesh.ARRAY_TEX_UV] = payload["uvs"]
	arrays[Mesh.ARRAY_COLOR] = payload["colors"]
	arrays[Mesh.ARRAY_INDEX] = payload["indices"]

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _shared_terrain_mat
	chunk_node.add_child(mi)

	if payload["want_col"]:
		var body := StaticBody3D.new()
		body.name = "TerrainCol"
		var shape := HeightMapShape3D.new()
		shape.map_width = int(payload["res"]) + 1
		shape.map_depth = int(payload["res"]) + 1
		shape.map_data = payload["map_data"]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.scale = Vector3(payload["step"], 1.0, payload["step"])
		body.add_child(col)
		chunk_node.add_child(body)

	var w_indices: PackedInt32Array = payload["water_indices"]
	if not w_indices.is_empty():
		var w_verts: PackedVector3Array = payload["water_verts"]
		var w_norms := PackedVector3Array()
		w_norms.resize(w_verts.size())
		w_norms.fill(Vector3.UP)
		var w_arr := []
		w_arr.resize(Mesh.ARRAY_MAX)
		w_arr[Mesh.ARRAY_VERTEX] = w_verts
		w_arr[Mesh.ARRAY_NORMAL] = w_norms
		w_arr[Mesh.ARRAY_INDEX] = w_indices
		var w_mesh := ArrayMesh.new()
		w_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w_arr)
		var water := MeshInstance3D.new()
		water.name = "RiverWater"
		water.mesh = w_mesh
		water.material_override = _shared_water_mat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk_node.add_child(water)

	# Apply MultiMesh prop batches
	var batches: Array[Dictionary] = payload["prop_batches"]
	for batch in batches:
		var assets: Array = batch["assets"]
		var asset_xforms: Array = batch["asset_xforms"]
		var snow_tint: bool = batch["snow_tint"]
		var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch["cast_shadows"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var vis_end: float = batch["vis_end"]

		for a_idx in range(assets.size()):
			var xforms: Array[Transform3D] = asset_xforms[a_idx]
			if xforms.is_empty():
				continue
			var entries := WorldPropScatterer._get_mesh_entries(WorldPropScatterer.NATURE_DIR + assets[a_idx], snow_tint)
			for e_idx in range(entries.size()):
				var entry: Dictionary = entries[e_idx]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = entry["mesh"]
				mm.instance_count = xforms.size()
				var local_xform: Transform3D = entry["transform"]
				for i in range(xforms.size()):
					mm.set_instance_transform(i, xforms[i] * local_xform)

				var mm_inst := MultiMeshInstance3D.new()
				mm_inst.name = "%s_%d_%d" % [batch["layer_name"], a_idx, e_idx]
				mm_inst.multimesh = mm
				mm_inst.cast_shadow = shadow_mode
				mm_inst.visibility_range_end = vis_end + chunk_size * 0.7
				mm_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				chunk_node.add_child(mm_inst)

		var col_xforms: Array[Transform3D] = batch["col_xforms"]
		if not col_xforms.is_empty():
			var col_assets: Array[String] = batch["col_assets"]
			var c_body := StaticBody3D.new()
			c_body.name = batch["layer_name"] + "_Col"
			chunk_node.add_child(c_body)
			for i in range(col_xforms.size()):
				var entries := WorldPropScatterer._get_mesh_entries(WorldPropScatterer.NATURE_DIR + col_assets[i], snow_tint)
				WorldPropScatterer._append_collider(c_body, col_xforms[i], batch["collision_type"], entries, WorldPropScatterer.NATURE_DIR + col_assets[i])

	_active_chunks[coord] = {
		"node": chunk_node,
		"lod": payload["lod"],
		"has_col": payload["want_col"],
	}


func _prewarm_meshes() -> void:
	for bs in [forest_settings, snow_settings, desert_settings, plains_settings]:
		if bs == null:
			continue
		for layer in bs.prop_layers:
			if layer == null:
				continue
			for f in layer.assets:
				WorldPropScatterer._get_mesh_entries(WorldPropScatterer.NATURE_DIR + f, layer.snow_tint)

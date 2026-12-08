@tool
class_name WorldPropScatterer
extends RefCounted

const NATURE_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

static var _scene_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _rock_shape_cache: Dictionary = {}


static func scatter_chunked(
	parent: Node3D,
	math: WorldBiomeMath,
	rng: RandomNumberGenerator,
	world_offset: Vector2,
	world_size: float,
	water_level: float,
	label: String,
	files: Array[String],
	target_count: int,
	cfg: Dictionary,
	occupied_out: Array[Vector2] = []
) -> void:
	if target_count <= 0 or files.is_empty():
		return

	var variant_meshes: Array = []
	var valid_names: Array[String] = []
	var snow_tint: bool = cfg.get("snow_tint", false)

	for file_name in files:
		var entries := _get_mesh_entries(NATURE_DIR + file_name, snow_tint)
		if not entries.is_empty():
			variant_meshes.append(entries)
			valid_names.append(file_name)

	if variant_meshes.is_empty():
		return

	var chunk_grid: int = cfg.get("chunk_grid", 4)
	var chunk_count := chunk_grid * chunk_grid
	var half := world_size * 0.48
	var chunk_step := (half * 2.0) / float(chunk_grid)

	# buckets[chunk_idx][variant_idx] -> Array[Transform3D]
	var buckets: Array = []
	buckets.resize(chunk_count)
	for c in range(chunk_count):
		var v_arr: Array = []
		v_arr.resize(variant_meshes.size())
		for v in range(variant_meshes.size()):
			v_arr[v] = [] as Array[Transform3D]
		buckets[c] = v_arr

	# Randomized per-variant weights if requested
	var weights: Array[float] = []
	var weight_sum := 0.0
	var randomize_weights: bool = cfg.get("randomize_weights", false)
	for _i in range(variant_meshes.size()):
		var w := rng.randf_range(0.35, 1.65) if randomize_weights else 1.0
		weights.append(w)
		weight_sum += w

	var min_ny: float = cfg.get("min_ny", 0.75)
	var min_s: float = cfg.get("min_s", 0.8)
	var max_s: float = cfg.get("max_s", 1.3)
	var sink: float = cfg.get("sink", 0.1)
	var align: float = cfg.get("align", 0.2)
	var spacing: float = cfg.get("spacing", 0.0)
	var spacing_sq := spacing * spacing
	var min_y: float = cfg.get("min_y", water_level + 0.40)
	var max_y: float = cfg.get("max_y", 100.0)
	var min_river: float = cfg.get("min_river", -1.0)
	var clear_radius: float = cfg.get("clear_radius", 0.0)
	var clear_sq := clear_radius * clear_radius
	var cluster_noise: FastNoiseLite = cfg.get("cluster_noise", null)
	var cluster_threshold: float = cfg.get("cluster_threshold", -1.0)
	var col_type: String = cfg.get("collision", "none")

	var col_transforms: Array[Transform3D] = []
	var col_variants: Array[int] = []

	var placed := 0
	var tries := 0
	var max_tries := target_count * (16 if min_river > 0.0 else 6)

	while placed < target_count and tries < max_tries:
		tries += 1
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var wx := world_offset.x + lx
		var wz := world_offset.y + lz
		var p2 := Vector2(lx, lz)

		if clear_radius > 0.0 and Vector2(wx, wz).length_squared() < clear_sq:
			continue

		if not cfg.get("ignore_paths", false) and math.is_near_landmark_or_path(wx, wz):
			continue

		if cluster_noise != null:
			var n_val := cluster_noise.get_noise_2d(wx, wz)
			if n_val < cluster_threshold and rng.randf() > 0.12:
				continue

		var data := math.sample(wx, wz)
		var y: float = data["y"]
		if y < min_y or y > max_y:
			continue
		if min_river > 0.0 and data["river_mask"] < min_river:
			continue

		var normal := math.get_normal(wx, wz)
		if normal.y < min_ny:
			continue
		if spacing > 0.0 and _too_close(p2, occupied_out, spacing_sq):
			continue

		var pick := _pick_weighted(rng, weights, weight_sum)
		var sc := rng.randf_range(min_s, max_s)
		var up := Vector3.UP.lerp(normal, align).normalized()
		var prop_basis := Basis(Quaternion(Vector3.UP, up) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))).scaled(Vector3.ONE * sc)
		var xform := Transform3D(prop_basis, Vector3(lx, y - sink, lz))

		var cx := clampi(int((lx + half) / chunk_step), 0, chunk_grid - 1)
		var cz := clampi(int((lz + half) / chunk_step), 0, chunk_grid - 1)
		var c_idx := cz * chunk_grid + cx

		(buckets[c_idx][pick] as Array[Transform3D]).append(xform)

		if col_type != "none":
			col_transforms.append(xform)
			col_variants.append(pick)
		if spacing > 0.0:
			occupied_out.append(p2)
		placed += 1

	var container := Node3D.new()
	container.name = label
	parent.add_child(container)

	var cast_shadows: bool = cfg.get("cast_shadows", false)
	var vis_end: float = cfg.get("vis_end", 100.0)
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for c_idx in range(chunk_count):
		var chunk_has_any := false
		for v_idx in range(variant_meshes.size()):
			var xforms: Array[Transform3D] = buckets[c_idx][v_idx]
			if xforms.is_empty():
				continue
			chunk_has_any = true
			var entries: Array[Dictionary] = variant_meshes[v_idx]
			for e_idx in range(entries.size()):
				var entry: Dictionary = entries[e_idx]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = entry["mesh"]
				mm.instance_count = xforms.size()
				var local_xform: Transform3D = entry["transform"]
				for t_idx in range(xforms.size()):
					mm.set_instance_transform(t_idx, xforms[t_idx] * local_xform)

				var mm_inst := MultiMeshInstance3D.new()
				mm_inst.name = "%s_c%d_v%d_%d" % [label, c_idx, v_idx, e_idx]
				mm_inst.multimesh = mm
				mm_inst.cast_shadow = shadow_mode
				mm_inst.visibility_range_end = vis_end + chunk_step * 0.7
				mm_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				container.add_child(mm_inst)
		if not chunk_has_any:
			continue

	if col_type != "none" and not col_transforms.is_empty():
		var body := StaticBody3D.new()
		body.name = label + "_Colliders"
		container.add_child(body)
		for i in range(col_transforms.size()):
			_append_collider(body, col_transforms[i], col_type, variant_meshes[col_variants[i]], NATURE_DIR + valid_names[col_variants[i]])


static func _pick_weighted(rng: RandomNumberGenerator, weights: Array[float], weight_sum: float) -> int:
	var r := rng.randf_range(0.0, weight_sum)
	var acc := 0.0
	for i in range(weights.size()):
		acc += weights[i]
		if r <= acc:
			return i
	return weights.size() - 1


static func _too_close(p: Vector2, arr: Array[Vector2], dist_sq: float) -> bool:
	for o in arr:
		if p.distance_squared_to(o) < dist_sq:
			return true
	return false


static func _append_collider(body: StaticBody3D, xform: Transform3D, col_type: String, entries: Array[Dictionary], path_key: String) -> void:
	if col_type == "tree":
		var sc := xform.basis.get_scale().x
		var col_shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.42 * sc
		cyl.height = 4.0 * sc
		col_shape.shape = cyl
		col_shape.position = xform.origin + Vector3(0.0, 2.0 * sc, 0.0)
		body.add_child(col_shape)
	elif col_type == "rock":
		for e_idx in range(entries.size()):
			var entry: Dictionary = entries[e_idx]
			var key := "%s#%d" % [path_key, e_idx]
			var shape: Shape3D = _rock_shape_cache.get(key, null)
			if shape == null:
				var mesh: Mesh = entry["mesh"]
				shape = mesh.create_convex_shape()
				_rock_shape_cache[key] = shape
			if shape != null:
				var col_shape := CollisionShape3D.new()
				col_shape.shape = shape
				col_shape.transform = xform * (entry["transform"] as Transform3D)
				body.add_child(col_shape)


static func _get_mesh_entries(path: String, snow_tint: bool) -> Array[Dictionary]:
	var cache_key := path + ("|snow" if snow_tint else "")
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key] as Array[Dictionary]

	var result: Array[Dictionary] = []
	var scene := _get_scene(path)
	if scene == null:
		_mesh_cache[cache_key] = result
		return result

	var root := scene.instantiate()
	_collect_meshes(root, Transform3D.IDENTITY, result, snow_tint)
	root.queue_free()
	_mesh_cache[cache_key] = result
	return result


static func _collect_meshes(node: Node, parent_xform: Transform3D, out: Array[Dictionary], snow_tint: bool) -> void:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var mesh_to_use := _make_toon_mesh(mi.mesh)
			if snow_tint:
				mesh_to_use = _make_snow_tinted_mesh(mesh_to_use)
			out.append({"mesh": mesh_to_use, "transform": xform})
	for child in node.get_children():
		_collect_meshes(child, xform, out, snow_tint)


static func _make_toon_mesh(src: Mesh) -> Mesh:
	var dup := src.duplicate() as Mesh
	for i in range(dup.get_surface_count()):
		var mat := dup.surface_get_material(i)
		if mat is BaseMaterial3D:
			var m := mat.duplicate() as BaseMaterial3D
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.roughness = 0.3
			dup.surface_set_material(i, m)
	return dup


static func _make_snow_tinted_mesh(src: Mesh) -> Mesh:
	var dup := src.duplicate(false) as Mesh
	for s_idx in range(dup.get_surface_count()):
		var mat := dup.surface_get_material(s_idx)
		if mat is StandardMaterial3D:
			var sm := mat.duplicate() as StandardMaterial3D
			# Tint foliage/bark slightly toward cool frost white
			sm.albedo_color = sm.albedo_color.lerp(Color(0.84, 0.91, 0.98), 0.52)
			dup.surface_set_material(s_idx, sm)
	return dup


static func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res as PackedScene
	return null

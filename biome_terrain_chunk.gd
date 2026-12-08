@tool
class_name BiomeTerrainChunk
extends Node3D

@export_tool_button("Generate / Refresh Biome") var generate_button = _generate_world

@export_group("Biome Data")
@export var biome_settings: BiomeSettings:
	set(v):
		biome_settings = v
		if is_node_ready():
			_generate_world()

@export_group("World Alignment")
@export var world_size: float = 250.0:
	set(v):
		world_size = maxf(20.0, v)
		if is_node_ready():
			_generate_world()
@export var world_seed: int = 42:
	set(v):
		world_seed = v
		if is_node_ready():
			_generate_world()
@export var water_level: float = -3.2:
	set(v):
		water_level = v
		if is_node_ready():
			_generate_world()
@export var biome_grid_coord: Vector2i = Vector2i.ZERO:
	set(v):
		biome_grid_coord = v
		if is_node_ready():
			_generate_world()
@export_range(32, 180) var terrain_resolution: int = 84:
	set(v):
		terrain_resolution = clampi(v, 32, 180)
		if is_node_ready():
			_generate_world()
@export var scatter_nature_assets: bool = true:
	set(v):
		scatter_nature_assets = v
		if is_node_ready():
			_generate_world()
@export var create_environment: bool = false:
	set(v):
		create_environment = v
		if is_node_ready():
			_generate_world()

var _math: WorldBiomeMath
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_generate_world()


func _world_offset() -> Vector2:
	return Vector2(biome_grid_coord) * world_size


func get_terrain_height(x: float, z: float) -> float:
	if _math == null:
		_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	var offset := _world_offset()
	return _math.get_height(offset.x + x, offset.y + z)


func _generate_world() -> void:
	position = Vector3(biome_grid_coord.x * world_size, 0.0, biome_grid_coord.y * world_size)

	var old := get_node_or_null("_GeneratedBiome")
	if old != null:
		remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "_GeneratedBiome"
	add_child(root)

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	var s_off := biome_settings.seed_offset if biome_settings != null else 0
	_rng.seed = world_seed + s_off

	if create_environment:
		_setup_standalone_environment(root)

	_create_terrain_and_water(root)
	if scatter_nature_assets and biome_settings != null:
		_scatter_from_settings(root)


func _create_terrain_and_water(parent: Node3D) -> void:
	var static_body := StaticBody3D.new()
	static_body.name = "Terrain"
	parent.add_child(static_body)

	var res := terrain_resolution
	var half := world_size * 0.5
	var step := world_size / float(res)
	var offset := _world_offset()
	var grid_w := res + 3

	var heights := PackedFloat32Array()
	heights.resize(grid_w * grid_w)
	for gz in range(grid_w):
		var wz := offset.y - half + (gz - 1) * step
		for gx in range(grid_w):
			var wx := offset.x - half + (gx - 1) * step
			heights[gz * grid_w + gx] = _math.get_height(wx, wz)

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
		var wz := offset.y + lz
		var gz := iz + 1
		for ix in range(res + 1):
			var lx := -half + ix * step
			var wx := offset.x + lx
			var gx := ix + 1
			var g_idx := gz * grid_w + gx

			var y := heights[g_idx]
			var n := Vector3(
				heights[g_idx - 1] - heights[g_idx + 1],
				inv_2step,
				heights[g_idx - grid_w] - heights[g_idx + grid_w]
			).normalized()

			var data := _math.sample(wx, wz)
			verts[idx] = Vector3(lx, y, lz)
			normals[idx] = n
			uvs[idx] = Vector2(float(ix) / float(res), float(iz) / float(res))
			map_data[idx] = y
			river_masks[idx] = data["river_mask"]
			colors[idx] = _math.get_vertex_color(data, n)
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

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var roughness := biome_settings.terrain_roughness if biome_settings != null else 0.94
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = WorldBiomeMath.build_shared_terrain_material(world_seed, roughness)
	static_body.add_child(mesh_instance)

	var shape := HeightMapShape3D.new()
	shape.map_width = res + 1
	shape.map_depth = res + 1
	shape.map_data = map_data
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(step, 1.0, step)
	static_body.add_child(col)

	if not water_indices.is_empty():
		var w_verts := PackedVector3Array()
		var w_norms := PackedVector3Array()
		w_verts.resize(vert_count)
		w_norms.resize(vert_count)
		for i in range(vert_count):
			w_verts[i] = Vector3(verts[i].x, water_level, verts[i].z)
			w_norms[i] = Vector3.UP
		var w_arr := []
		w_arr.resize(Mesh.ARRAY_MAX)
		w_arr[Mesh.ARRAY_VERTEX] = w_verts
		w_arr[Mesh.ARRAY_NORMAL] = w_norms
		w_arr[Mesh.ARRAY_INDEX] = water_indices
		var w_mesh := ArrayMesh.new()
		w_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w_arr)
		var water := MeshInstance3D.new()
		water.name = "RiverWater"
		water.mesh = w_mesh
		water.material_override = WorldBiomeMath.build_water_material()
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(water)


func _scatter_from_settings(parent: Node3D) -> void:
	var props := Node3D.new()
	props.name = "BiomeProps"
	parent.add_child(props)

	var offset := _world_offset()
	var occupied: Array[Vector2] = []
	var noise_cache: Dictionary = {}

	for layer in biome_settings.prop_layers:
		if layer == null or layer.count <= 0 or layer.assets.is_empty():
			continue

		var target := layer.count
		if layer.randomize_total:
			target = _rng.randi_range(int(layer.count * 0.78), int(layer.count * 1.25))

		var c_noise: FastNoiseLite = null
		if layer.cluster_frequency > 0.0:
			var key := "%s_%.4f_%d" % [biome_settings.biome_name, layer.cluster_frequency, layer.seed_offset]
			if noise_cache.has(key):
				c_noise = noise_cache[key] as FastNoiseLite
			else:
				c_noise = FastNoiseLite.new()
				c_noise.seed = world_seed + layer.seed_offset
				c_noise.frequency = layer.cluster_frequency
				c_noise.fractal_octaves = 2
				noise_cache[key] = c_noise

		var cfg := {
			"min_ny": layer.min_normal_y,
			"min_s": layer.min_scale,
			"max_s": layer.max_scale,
			"sink": layer.y_sink,
			"align": layer.slope_align,
			"spacing": layer.spacing,
			"min_y": water_level + layer.above_water_offset,
			"max_y": layer.max_elevation,
			"min_river": layer.min_river_mask,
			"clear_radius": layer.clear_radius,
			"ignore_paths": layer.ignore_paths,
			"collision": layer.collision_type,
			"snow_tint": layer.snow_tint,
			"cast_shadows": layer.cast_shadows,
			"vis_end": layer.visibility_end,
			"randomize_weights": layer.randomize_weights,
			"cluster_noise": c_noise,
			"cluster_threshold": layer.cluster_threshold,
		}

		var occ := occupied if layer.spacing >= 2.0 else ([] as Array[Vector2])
		WorldPropScatterer.scatter_chunked(
			props, _math, _rng, offset, world_size, water_level,
			layer.layer_name, layer.assets, target, cfg, occ
		)


func _setup_standalone_environment(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	sun.light_energy = 1.25
	parent.add_child(sun)
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

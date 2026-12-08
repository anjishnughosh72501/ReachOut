@tool
extends Node3D

@export_tool_button("Generate / Refresh Plains Biome") var generate_button = _generate_world

@export_group("World Alignment")
@export var world_size: float = 250.0:
	set(v):
		world_size = maxf(20.0, v)
		if is_node_ready(): _generate_world()
@export var world_seed: int = 42:
	set(v):
		world_seed = v
		if is_node_ready(): _generate_world()
@export var water_level: float = -3.2:
	set(v):
		water_level = v
		if is_node_ready(): _generate_world()
@export var biome_grid_coord: Vector2i = Vector2i(1, 0)
@export_range(32, 180) var terrain_resolution: int = 84:
	set(v):
		terrain_resolution = clampi(v, 32, 180)
		if is_node_ready(): _generate_world()
@export var create_environment: bool = false

@export_group("Plains Grass & Nature")
@export var grass_count: int = 6000:
	set(v):
		grass_count = maxi(0, v)
		if is_node_ready(): _generate_world()
@export var scatter_nature_assets: bool = true:
	set(v):
		scatter_nature_assets = v
		if is_node_ready(): _generate_world()
@export var tree_count: int = 32
@export var bush_count: int = 200
@export var pebble_count: int = 440
@export var flower_count: int = 460
@export var rock_count: int = 35

const NATURE_ASSET_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

const TREE_ASSETS: Array[String] = [
	"Tree.glb", "Tree-aVOxaHRPWe.glb", "Tree-QVOop92WmG.glb",
]
const BUSH_ASSETS: Array[String] = [
	"Fern.glb", "Plant.glb", "Plant Big.glb",
]
const PEBBLE_ASSETS: Array[String] = [
	"Pebble Round.glb",
	"Pebble Round-icVsN3lmVy.glb",
	"Pebble Square.glb",
	"Pebble Square-2YtLzwgsWp.glb",
]
const FLOWER_ASSETS: Array[String] = [
	"Flower Group.glb",
	"Flower Single.glb",
	"Clover.glb",
	"Grass.glb",
	"Tall Grass.glb",
]
const ROCK_ASSETS: Array[String] = [
	"Rock Path Round Small.glb",
	"Rock Medium.glb",
]

var _math: WorldBiomeMath
var _rng := RandomNumberGenerator.new()
var _scene_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}


func _ready() -> void:
	_generate_world()


func _world_offset() -> Vector2:
	return Vector2(biome_grid_coord) * world_size


func _generate_world() -> void:
	position = Vector3(biome_grid_coord.x * world_size, 0.0, biome_grid_coord.y * world_size)
	var old := get_node_or_null("_GeneratedPlains")
	if old != null:
		remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "_GeneratedPlains"
	add_child(root)

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	_rng.seed = world_seed + 3003

	if create_environment:
		_setup_standalone_environment(root)

	_create_terrain_and_water(root)
	if grass_count > 0:
		_create_meadow_grass(root)
	if scatter_nature_assets:
		_scatter_all(root)


func _create_terrain_and_water(parent: Node3D) -> void:
	var static_body := StaticBody3D.new()
	static_body.name = "PlainsTerrain"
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

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = WorldBiomeMath.build_shared_terrain_material(world_seed, 0.94)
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
		water.name = "PlainsRiverWater"
		water.mesh = w_mesh
		water.material_override = WorldBiomeMath.build_water_material()
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(water)


func _create_meadow_grass(parent: Node3D) -> void:
	var mm_inst := MultiMeshInstance3D.new()
	mm_inst.name = "MeadowGrass"
	mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _build_grass_tuft_mesh()
	mm.instance_count = grass_count

	var offset := _world_offset()
	var half := world_size * 0.48
	var placed := 0
	var attempts := 0

	while placed < grass_count and attempts < grass_count * 4:
		attempts += 1
		var lx := _rng.randf_range(-half, half)
		var lz := _rng.randf_range(-half, half)
		var wx := offset.x + lx
		var wz := offset.y + lz

		var data := _math.sample(wx, wz)
		var y: float = data["y"]
		if y < water_level + 0.55:
			continue
		if _math.is_near_landmark_or_path(wx, wz, 3.2):
			continue

		var normal := _math.get_normal(wx, wz)
		if normal.y < 0.80:
			continue

		var basis := Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0))
		basis = basis.scaled(Vector3(_rng.randf_range(0.8, 1.4), _rng.randf_range(0.7, 1.5), _rng.randf_range(0.8, 1.4)))
		mm.set_instance_transform(placed, Transform3D(basis, Vector3(lx, y - 0.05, lz)))
		placed += 1

	mm.visible_instance_count = placed
	mm_inst.multimesh = mm
	mm_inst.material_override = _build_meadow_grass_material()
	parent.add_child(mm_inst)


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.22
	var h := 0.72
	st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-w, 0.0, 0.0))
	st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(w, 0.0, 0.0))
	st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(Vector3(0.0, h, 0.0))
	st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(0.0, 0.0, -w))
	st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(0.0, 0.0, w))
	st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(Vector3(0.0, h, 0.0))
	return st.commit()


func _build_meadow_grass_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode cull_disabled;

	uniform vec3 color_bottom : source_color = vec3(0.20, 0.36, 0.10);
	uniform vec3 color_top : source_color = vec3(0.54, 0.68, 0.22);

	void vertex() {
		float tip = 1.0 - UV.y;
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.x += sin(TIME * 2.0 + wp.x * 0.3 + wp.z * 0.3) * 0.16 * tip;
		VERTEX.z += cos(TIME * 1.4 + wp.z * 0.4) * 0.08 * tip;
	}

	void fragment() {
		ALBEDO = mix(color_top, color_bottom, UV.y);
		ROUGHNESS = 0.85;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


func _scatter_all(parent: Node3D) -> void:
	var props := Node3D.new()
	props.name = "PlainsProps"
	parent.add_child(props)

	var offset := _world_offset()
	var occupied: Array[Vector2] = []

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsTrees", TREE_ASSETS, tree_count, {
		"min_ny": 0.84, "min_s": 0.90, "max_s": 1.45, "sink": 0.18, "align": 0.05,
		"spacing": 10.0, "collision": "tree",
		"cast_shadows": true, "vis_end": 150.0,
	}, occupied)

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsRocks", ROCK_ASSETS, rock_count, {
		"min_ny": 0.65, "min_s": 0.75, "max_s": 1.35, "sink": 0.12, "align": 0.40,
		"spacing": 3.0, "collision": "rock",
		"cast_shadows": true, "vis_end": 110.0,
	})

	var bush_cluster := FastNoiseLite.new()
	bush_cluster.seed = world_seed + 3303
	bush_cluster.frequency = 0.025
	bush_cluster.fractal_octaves = 2

	var bush_total := _rng.randi_range(int(bush_count * 0.8), int(bush_count * 1.25))
	var pebble_total := _rng.randi_range(int(pebble_count * 0.75), int(pebble_count * 1.3))

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsBushes", BUSH_ASSETS, bush_total, {
		"min_ny": 0.76, "min_s": 0.80, "max_s": 1.45, "sink": 0.08, "align": 0.22,
		"cluster_noise": bush_cluster, "cluster_threshold": -0.08,
		"randomize_weights": true, "cast_shadows": false, "vis_end": 85.0,
	})

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsPebbles", PEBBLE_ASSETS, pebble_total, {
		"min_ny": 0.62, "min_s": 0.70, "max_s": 1.55, "sink": 0.04, "align": 0.55,
		"randomize_weights": true, "cast_shadows": false, "vis_end": 45.0,
	})

	var flower_cluster := FastNoiseLite.new()
	flower_cluster.seed = world_seed + 3404
	flower_cluster.frequency = 0.032
	flower_cluster.fractal_octaves = 2

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsFlowers", FLOWER_ASSETS, flower_count, {
		"min_ny": 0.76, "min_s": 0.4, "max_s": 0.7, "sink": 0.03, "align": 0.40,
		"cluster_noise": flower_cluster, "cluster_threshold": -0.05,
		"cast_shadows": false, "vis_end": 60.0,
	})

	# Riverbank rocks & lush water-edge plants
	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsRiverRocks", [
		"Rock Path Round Small.glb", "Rock Path Round Wide.glb", "Rock Medium.glb", "Pebble Round.glb",
	], 40, {
		"min_ny": 0.60, "min_s": 0.75, "max_s": 1.40, "sink": 0.12, "align": 0.45,
		"min_y": water_level + 0.10, "min_river": 0.06, "collision": "rock",
		"cast_shadows": false, "vis_end": 110.0,
	})
	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "PlainsRiverPlants", [
		"Tall Grass.glb", "Grass Wispy.glb", "Fern.glb", "Flower Group.glb",
	], 65, {
		"min_ny": 0.68, "min_s": 0.80, "max_s": 1.40, "sink": 0.05, "align": 0.35,
		"min_y": water_level + 0.15, "min_river": 0.06,
		"cast_shadows": false, "vis_end": 85.0,
	})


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

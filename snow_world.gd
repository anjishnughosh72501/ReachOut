@tool
extends Node3D

@export_tool_button("Generate / Refresh Snow Biome") var generate_button = _generate_world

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
@export var biome_grid_coord: Vector2i = Vector2i(0, -1)
@export_range(32, 180) var terrain_resolution: int = 84:
	set(v):
		terrain_resolution = clampi(v, 32, 180)
		if is_node_ready(): _generate_world()
@export var create_environment: bool = false ## Enable only when previewing this scene alone

@export_group("Snow Biome Assets")
@export var scatter_nature_assets: bool = true:
	set(v):
		scatter_nature_assets = v
		if is_node_ready(): _generate_world()
@export var pine_count: int = 200
@export var dead_tree_count: int = 45
@export var rock_count: int = 95
@export var pebble_count: int = 160

const NATURE_ASSET_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

const PINE_ASSETS: Array[String] = [
	"Pine.glb", "Pine-699sFuLCN2.glb", "Pine-79gmlLnweB.glb",
]
const DEAD_TREE_ASSETS: Array[String] = [
	"Dead Tree.glb", "Dead Tree-CD4edbPSGm.glb",
]
const ROCK_ASSETS: Array[String] = [
	"Rock Medium.glb", "Rock Medium-JQxF95498B.glb", "Rock Path Round Wide.glb",
]
const PEBBLE_ASSETS: Array[String] = [
	"Pebble Round.glb", "Pebble Square.glb",
]

var _math: WorldBiomeMath
var _rng := RandomNumberGenerator.new()
var _scene_cache: Dictionary = {}


func _ready() -> void:
	_generate_world()


func _world_offset() -> Vector2:
	return Vector2(biome_grid_coord) * world_size


func _generate_world() -> void:
	position = Vector3(biome_grid_coord.x * world_size, 0.0, biome_grid_coord.y * world_size)
	var old := get_node_or_null("_GeneratedSnow")
	if old != null:
		remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "_GeneratedSnow"
	add_child(root)

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	_rng.seed = world_seed + 1001

	if create_environment:
		_setup_standalone_environment(root)

	_create_terrain(root)
	if scatter_nature_assets:
		_scatter_all(root)


func _create_terrain(parent: Node3D) -> void:
	var static_body := StaticBody3D.new()
	static_body.name = "SnowTerrain"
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
	verts.resize(vert_count)
	normals.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)
	map_data.resize(vert_count)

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

			verts[idx] = Vector3(lx, y, lz)
			normals[idx] = n
			uvs[idx] = Vector2(float(ix) / float(res), float(iz) / float(res))
			map_data[idx] = y
			colors[idx] = _math.get_vertex_color(_math.sample(wx, wz), n)
			idx += 1

	var indices := PackedInt32Array()
	indices.resize(res * res * 6)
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
	mesh_instance.material_override = WorldBiomeMath.build_shared_terrain_material(world_seed, 0.85)
	static_body.add_child(mesh_instance)

	var shape := HeightMapShape3D.new()
	shape.map_width = res + 1
	shape.map_depth = res + 1
	shape.map_data = map_data
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(step, 1.0, step)
	static_body.add_child(col)


func _scatter_all(parent: Node3D) -> void:
	var props := Node3D.new()
	props.name = "SnowProps"
	parent.add_child(props)

	var grove_noise := FastNoiseLite.new()
	grove_noise.seed = world_seed + 1105
	grove_noise.frequency = 0.018
	grove_noise.fractal_octaves = 2

	var offset := _world_offset()
	var occupied: Array[Vector2] = []

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "Pines", PINE_ASSETS, pine_count, {
		"min_ny": 0.76, "min_s": 0.90, "max_s": 1.50, "sink": 0.22, "align": 0.06,
		"spacing": 3.2, "max_y": 26.0, "collision": "tree", "snow_tint": true,
		"cluster_noise": grove_noise, "cluster_threshold": -0.14,
		"cast_shadows": true, "vis_end": 150.0,
	}, occupied)

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "DeadTrees", DEAD_TREE_ASSETS, dead_tree_count, {
		"min_ny": 0.74, "min_s": 0.80, "max_s": 1.30, "sink": 0.18, "align": 0.10,
		"spacing": 3.5, "max_y": 28.0, "collision": "tree",
		"cast_shadows": true, "vis_end": 140.0,
	}, occupied)

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "Rocks", ROCK_ASSETS, rock_count, {
		"min_ny": 0.50, "min_s": 0.85, "max_s": 1.75, "sink": 0.18, "align": 0.45,
		"spacing": 2.5, "max_y": 60.0, "collision": "rock",
		"cast_shadows": true, "vis_end": 120.0,
	})

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "SnowSmallBushes", [
		"Grass Wispy.glb", "Fern.glb", "Bush with Flowers.glb",
	], 380, {
		"min_ny": 0.70, "min_s": 0.28, "max_s": 0.50, "sink": 0.05, "align": 0.35,
		"max_y": 30.0, "snow_tint": true,
		"cluster_noise": grove_noise, "cluster_threshold": -0.20,
		"cast_shadows": false, "vis_end": 70.0,
	})

	WorldPropScatterer.scatter_chunked(props, _math, _rng, offset, world_size, water_level, "Pebbles", PEBBLE_ASSETS, maxi(pebble_count, 280), {
		"min_ny": 0.62, "min_s": 0.55, "max_s": 1.15, "sink": 0.04, "align": 0.55,
		"max_y": 45.0, "cast_shadows": false, "vis_end": 50.0,
	})


func _setup_standalone_environment(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	sun.light_energy = 1.2
	parent.add_child(sun)
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

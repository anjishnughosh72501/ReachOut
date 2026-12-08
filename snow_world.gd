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
@export_range(32, 180) var terrain_resolution: int = 120:
	set(v):
		terrain_resolution = clampi(v, 32, 180)
		if is_node_ready(): _generate_world()
@export var create_environment: bool = false ## Enable only when previewing this scene alone

@export_group("Snow Biome Assets")
@export var scatter_nature_assets: bool = true:
	set(v):
		scatter_nature_assets = v
		if is_node_ready(): _generate_world()
@export var pine_count: int = 110
@export var dead_tree_count: int = 35
@export var rock_count: int = 95
@export var pebble_count: int = 120

const NATURE_ASSET_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

const PINE_ASSETS: Array[String] = [
	"Pine.glb", "Pine-699sFuLCN2.glb", "Pine-79gmlLnweB.glb",
	"Pine-rfnxJv0Rqa.glb", "Pine-Zt62gceKXZ.glb",
]
const DEAD_TREE_ASSETS: Array[String] = [
	"Dead Tree.glb", "Dead Tree-CD4edbPSGm.glb", "Dead Tree-Mcd2zYqyww.glb",
	"Dead Tree-MlmK5488ou.glb", "Dead Tree-n8FhMgMldD.glb",
]
const ROCK_ASSETS: Array[String] = [
	"Rock Medium.glb", "Rock Medium-JQxF95498B.glb", "Rock Medium-s1OJ3bBzqc.glb",
	"Rock Path Round Wide.glb", "Rock Path Square Wide.glb",
	"Rock Path Round Small.glb", "Rock Path Square Smal.glb",
]
const PEBBLE_ASSETS: Array[String] = [
	"Pebble Round.glb", "Pebble Round-icVsN3lmVy.glb",
	"Pebble Square.glb", "Pebble Square-2YtLzwgsWp.glb",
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

	var occupied: Array[Vector2] = []
	_scatter(props, "Pines", PINE_ASSETS, pine_count, 0.78, 0.9, 1.5, 0.22, 0.06, 5.0, "tree", 26.0, occupied)
	_scatter(props, "DeadTrees", DEAD_TREE_ASSETS, dead_tree_count, 0.75, 0.8, 1.3, 0.18, 0.10, 4.5, "tree", 28.0, occupied)
	_scatter(props, "Rocks", ROCK_ASSETS, rock_count, 0.50, 0.85, 1.75, 0.18, 0.45, 2.5, "rock", 60.0)
	_scatter(props, "Pebbles", PEBBLE_ASSETS, pebble_count, 0.65, 0.75, 1.35, 0.05, 0.55, 0.0, "none", 45.0)


func _scatter(
	parent: Node3D, label: String, files: Array[String], count: int,
	min_ny: float, min_s: float, max_s: float, sink: float, align: float,
	spacing: float, col_type: String, max_elevation: float,
	occupied: Array[Vector2] = []
) -> void:
	if count <= 0:
		return
	var scenes: Array[PackedScene] = []
	var names: Array[String] = []
	for f in files:
		var s := _get_scene(NATURE_ASSET_DIR + f)
		if s != null:
			scenes.append(s)
			names.append(f)
	if scenes.is_empty():
		return

	var container := Node3D.new()
	container.name = label
	parent.add_child(container)

	var offset := _world_offset()
	var half := world_size * 0.47
	var spacing_sq := spacing * spacing
	var placed := 0
	var tries := 0

	while placed < count and tries < count * 6:
		tries += 1
		var lx := _rng.randf_range(-half, half)
		var lz := _rng.randf_range(-half, half)
		var wx := offset.x + lx
		var wz := offset.y + lz
		var p2 := Vector2(lx, lz)

		var data := _math.sample(wx, wz)
		var y: float = data["y"]
		if y > max_elevation or y < water_level + 0.5:
			continue

		var normal := _math.get_normal(wx, wz)
		if normal.y < min_ny:
			continue
		if spacing > 0.0 and _too_close(p2, occupied, spacing_sq):
			continue

		var pick := _rng.randi_range(0, scenes.size() - 1)
		var inst := scenes[pick].instantiate()
		if not (inst is Node3D):
			inst.queue_free()
			continue
		var prop := inst as Node3D
		var sc := _rng.randf_range(min_s, max_s)
		var up := Vector3.UP.lerp(normal, align).normalized()
		var basis := Basis(Quaternion(Vector3.UP, up) * Quaternion(Vector3.UP, _rng.randf_range(0.0, TAU))).scaled(Vector3.ONE * sc)
		prop.transform = Transform3D(basis, Vector3(lx, y - sink, lz))
		_add_collision(prop, col_type, names[pick])
		container.add_child(prop)

		if spacing > 0.0:
			occupied.append(p2)
		placed += 1


func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res as PackedScene
	return null


func _too_close(p: Vector2, arr: Array[Vector2], dist_sq: float) -> bool:
	for o in arr:
		if p.distance_squared_to(o) < dist_sq:
			return true
	return false


func _add_collision(prop: Node3D, col_type: String, asset_name: String) -> void:
	if col_type == "tree":
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 4.0
		shape.shape = cyl
		shape.position = Vector3(0.0, 2.0, 0.0)
		body.add_child(shape)
		prop.add_child(body)
	elif col_type == "rock" and asset_name.begins_with("Rock Medium"):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.75
		shape.shape = sph
		shape.position = Vector3(0.0, 0.4, 0.0)
		body.add_child(shape)
		prop.add_child(body)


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

@tool
extends Node3D

@export_tool_button("Generate / Refresh World") var generate_world_button = _generate_world

@export_group("Biome Size & Seed")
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

@export var biome_grid_coord: Vector2i = Vector2i(0, 0)

@export var create_environment: bool = true:
	set(v):
		create_environment = v
		if is_node_ready():
			_generate_world()

@export_group("Terrain Elevation")
## Height of hills and valleys
@export var terrain_height: float = 16.0:
	set(v):
		terrain_height = maxf(0.0, v)
		if is_node_ready():
			_generate_world()

## Lower = wider rolling hills, Higher = steeper peaks
@export var hill_frequency: float = 0.007:
	set(v):
		hill_frequency = maxf(0.001, v)
		if is_node_ready():
			_generate_world()

## Smaller bumps and rough ground detail
@export var ground_unevenness: float = 2.2:
	set(v):
		ground_unevenness = maxf(0.0, v)
		if is_node_ready():
			_generate_world()

## Mesh detail (keep <= 140 for smooth editor FPS)
@export_range(32, 180) var terrain_resolution: int = 120:
	set(v):
		terrain_resolution = clampi(v, 32, 180)
		if is_node_ready():
			_generate_world()

@export_group("Grass Settings")
@export var grass_count: int = 0:
	set(v):
		grass_count = maxi(0, v)
		if is_node_ready():
			_generate_world()

## Lower = huge meadows, Higher = smaller patches
@export var grass_patchiness: float = 0.025:
	set(v):
		grass_patchiness = v
		if is_node_ready():
			_generate_world()

@export_group("Nature Assets")
@export var scatter_nature_assets: bool = true:
	set(v):
		scatter_nature_assets = v
		if is_node_ready():
			_generate_world()

@export var tree_count: int = 140:
	set(v):
		tree_count = maxi(0, v)
		if is_node_ready():
			_generate_world()

@export var rock_count: int = 75:
	set(v):
		rock_count = maxi(0, v)
		if is_node_ready():
			_generate_world()

@export var bush_count: int = 140:
	set(v):
		bush_count = maxi(0, v)
		if is_node_ready():
			_generate_world()

@export var ground_cover_count: int = 240:
	set(v):
		ground_cover_count = maxi(0, v)
		if is_node_ready():
			_generate_world()

@export var spawn_clear_radius: float = 6.0:
	set(v):
		spawn_clear_radius = maxf(0.0, v)
		if is_node_ready():
			_generate_world()

const NATURE_ASSET_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

const TREE_ASSETS: Array[String] = [
	"Tree.glb",
	"Tree-aVOxaHRPWe.glb",
	"Tree-QVOop92WmG.glb",
	"Tree-qZtx0AHhcy.glb",
	"Tree-t9KbsfYdXz.glb",
	"Pine.glb",
	"Pine-699sFuLCN2.glb",
	"Pine-79gmlLnweB.glb",
	"Pine-rfnxJv0Rqa.glb",
	"Pine-Zt62gceKXZ.glb",
	"Twisted Tree.glb",
	"Twisted Tree-7PDBpElkQr.glb",
	"Twisted Tree-8oraKn9m0x.glb",
	"Twisted Tree-9aWlx82xUf.glb",
	"Twisted Tree-GVTsMmuzv7.glb",
	"Dead Tree.glb",
	"Dead Tree-CD4edbPSGm.glb",
	"Dead Tree-Mcd2zYqyww.glb",
	"Dead Tree-MlmK5488ou.glb",
	"Dead Tree-n8FhMgMldD.glb",
]

const ROCK_ASSETS: Array[String] = [
	"Rock Medium.glb",
	"Rock Medium-JQxF95498B.glb",
	"Rock Medium-s1OJ3bBzqc.glb",
	"Rock Path Round Small.glb",
	"Rock Path Round Small-GMttpOEFKT.glb",
	"Rock Path Round Small-yHEdadj5I0.glb",
	"Rock Path Round Thin.glb",
	"Rock Path Round Wide.glb",
	"Rock Path Square Smal.glb",
	"Rock Path Square Smal-cI9XBpVijV.glb",
	"Rock Path Square Smal-w4TKZMjjcw.glb",
	"Rock Path Square Thin.glb",
	"Rock Path Square Wide.glb",
]

const BUSH_ASSETS: Array[String] = [
	"Bush.glb",
	"Bush with Flowers.glb",
	"Fern.glb",
	"Plant.glb",
	"Plant-xH5gNlQxAZ.glb",
	"Plant Big.glb",
	"Plant Big-MbhbP7JrTI.glb",
]

const GROUND_COVER_ASSETS: Array[String] = [
	"Clover.glb",
	"Clover-u5SOgBFiut.glb",
	"Flower Group.glb",
	"Flower Group-LqTljN6Wg2.glb",
	"Flower Petal.glb",
	"Flower Petal-eVE0j49ux9.glb",
	"Flower Petal-LqvxG9OBOU.glb",
	"Flower Petal-niuBUEJdvM.glb",
	"Flower Petal-tzG4JcqYWs.glb",
	"Flower Single.glb",
	"Flower Single-GvfHo0roi3.glb",
	"Grass.glb",
	"Grass Wispy.glb",
	"Grass Wispy-Msr9zx66VU.glb",
	"Tall Grass.glb",
	"Mushroom.glb",
	"Mushroom Laetiporus.glb",
	"Pebble Round.glb",
	"Pebble Round-icVsN3lmVy.glb",
	"Pebble Round-kAMfq1uJUY.glb",
	"Pebble Round-KYtJ6JNXh2.glb",
	"Pebble Round-nMf8LHOsbM.glb",
	"Pebble Square.glb",
	"Pebble Square-2YtLzwgsWp.glb",
	"Pebble Square-6juX57sLHe.glb",
	"Pebble Square-l5XiYQj1oD.glb",
	"Pebble Square-Mm4RMgwNO8.glb",
	"Pebble Square-s71L3q1nXN.glb",
]

var _math: WorldBiomeMath
var _grass_noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _scene_cache: Dictionary = {}


func _ready() -> void:
	_generate_world()
	if not Engine.is_editor_hint():
		_ensure_camera()


func _generate_world() -> void:
	position = Vector3(biome_grid_coord.x * world_size, 0.0, biome_grid_coord.y * world_size)

	# Safely remove any previously generated world (even after a script reload)
	var old := get_node_or_null("_GeneratedWorld")
	if old != null:
		remove_child(old)
		old.queue_free()

	var generated_root := Node3D.new()
	generated_root.name = "_GeneratedWorld"
	add_child(generated_root)

	_rng.seed = world_seed
	_math = WorldBiomeMath.new(world_seed, world_size, water_level)

	_grass_noise.seed = world_seed + 777
	_grass_noise.frequency = grass_patchiness

	if create_environment:
		_setup_environment(generated_root)
	_create_terrain(generated_root)
	if grass_count > 0:
		_create_grass(generated_root)
	if scatter_nature_assets:
		_scatter_nature_assets(generated_root)


func _world_offset() -> Vector2:
	return Vector2(biome_grid_coord) * world_size


func get_terrain_height(x: float, z: float) -> float:
	var offset := _world_offset()
	return _math.get_height(offset.x + x, offset.y + z)


func _get_terrain_normal(x: float, z: float) -> Vector3:
	var offset := _world_offset()
	return _math.get_normal(offset.x + x, offset.y + z)


func _setup_environment(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	parent.add_child(sun)

	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.50, 0.76)
	sky_mat.sky_horizon_color = Color(0.68, 0.79, 0.76)
	sky_mat.ground_bottom_color = Color(0.16, 0.24, 0.13)
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.76, 0.70)
	env.fog_density = 0.0032

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)


func _create_terrain(parent: Node3D) -> void:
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

	var vertex_count := (res + 1) * (res + 1)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var map_data := PackedFloat32Array()
	var river_masks := PackedFloat32Array()
	verts.resize(vertex_count)
	normals.resize(vertex_count)
	uvs.resize(vertex_count)
	colors.resize(vertex_count)
	map_data.resize(vertex_count)
	river_masks.resize(vertex_count)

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
	var i_idx := 0
	var row := res + 1
	for iz in range(res):
		for ix in range(res):
			var v00 := iz * row + ix
			var v10 := v00 + 1
			var v01 := v00 + row
			var v11 := v01 + 1

			indices[i_idx] = v00; i_idx += 1
			indices[i_idx] = v10; i_idx += 1
			indices[i_idx] = v11; i_idx += 1

			indices[i_idx] = v00; i_idx += 1
			indices[i_idx] = v11; i_idx += 1
			indices[i_idx] = v01; i_idx += 1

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
	mesh_instance.material_override = WorldBiomeMath.build_shared_terrain_material(world_seed, 0.95)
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
		var water_verts := PackedVector3Array()
		water_verts.resize(vertex_count)
		for wi in range(vertex_count):
			water_verts[wi] = Vector3(verts[wi].x, water_level, verts[wi].z)

		var water_arrays := []
		water_arrays.resize(Mesh.ARRAY_MAX)
		water_arrays[Mesh.ARRAY_VERTEX] = water_verts
		water_arrays[Mesh.ARRAY_NORMAL] = normals
		water_arrays[Mesh.ARRAY_TEX_UV] = uvs
		water_arrays[Mesh.ARRAY_INDEX] = water_indices

		var water_mesh := ArrayMesh.new()
		water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, water_arrays)

		var water_mi := MeshInstance3D.new()
		water_mi.name = "ForestRiverWater"
		water_mi.mesh = water_mesh
		water_mi.material_override = WorldBiomeMath.build_water_material()
		water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(water_mi)


func _create_grass(parent: Node3D) -> void:
	var mm_instance := MultiMeshInstance3D.new()
	mm_instance.name = "GrassField"
	mm_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _build_grass_tuft_mesh()
	mm.instance_count = grass_count

	var half := world_size * 0.48
	var placed := 0
	var attempts := 0

	while placed < grass_count and attempts < grass_count * 4:
		attempts += 1
		var x := _rng.randf_range(-half, half)
		var z := _rng.randf_range(-half, half)

		var normal := _get_terrain_normal(x, z)
		if normal.y < 0.78:
			continue

		var density := _grass_noise.get_noise_2d(x, z)
		if density < -0.2 and _rng.randf() > 0.2:
			continue

		var y_surface := get_terrain_height(x, z)
		if y_surface < water_level + 0.35:
			continue
		var y := y_surface - 0.06
		var rot_y := _rng.randf_range(0.0, TAU)
		var scale_y := _rng.randf_range(0.65, 1.55)
		var scale_xz := _rng.randf_range(0.75, 1.35)

		var basis := Basis.from_euler(Vector3(0.0, rot_y, 0.0))
		basis = basis.scaled(Vector3(scale_xz, scale_y, scale_xz))

		mm.set_instance_transform(placed, Transform3D(basis, Vector3(x, y, z)))
		placed += 1

	mm.visible_instance_count = placed
	mm_instance.multimesh = mm
	mm_instance.material_override = _create_grass_shader_material()
	parent.add_child(mm_instance)


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var w := 0.20
	var h := 0.70
	var up := Vector3.UP

	st.set_normal(up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-w, 0.0, 0.0))
	st.set_normal(up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(w, 0.0, 0.0))
	st.set_normal(up); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(Vector3(0.0, h, 0.0))

	st.set_normal(up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(0.0, 0.0, -w))
	st.set_normal(up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(0.0, 0.0, w))
	st.set_normal(up); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(Vector3(0.0, h, 0.0))

	return st.commit()


func _create_grass_shader_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode cull_disabled;

	uniform vec3 color_bottom : source_color = vec3(0.10, 0.22, 0.06);
	uniform vec3 color_top : source_color = vec3(0.30, 0.54, 0.15);
	uniform float wind_speed = 1.8;
	uniform float wind_strength = 0.14;

	void vertex() {
		float tip_factor = 1.0 - UV.y;
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float sway = sin(TIME * wind_speed + world_pos.x * 0.35 + world_pos.z * 0.35);
		VERTEX.x += sway * wind_strength * tip_factor;
		VERTEX.z += cos(TIME * wind_speed * 0.7 + world_pos.z * 0.45) * (wind_strength * 0.5) * tip_factor;
	}

	void fragment() {
		ALBEDO = mix(color_top, color_bottom, UV.y);
		ROUGHNESS = 0.85;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


func _ensure_camera() -> void:
	if get_viewport().get_camera_3d() == null:
		var cam := Camera3D.new()
		var cam_y := get_terrain_height(0.0, 14.0) + 4.5
		var target_y := get_terrain_height(0.0, 0.0) + 1.0
		cam.position = Vector3(0.0, cam_y, 14.0)
		cam.look_at(Vector3(0.0, target_y, 0.0))
		add_child(cam)


func _scatter_nature_assets(parent: Node3D) -> void:
	var props_root := Node3D.new()
	props_root.name = "NatureProps"
	parent.add_child(props_root)

	var tree_positions: Array[Vector2] = []

	_scatter_category(props_root, "Trees", TREE_ASSETS, tree_count, {
		"min_normal_y": 0.78,
		"min_scale": 0.85,
		"max_scale": 1.45,
		"y_sink": 0.18,
		"slope_align": 0.08,
		"min_spacing": 4.5,
		"respect_spawn_clearing": true,
		"collision_type": "tree",
	}, tree_positions)

	_scatter_category(props_root, "Rocks", ROCK_ASSETS, rock_count, {
		"min_normal_y": 0.55,
		"min_scale": 0.75,
		"max_scale": 1.55,
		"y_sink": 0.15,
		"slope_align": 0.45,
		"min_spacing": 2.5,
		"respect_spawn_clearing": true,
		"collision_type": "rock",
	})

	_scatter_category(props_root, "Bushes", BUSH_ASSETS, bush_count, {
		"min_normal_y": 0.74,
		"min_scale": 0.80,
		"max_scale": 1.35,
		"y_sink": 0.08,
		"slope_align": 0.25,
		"min_spacing": 1.2,
		"respect_spawn_clearing": false,
		"collision_type": "none",
	})

	_scatter_category(props_root, "GroundCover", GROUND_COVER_ASSETS, ground_cover_count, {
		"min_normal_y": 0.70,
		"min_scale": 0.75,
		"max_scale": 1.40,
		"y_sink": 0.04,
		"slope_align": 0.55,
		"min_spacing": 0.0,
		"respect_spawn_clearing": false,
		"collision_type": "none",
	})


func _scatter_category(
	parent: Node3D,
	category_name: String,
	asset_files: Array[String],
	target_count: int,
	cfg: Dictionary,
	occupied_out: Array[Vector2] = []
) -> void:
	if target_count <= 0 or asset_files.is_empty():
		return

	var scenes: Array[PackedScene] = []
	var scene_names: Array[String] = []
	for file_name in asset_files:
		var scene := _get_cached_scene(NATURE_ASSET_DIR + file_name)
		if scene != null:
			scenes.append(scene)
			scene_names.append(file_name)

	if scenes.is_empty():
		return

	var container := Node3D.new()
	container.name = category_name
	parent.add_child(container)

	var half := world_size * 0.47
	var min_normal_y: float = cfg["min_normal_y"]
	var min_scale: float = cfg["min_scale"]
	var max_scale: float = cfg["max_scale"]
	var y_sink: float = cfg["y_sink"]
	var slope_align: float = cfg["slope_align"]
	var min_spacing: float = cfg["min_spacing"]
	var min_spacing_sq := min_spacing * min_spacing
	var respect_clearing: bool = cfg["respect_spawn_clearing"]
	var clear_sq := spawn_clear_radius * spawn_clear_radius
	var collision_type: String = cfg["collision_type"]

	var placed_positions: Array[Vector2] = occupied_out
	var placed := 0
	var attempts := 0
	var max_attempts := target_count * 6

	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var x := _rng.randf_range(-half, half)
		var z := _rng.randf_range(-half, half)
		var pos_2d := Vector2(x, z)

		if respect_clearing and pos_2d.length_squared() < clear_sq:
			continue

		var normal := _get_terrain_normal(x, z)
		if normal.y < min_normal_y:
			continue

		var y_surface := get_terrain_height(x, z)
		if collision_type != "rock" and y_surface < water_level + 0.35:
			continue

		if min_spacing > 0.0 and _is_too_close(pos_2d, placed_positions, min_spacing_sq):
			continue

		var pick := _rng.randi_range(0, scenes.size() - 1)
		var instance := scenes[pick].instantiate()
		if not (instance is Node3D):
			instance.queue_free()
			continue

		var prop := instance as Node3D
		var y := y_surface - y_sink
		var scale_val := _rng.randf_range(min_scale, max_scale)
		var up_dir := Vector3.UP.lerp(normal, slope_align).normalized()
		var tilt_q := Quaternion(Vector3.UP, up_dir)
		var yaw_q := Quaternion(Vector3.UP, _rng.randf_range(0.0, TAU))
		var basis := Basis(tilt_q * yaw_q).scaled(Vector3.ONE * scale_val)

		prop.transform = Transform3D(basis, Vector3(x, y, z))
		_add_prop_collision(prop, collision_type, scene_names[pick])
		container.add_child(prop)

		if min_spacing > 0.0:
			placed_positions.append(pos_2d)
		placed += 1


func _get_cached_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res as PackedScene
	return null


func _is_too_close(pos: Vector2, existing: Array[Vector2], min_dist_sq: float) -> bool:
	for other in existing:
		if pos.distance_squared_to(other) < min_dist_sq:
			return true
	return false


func _add_prop_collision(prop: Node3D, collision_type: String, asset_name: String) -> void:
	if collision_type == "tree":
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 4.0
		shape.shape = cyl
		shape.position = Vector3(0.0, 2.0, 0.0)
		body.add_child(shape)
		prop.add_child(body)
	elif collision_type == "rock" and asset_name.begins_with("Rock Medium"):
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.75
		shape.shape = sphere
		shape.position = Vector3(0.0, 0.4, 0.0)
		body.add_child(shape)
		prop.add_child(body)

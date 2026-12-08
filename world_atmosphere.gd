@tool
extends Node3D

@export_group("World Alignment")
@export var world_seed: int = 42
@export var world_size: float = 250.0
@export var water_level: float = -3.2

@export_group("Biome Presets")
@export var forest_settings: BiomeSettings = preload("res://biomes/forest_biome.tres")
@export var snow_settings: BiomeSettings = preload("res://biomes/snow_biome.tres")
@export var desert_settings: BiomeSettings = preload("res://biomes/desert_biome.tres")
@export var plains_settings: BiomeSettings = preload("res://biomes/plains_biome.tres")

@export_group("Atmosphere & Blending")
@export_range(0.5, 10.0) var blend_speed: float = 2.5
@export var cloud_speed: float = 0.003
@export var enable_weather_particles: bool = true
@export var player_path: NodePath = NodePath("ProtoController")

var _math: WorldBiomeMath
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ShaderMaterial
var _snow_particles: CPUParticles3D
var _sand_particles: CPUParticles3D

var _cur_wf := 1.0
var _cur_ws := 0.0
var _cur_wd := 0.0
var _cur_wp := 0.0
var _cur_fog_color := Color(0.62, 0.77, 0.66)
var _cur_fog_density := 0.0042
var _cur_sun_color := Color(0.93, 1.0, 0.88)
var _cur_sun_energy := 1.15
var _cur_ambient_color := Color(0.46, 0.64, 0.50)
var _cur_ambient_energy := 0.52
var _cur_snow := 0.0
var _cur_sand := 0.0


func _ready() -> void:
	if forest_settings == null:
		forest_settings = load("res://biomes/forest_biome.tres") as BiomeSettings
	if snow_settings == null:
		snow_settings = load("res://biomes/snow_biome.tres") as BiomeSettings
	if desert_settings == null:
		desert_settings = load("res://biomes/desert_biome.tres") as BiomeSettings
	if plains_settings == null:
		plains_settings = load("res://biomes/plains_biome.tres") as BiomeSettings

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	_setup_atmosphere()
	_apply_atmosphere_at(Vector3.ZERO, 1.0)
	_ensure_landmarks()


func _ensure_landmarks() -> void:
	if get_node_or_null("LandmarksAndPaths") != null:
		return
	var land_script := load("res://world_landmarks.gd") as Script
	if land_script == null:
		return
	var land := Node3D.new()
	land.name = "LandmarksAndPaths"
	land.set_script(land_script)
	add_child(land)


func _process(delta: float) -> void:
	if _math == null:
		_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	if _sun == null or _world_env == null or _sky_mat == null:
		_setup_atmosphere()

	var focus_pos := _get_focus_position()
	var t := 1.0 - exp(-blend_speed * clampf(delta, 0.0, 0.25))
	_apply_atmosphere_at(focus_pos, t)

	if not Engine.is_editor_hint() and enable_weather_particles:
		_update_weather_particles(focus_pos)


func _get_focus_position() -> Vector3:
	if Engine.is_editor_hint():
		var vp := get_viewport()
		if vp != null and vp.get_camera_3d() != null:
			return vp.get_camera_3d().global_position
		return Vector3.ZERO

	var player := get_node_or_null(player_path) as Node3D
	if player != null:
		return player.global_position
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		return cam.global_position
	return Vector3.ZERO


func _setup_atmosphere() -> void:
	var old_particles := get_node_or_null("_WeatherParticles")
	if old_particles != null:
		remove_child(old_particles)
		old_particles.queue_free()

	_sun = get_node_or_null("SunLight") as DirectionalLight3D
	if _sun == null:
		_sun = DirectionalLight3D.new()
		_sun.name = "SunLight"
		_sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
		_sun.shadow_enabled = true
		add_child(_sun)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 110.0
	_sun.directional_shadow_blend_splits = false

	_world_env = get_node_or_null("SharedWorldEnvironment") as WorldEnvironment
	if _world_env == null:
		_world_env = WorldEnvironment.new()
		_world_env.name = "SharedWorldEnvironment"
		add_child(_world_env)

	_sky_mat = _build_panorama_sky_material()
	if forest_settings != null and forest_settings.sky_panorama != null:
		_sky_mat.set_shader_parameter("sky_forest", forest_settings.sky_panorama)
	if snow_settings != null and snow_settings.sky_panorama != null:
		_sky_mat.set_shader_parameter("sky_snow", snow_settings.sky_panorama)
	if desert_settings != null and desert_settings.sky_panorama != null:
		_sky_mat.set_shader_parameter("sky_desert", desert_settings.sky_panorama)
	if plains_settings != null and plains_settings.sky_panorama != null:
		_sky_mat.set_shader_parameter("sky_plains", plains_settings.sky_panorama)

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.45
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.25
	_env.volumetric_fog_enabled = false
	_world_env.environment = _env

	if enable_weather_particles:
		var wp_root := Node3D.new()
		wp_root.name = "_WeatherParticles"
		add_child(wp_root)
		_snow_particles = _create_weather_particles("SnowParticles", Color(0.95, 0.97, 1.0, 0.78), Vector3(0.0, -4.5, 0.0), 0.14, 140)
		_sand_particles = _create_weather_particles("SandParticles", Color(0.88, 0.74, 0.50, 0.55), Vector3(7.5, -0.8, 2.5), 0.10, 120)
		wp_root.add_child(_snow_particles)
		wp_root.add_child(_sand_particles)


func _apply_atmosphere_at(pos: Vector3, t: float) -> void:
	if forest_settings == null or snow_settings == null or desert_settings == null or plains_settings == null:
		return

	var data := _math.sample(pos.x, pos.z)
	var wf: float = data["w_forest"]
	var ws: float = data["w_snow"]
	var wd: float = data["w_desert"]
	var wp: float = data["w_plains"]

	_cur_wf = lerpf(_cur_wf, wf, t)
	_cur_ws = lerpf(_cur_ws, ws, t)
	_cur_wd = lerpf(_cur_wd, wd, t)
	_cur_wp = lerpf(_cur_wp, wp, t)

	var tgt_fog_col := forest_settings.fog_color * wf + snow_settings.fog_color * ws + desert_settings.fog_color * wd + plains_settings.fog_color * wp
	var tgt_fog_den := forest_settings.fog_density * wf + snow_settings.fog_density * ws + desert_settings.fog_density * wd + plains_settings.fog_density * wp

	var tgt_sun_col := forest_settings.sun_color * wf + snow_settings.sun_color * ws + desert_settings.sun_color * wd + plains_settings.sun_color * wp
	var tgt_sun_eng := forest_settings.sun_energy * wf + snow_settings.sun_energy * ws + desert_settings.sun_energy * wd + plains_settings.sun_energy * wp
	var tgt_amb_col := forest_settings.ambient_color * wf + snow_settings.ambient_color * ws + desert_settings.ambient_color * wd + plains_settings.ambient_color * wp
	var tgt_amb_eng := forest_settings.ambient_energy * wf + snow_settings.ambient_energy * ws + desert_settings.ambient_energy * wd + plains_settings.ambient_energy * wp

	var tgt_snow := snow_settings.snow_intensity * ws
	var tgt_sand := desert_settings.sand_intensity * wd

	_cur_fog_color = _cur_fog_color.lerp(tgt_fog_col, t)
	_cur_fog_density = lerpf(_cur_fog_density, tgt_fog_den, t)
	_cur_sun_color = _cur_sun_color.lerp(tgt_sun_col, t)
	_cur_sun_energy = lerpf(_cur_sun_energy, tgt_sun_eng, t)
	_cur_ambient_color = _cur_ambient_color.lerp(tgt_amb_col, t)
	_cur_ambient_energy = lerpf(_cur_ambient_energy, tgt_amb_eng, t)
	_cur_snow = lerpf(_cur_snow, tgt_snow, t)
	_cur_sand = lerpf(_cur_sand, tgt_sand, t)

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("w_forest", _cur_wf)
		_sky_mat.set_shader_parameter("w_snow", _cur_ws)
		_sky_mat.set_shader_parameter("w_desert", _cur_wd)
		_sky_mat.set_shader_parameter("w_plains", _cur_wp)
		_sky_mat.set_shader_parameter("cloud_speed", cloud_speed)

	if _env != null:
		_env.fog_light_color = _cur_fog_color
		_env.fog_density = _cur_fog_density
		_env.ambient_light_color = _cur_ambient_color
		_env.ambient_light_energy = _cur_ambient_energy

	if _sun != null:
		_sun.light_color = _cur_sun_color
		_sun.light_energy = _cur_sun_energy


func _update_weather_particles(pos: Vector3) -> void:
	if _snow_particles != null:
		_snow_particles.global_position = pos + Vector3(0.0, 8.0, 0.0)
		_snow_particles.emitting = _cur_snow > 0.12
		var snow_mat := (_snow_particles.mesh as QuadMesh).material as StandardMaterial3D
		if snow_mat != null:
			snow_mat.albedo_color.a = clampf(_cur_snow * 0.78, 0.0, 0.78)
	if _sand_particles != null:
		_sand_particles.global_position = pos + Vector3(-6.0, 2.5, -2.0)
		_sand_particles.emitting = _cur_sand > 0.12
		var sand_mat := (_sand_particles.mesh as QuadMesh).material as StandardMaterial3D
		if sand_mat != null:
			sand_mat.albedo_color.a = clampf(_cur_sand * 0.55, 0.0, 0.55)


func _create_weather_particles(p_name: String, col: Color, vel: Vector3, size: float, count: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = p_name
	p.amount = count
	p.lifetime = 2.6
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14.0, 2.0, 14.0)
	p.direction = vel.normalized()
	p.spread = 18.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = vel.length() * 0.8
	p.initial_velocity_max = vel.length() * 1.2

	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	quad.material = mat
	p.mesh = quad
	return p


func _build_panorama_sky_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type sky;

	uniform sampler2D sky_forest : source_color, filter_linear, repeat_enable;
	uniform sampler2D sky_snow : source_color, filter_linear, repeat_enable;
	uniform sampler2D sky_desert : source_color, filter_linear, repeat_enable;
	uniform sampler2D sky_plains : source_color, filter_linear, repeat_enable;

	uniform float w_forest = 1.0;
	uniform float w_snow = 0.0;
	uniform float w_desert = 0.0;
	uniform float w_plains = 0.0;
	uniform float cloud_speed = 0.003;

	void sky() {
		vec3 dir = normalize(EYEDIR);
		float u = atan(dir.x, -dir.z) / 6.28318530718 + 0.5 + TIME * cloud_speed;
		float v = acos(clamp(dir.y, -1.0, 1.0)) / 3.14159265359;
		vec2 uv = vec2(fract(u), clamp(v, 0.001, 0.999));

		vec3 c_f = texture(sky_forest, uv).rgb;
		vec3 c_s = texture(sky_snow, uv).rgb;
		vec3 c_d = texture(sky_desert, uv).rgb;
		vec3 c_p = texture(sky_plains, uv).rgb;

		COLOR = c_f * w_forest + c_s * w_snow + c_d * w_desert + c_p * w_plains;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

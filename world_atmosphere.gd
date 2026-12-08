@tool
extends Node3D

signal biome_changed(new_biome: String)
signal ground_type_changed(new_ground: String)
signal route_changed(new_route: String)

@export_group("World Alignment")
@export var world_seed: int = 42
@export var world_size: float = 1500.0
@export var water_level: float = -3.2

@export_group("State Hooks")
@export var current_biome: String = "Plains"
@export var ground_type: String = "grass"
@export var route_entered: String = "start_plains"

@export_group("Biome Presets")
@export var forest_settings: BiomeSettings = preload("res://biomes/forest_biome.tres")
@export var snow_settings: BiomeSettings = preload("res://biomes/snow_biome.tres")
@export var desert_settings: BiomeSettings = preload("res://biomes/desert_biome.tres")
@export var plains_settings: BiomeSettings = preload("res://biomes/plains_biome.tres")

@export_group("Atmosphere & Blending")
@export_range(0.5, 10.0) var blend_speed: float = 2.5
@export var cloud_speed: float = 0.014
@export var enable_weather_particles: bool = true
@export var player_path: NodePath = NodePath("ProtoController")

@export_group("Day / Night Cycle")
@export var enable_day_night_cycle: bool = true
@export_range(30.0, 1200.0) var day_length_seconds: float = 240.0
@export_range(0.0, 1.0) var time_of_day: float = 0.28:
	set(v):
		time_of_day = fposmod(v, 1.0)
		if is_node_ready():
			_apply_atmosphere_at(_get_focus_position(), 1.0)

var _math: WorldBiomeMath
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ShaderMaterial
var _snow_particles: CPUParticles3D
var _sand_particles: CPUParticles3D

var _cur_sky_top := Color(0.32, 0.56, 0.68)
var _cur_sky_horizon := Color(0.68, 0.82, 0.74)
var _cur_sky_ground := Color(0.14, 0.24, 0.13)
var _cur_cloud_color := Color(0.92, 0.96, 0.93)
var _cur_cloud_density := 0.45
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

	if not Engine.is_editor_hint() and enable_day_night_cycle and day_length_seconds > 0.0:
		time_of_day = fposmod(time_of_day + delta / day_length_seconds, 1.0)

	var focus_pos := _get_focus_position()
	var t := 1.0 - exp(-blend_speed * clampf(delta, 0.0, 0.25))
	_apply_atmosphere_at(focus_pos, t)

	if not Engine.is_editor_hint():
		_update_hooks(focus_pos)
		if enable_weather_particles:
			_update_weather_particles(focus_pos)


func _update_hooks(pos: Vector3) -> void:
	var hooks := _math.get_biome_and_ground_hooks(pos.x, pos.z)
	var b: String = hooks["biome"]
	var g: String = hooks["ground_type"]
	var r: String = hooks["route"]
	if b != current_biome:
		current_biome = b
		biome_changed.emit(b)
	if g != ground_type:
		ground_type = g
		ground_type_changed.emit(g)
	if r != route_entered:
		route_entered = r
		route_changed.emit(r)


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
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 60.0
	_sun.directional_shadow_blend_splits = false

	_world_env = get_node_or_null("SharedWorldEnvironment") as WorldEnvironment
	if _world_env == null:
		_world_env = WorldEnvironment.new()
		_world_env.name = "SharedWorldEnvironment"
		add_child(_world_env)

	_sky_mat = _build_cloud_sky_material()

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.0
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.2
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

	var tgt_sky_top := forest_settings.sky_top_color * wf + snow_settings.sky_top_color * ws + desert_settings.sky_top_color * wd + plains_settings.sky_top_color * wp
	var tgt_sky_hor := forest_settings.sky_horizon_color * wf + snow_settings.sky_horizon_color * ws + desert_settings.sky_horizon_color * wd + plains_settings.sky_horizon_color * wp
	var tgt_sky_gnd := forest_settings.sky_ground_color * wf + snow_settings.sky_ground_color * ws + desert_settings.sky_ground_color * wd + plains_settings.sky_ground_color * wp
	var tgt_cloud_col := forest_settings.cloud_color * wf + snow_settings.cloud_color * ws + desert_settings.cloud_color * wd + plains_settings.cloud_color * wp
	var tgt_cloud_den := forest_settings.cloud_density * wf + snow_settings.cloud_density * ws + desert_settings.cloud_density * wd + plains_settings.cloud_density * wp

	var tgt_fog_col := forest_settings.fog_color * wf + snow_settings.fog_color * ws + desert_settings.fog_color * wd + plains_settings.fog_color * wp
	var tgt_fog_den := forest_settings.fog_density * wf + snow_settings.fog_density * ws + desert_settings.fog_density * wd + plains_settings.fog_density * wp

	var tgt_sun_col := forest_settings.sun_color * wf + snow_settings.sun_color * ws + desert_settings.sun_color * wd + plains_settings.sun_color * wp
	var tgt_sun_eng := forest_settings.sun_energy * wf + snow_settings.sun_energy * ws + desert_settings.sun_energy * wd + plains_settings.sun_energy * wp
	var tgt_amb_col := forest_settings.ambient_color * wf + snow_settings.ambient_color * ws + desert_settings.ambient_color * wd + plains_settings.ambient_color * wp
	var tgt_amb_eng := forest_settings.ambient_energy * wf + snow_settings.ambient_energy * ws + desert_settings.ambient_energy * wd + plains_settings.ambient_energy * wp

	var tgt_snow := snow_settings.snow_intensity * ws
	var tgt_sand := desert_settings.sand_intensity * wd

	_cur_sky_top = _cur_sky_top.lerp(tgt_sky_top, t)
	_cur_sky_horizon = _cur_sky_horizon.lerp(tgt_sky_hor, t)
	_cur_sky_ground = _cur_sky_ground.lerp(tgt_sky_gnd, t)
	_cur_cloud_color = _cur_cloud_color.lerp(tgt_cloud_col, t)
	_cur_cloud_density = lerpf(_cur_cloud_density, tgt_cloud_den, t)

	_cur_fog_color = _cur_fog_color.lerp(tgt_fog_col, t)
	_cur_fog_density = lerpf(_cur_fog_density, tgt_fog_den, t)
	_cur_sun_color = _cur_sun_color.lerp(tgt_sun_col, t)
	_cur_sun_energy = lerpf(_cur_sun_energy, tgt_sun_eng, t)
	_cur_ambient_color = _cur_ambient_color.lerp(tgt_amb_col, t)
	_cur_ambient_energy = lerpf(_cur_ambient_energy, tgt_amb_eng, t)
	_cur_snow = lerpf(_cur_snow, tgt_snow, t)
	_cur_sand = lerpf(_cur_sand, tgt_sand, t)

	# Day / Night modulation (0.0 = midnight, 0.25 = sunrise, 0.50 = noon, 0.75 = sunset)
	var sun_angle := (time_of_day - 0.25) * TAU
	var sun_elev := sin(sun_angle) # +1 at noon, 0 at horizon, -1 at midnight
	var day_factor := smoothstep(-0.12, 0.25, sun_elev)
	var sunset_factor := (1.0 - smoothstep(0.0, 0.30, absf(sun_elev)))
	var night_factor := 1.0 - day_factor

	# Apply time-of-day tinting onto biome colors
	var sunset_sky := Color(0.95, 0.52, 0.30)
	var night_top := Color(0.03, 0.05, 0.12)
	var night_hor := Color(0.08, 0.12, 0.22)
	var night_cloud := Color(0.18, 0.22, 0.32)

	var final_sky_top := _cur_sky_top.lerp(night_top, night_factor)
	var final_sky_hor := _cur_sky_horizon.lerp(sunset_sky, sunset_factor * 0.65).lerp(night_hor, night_factor)
	var final_sky_gnd := _cur_sky_ground.lerp(Color(0.03, 0.04, 0.06), night_factor)
	var final_cloud_col := _cur_cloud_color.lerp(Color(1.0, 0.72, 0.52), sunset_factor * 0.55).lerp(night_cloud, night_factor)

	var final_fog_col := _cur_fog_color.lerp(Color(0.88, 0.58, 0.42), sunset_factor * 0.45).lerp(Color(0.07, 0.10, 0.18), night_factor)
	var final_sun_col := _cur_sun_color.lerp(Color(1.0, 0.58, 0.32), sunset_factor * 0.75).lerp(Color(0.55, 0.68, 0.95), night_factor)
	var final_sun_eng := lerpf(0.24, _cur_sun_energy, day_factor)
	var final_amb_col := _cur_ambient_color.lerp(Color(0.14, 0.18, 0.30), night_factor)
	var final_amb_eng := lerpf(0.28, _cur_ambient_energy, day_factor)

	# Orbit directional light (flips to gentle moonlight at night)
	var sun_dir := Vector3(cos(sun_angle) * 0.85, maxf(absf(sun_elev), 0.18), sin(sun_angle) * 0.35 + 0.32).normalized()

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("sky_top_color", final_sky_top)
		_sky_mat.set_shader_parameter("sky_horizon_color", final_sky_hor)
		_sky_mat.set_shader_parameter("sky_ground_color", final_sky_gnd)
		_sky_mat.set_shader_parameter("cloud_color", final_cloud_col)
		_sky_mat.set_shader_parameter("cloud_density", _cur_cloud_density)
		_sky_mat.set_shader_parameter("cloud_speed", cloud_speed)
		_sky_mat.set_shader_parameter("sun_dir", Vector3(cos(sun_angle) * 0.85, sun_elev, sin(sun_angle) * 0.35 + 0.32).normalized())
		_sky_mat.set_shader_parameter("night_factor", night_factor)

	if _env != null:
		_env.fog_light_color = final_fog_col
		_env.fog_density = _cur_fog_density
		_env.ambient_light_color = final_amb_col
		_env.ambient_light_energy = final_amb_eng

	if _sun != null:
		_sun.look_at_from_position(sun_dir * 50.0, Vector3.ZERO, Vector3.UP)
		_sun.light_color = final_sun_col
		_sun.light_energy = final_sun_eng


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


func _build_cloud_sky_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type sky;

	uniform vec3 sky_top_color : source_color = vec3(0.28, 0.50, 0.76);
	uniform vec3 sky_horizon_color : source_color = vec3(0.68, 0.79, 0.76);
	uniform vec3 sky_ground_color : source_color = vec3(0.18, 0.24, 0.16);
	uniform vec3 cloud_color : source_color = vec3(0.96, 0.98, 1.0);
	uniform float cloud_density : hint_range(0.0, 1.0) = 0.45;
	uniform float cloud_speed = 0.014;
	uniform vec3 sun_dir = vec3(0.4, 0.7, 0.3);
	uniform float night_factor = 0.0;

	float hash21(vec2 p) {
		p = fract(p * vec2(123.34, 456.21));
		p += dot(p, p + 45.32);
		return fract(p.x * p.y);
	}

	float vnoise(vec2 p) {
		vec2 i = floor(p);
		vec2 f = fract(p);
		f = f * f * (3.0 - 2.0 * f);
		float a = hash21(i);
		float b = hash21(i + vec2(1.0, 0.0));
		float c = hash21(i + vec2(0.0, 1.0));
		float d = hash21(i + vec2(1.0, 1.0));
		return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	}

	float fbm_clouds(vec2 p) {
		float v = 0.0;
		v += 0.62 * vnoise(p);
		v += 0.38 * vnoise(p * 2.15 + vec2(7.3, 2.9));
		return v;
	}

	void sky() {
		vec3 dir = normalize(EYEDIR);
		float y = dir.y;
		vec3 col;
		if (y >= 0.0) {
			float t_sky = pow(max(clamp(y, 0.0, 1.0), 0.0001), 0.55);
			col = mix(sky_horizon_color, sky_top_color, t_sky);

			// Sun & moon discs
			float s_dot = max(dot(dir, normalize(sun_dir)), 0.0);
			col += vec3(1.0, 0.92, 0.72) * smoothstep(0.9985, 0.9996, s_dot) * (1.0 - night_factor);
			float m_dot = max(dot(dir, -normalize(sun_dir)), 0.0);
			col += vec3(0.82, 0.88, 1.0) * smoothstep(0.9988, 0.9996, m_dot) * night_factor;

			// Twinkling stars at night
			if (night_factor > 0.05) {
				vec2 star_uv = floor(dir.xz / (y + 0.25) * 90.0);
				float star = smoothstep(0.993, 0.999, hash21(star_uv));
				col += vec3(0.85, 0.90, 1.0) * star * night_factor * smoothstep(0.05, 0.35, y);
			}

			// Animated drifting clouds
			vec2 uv = dir.xz / (y + 0.18) * 0.45 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
			float n = fbm_clouds(uv);
			float thresh = mix(0.86, 0.34, cloud_density);
			float cloud = smoothstep(thresh, thresh + 0.24, n) * smoothstep(0.02, 0.20, y);
			col = mix(col, cloud_color, cloud * 0.85);
		} else {
			float t_gnd = pow(max(clamp(-y, 0.0, 1.0), 0.0001), 0.6);
			col = mix(sky_horizon_color, sky_ground_color, t_gnd);
		}
		COLOR = col;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

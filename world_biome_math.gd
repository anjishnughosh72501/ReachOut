@tool
class_name WorldBiomeMath
extends RefCounted

const LANDMARK_FOREST := Vector2(-35.0, -35.0)
const LANDMARK_PLAINS := Vector2(215.0, 35.0)
const LANDMARK_DESERT := Vector2(235.0, -210.0)
const LANDMARK_SNOW := Vector2(-30.0, -245.0)

const LANDMARK_PADS: Array[Dictionary] = [
	{"pos": LANDMARK_FOREST, "flat_r": 12.0, "blend_r": 24.0},
	{"pos": LANDMARK_PLAINS, "flat_r": 28.0, "blend_r": 42.0},
	{"pos": LANDMARK_DESERT, "flat_r": 14.0, "blend_r": 26.0},
	{"pos": LANDMARK_SNOW, "flat_r": 12.0, "blend_r": 24.0},
]

const SPAWN_POS := Vector2(262.0, 0.6)

const PATH_LINKS: Array = [
	[SPAWN_POS, LANDMARK_PLAINS],
	[LANDMARK_FOREST, LANDMARK_PLAINS],
	[LANDMARK_PLAINS, LANDMARK_DESERT],
	[LANDMARK_DESERT, LANDMARK_SNOW],
	[LANDMARK_SNOW, LANDMARK_FOREST],
]

const VILLAGE_BLDG_OFFSETS: Array[Vector2] = [
	Vector2(-18.0, -16.0),
	Vector2(18.0, -13.0),
	Vector2(16.0, 17.0),
	Vector2(-13.5, 11.5),
]

var world_seed: int
var world_size: float
var water_level: float
var origin_offset: float = 0.0
var _pad_heights: Array[float] = []

var _forest_noise := FastNoiseLite.new()
var _detail_noise := FastNoiseLite.new()
var _snow_ridge_noise := FastNoiseLite.new()
var _dune_noise := FastNoiseLite.new()
var _plains_noise := FastNoiseLite.new()
var _warp_noise := FastNoiseLite.new()
var _mountain_noise := FastNoiseLite.new()


func _init(p_seed: int = 42, p_world_size: float = 250.0, p_water_level: float = -3.2) -> void:
	world_seed = p_seed
	world_size = p_world_size
	water_level = p_water_level

	_forest_noise.seed = world_seed
	_forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest_noise.frequency = 0.007
	_forest_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_forest_noise.fractal_octaves = 4

	_detail_noise.seed = world_seed + 1337
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.0315
	_detail_noise.fractal_octaves = 3

	_snow_ridge_noise.seed = world_seed + 201
	_snow_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_snow_ridge_noise.frequency = 0.0085
	_snow_ridge_noise.fractal_octaves = 4

	_dune_noise.seed = world_seed + 303
	_dune_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_dune_noise.frequency = 0.009
	_dune_noise.fractal_octaves = 2

	_plains_noise.seed = world_seed + 404
	_plains_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_plains_noise.frequency = 0.0045
	_plains_noise.fractal_octaves = 3

	_warp_noise.seed = world_seed + 555
	_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise.frequency = 0.008
	_warp_noise.fractal_octaves = 2

	_mountain_noise.seed = world_seed + 888
	_mountain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountain_noise.frequency = 0.018
	_mountain_noise.fractal_octaves = 4

	# Anchor Forest center (0, 0) at Y = 0.0
	origin_offset = _sample_raw(0.0, 0.0)["raw_y"]

	_pad_heights.clear()
	for pad in LANDMARK_PADS:
		var p: Vector2 = pad["pos"]
		var raw_y: float = _sample_raw(p.x, p.y)["raw_y"] - origin_offset
		_pad_heights.append(maxf(raw_y, water_level + 1.2))


func _sample_raw(wx: float, wz: float) -> Dictionary:
	var border_x := world_size * 0.5
	var border_z := -world_size * 0.5

	# Organic meandering curve for both mountain ranges and rivers
	var warp_x := _warp_noise.get_noise_2d(wx, wz) * 24.0
	var warp_z := _warp_noise.get_noise_2d(wx + 413.0, wz - 277.0) * 24.0
	var dx := (wx + warp_x) - border_x
	var dz := (wz + warp_z) - border_z

	# Smooth biome blend weights across the 2x2 seams
	var blend_half := 68.0
	var east := smoothstep(-blend_half, blend_half, dx)
	var north := 1.0 - smoothstep(-blend_half, blend_half, dz)

	var w_forest := (1.0 - east) * (1.0 - north)
	var w_plains := east * (1.0 - north)
	var w_snow := (1.0 - east) * north
	var w_desert := east * north

	var detail := _detail_noise.get_noise_2d(wx, wz)

	# 1. Forest: gentle rolling hills
	var h_forest := _forest_noise.get_noise_2d(wx, wz) * 10.0 + detail * 1.4

	# 2. Snowy area: gently elevated alpine hills (easy to traverse)
	var snow_ridge := 1.0 - absf(_snow_ridge_noise.get_noise_2d(wx, wz))
	var h_snow := 2.5 + pow(snow_ridge, 1.35) * 9.5 + detail * 1.4

	# 3. Desert: wind-sculpted sweeping dunes (smooth, walkable)
	var dune_sample := _dune_noise.get_noise_2d(wx * 0.55 + wz * 0.25, wz * 1.45)
	var dune_crest := 1.0 - absf(dune_sample)
	var h_desert := -0.4 + pow(dune_crest, 1.3) * 6.5 + detail * 0.5

	# 4. Plains: wide, gentle, mostly flat rolling meadows
	var h_plains := -0.6 + _plains_noise.get_noise_2d(wx, wz) * 3.5 + detail * 0.45

	var h := h_forest * w_forest + h_snow * w_snow + h_desert * w_desert + h_plains * w_plains

	# --- Outward-Facing Perimeter Mountains (outer rim of the 2x2 world) ---
	var x_min := -world_size * 0.5
	var x_max := world_size * 1.5
	var z_min := -world_size * 1.5
	var z_max := world_size * 0.5

	var edge_wx := wx + warp_x * 0.55
	var edge_wz := wz + warp_z * 0.55
	var d_west := edge_wx - x_min
	var d_east := x_max - edge_wx
	var d_north := edge_wz - z_min
	var d_south := z_max - edge_wz
	var edge_dist := minf(minf(d_west, d_east), minf(d_north, d_south))

	var rim_width := 46.0
	var mountain_mask := clampf(1.0 - smoothstep(0.0, rim_width, edge_dist), 0.0, 1.0)

	if mountain_mask > 0.001:
		var ridge := 1.0 - absf(_mountain_noise.get_noise_2d(wx, wz))
		var crag := pow(ridge, 1.35) * 24.0 + detail * 2.5
		h += smoothstep(0.0, 1.0, mountain_mask) * (12.0 + crag)

	# --- Shallow, Fordable Winding River Borders (Forest<->Plains and Plains<->Desert) ---
	var river_half_width := 20.0
	var r_forest_plains := (1.0 - smoothstep(0.0, river_half_width, absf(dx))) * smoothstep(-14.0, 22.0, dz)
	var r_plains_desert := (1.0 - smoothstep(0.0, river_half_width, absf(dz))) * smoothstep(-14.0, 22.0, dx)
	var river_mask := clampf(maxf(r_forest_plains, r_plains_desert), 0.0, 1.0) * (1.0 - smoothstep(0.15, 0.55, mountain_mask))

	return {
		"raw_y": h,
		"w_forest": w_forest,
		"w_snow": w_snow,
		"w_desert": w_desert,
		"w_plains": w_plains,
		"mountain_mask": mountain_mask,
		"river_mask": river_mask,
	}


func sample(wx: float, wz: float) -> Dictionary:
	var data := _sample_raw(wx, wz)
	var y: float = data["raw_y"] - origin_offset
	var river_mask: float = data["river_mask"]

	# Carve a gentle, fordable riverbed below water_level
	if river_mask > 0.001:
		var bank_blend := smoothstep(0.0, 0.75, river_mask)
		var channel_depth := smoothstep(0.32, 1.0, river_mask) * 1.9
		var target_y := water_level + 1.15 - channel_depth
		y = lerpf(y, target_y, bank_blend)

	# Smoothly level terrain pads under landmarks & village
	var wp := Vector2(wx, wz)
	for i in range(LANDMARK_PADS.size()):
		var pad: Dictionary = LANDMARK_PADS[i]
		var dist := wp.distance_to(pad["pos"])
		var blend_r: float = pad["blend_r"]
		if dist < blend_r:
			var flat_r: float = pad["flat_r"]
			var k := 1.0 - smoothstep(flat_r, blend_r, dist)
			y = lerpf(y, _pad_heights[i], k)

	var path_mask := get_path_mask(wx, wz)
	var bare_earth := 0.0
	if wp.distance_to(LANDMARK_PLAINS) < 10.0:
		bare_earth = maxf(bare_earth, 1.0 - smoothstep(4.0, 10.0, wp.distance_to(LANDMARK_PLAINS)))
	for off in VILLAGE_BLDG_OFFSETS:
		var d_b := wp.distance_to(LANDMARK_PLAINS + off)
		if d_b < 11.0:
			bare_earth = maxf(bare_earth, 1.0 - smoothstep(6.0, 11.0, d_b))

	data["path_mask"] = path_mask
	data["bare_earth"] = bare_earth
	data["patch"] = _detail_noise.get_noise_2d(wx * 1.7, wz * 1.7)
	data["y"] = y
	return data


func get_path_mask(wx: float, wz: float, half_width: float = 3.2) -> float:
	var pt := Vector2(wx, wz)
	var best := 0.0
	for link in PATH_LINKS:
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		var ab := b - a
		var len_sq := ab.length_squared()
		if len_sq < 1.0:
			continue
		var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
		var proj := a + ab * t
		var perp := Vector2(-ab.y, ab.x).normalized()
		# Gentle organic curve that tapers to 0 at both landmark endpoints
		var sway := sin(t * PI * 3.0) * 14.0 * sin(t * PI)
		var dist := pt.distance_to(proj + perp * sway)
		var m := 1.0 - smoothstep(half_width * 0.45, half_width, dist)
		if m > best:
			best = m
	return best


func is_near_landmark_or_path(wx: float, wz: float, path_half_width: float = 4.2) -> bool:
	var wp := Vector2(wx, wz)
	for pad in LANDMARK_PADS:
		var flat_r: float = pad["flat_r"]
		if wp.distance_to(pad["pos"]) < flat_r + 2.5:
			return true
	return get_path_mask(wx, wz, path_half_width) > 0.12


func get_height(wx: float, wz: float) -> float:
	return sample(wx, wz)["y"]


func get_normal(wx: float, wz: float, eps: float = 0.6) -> Vector3:
	var h_l := get_height(wx - eps, wz)
	var h_r := get_height(wx + eps, wz)
	var h_u := get_height(wx, wz - eps)
	var h_d := get_height(wx, wz + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_u - h_d).normalized()


func get_vertex_color(data: Dictionary, normal: Vector3) -> Color:
	var y: float = data["y"]
	var slope := clampf((0.88 - normal.y) * 5.0, 0.0, 1.0)

	# Forest palette
	var fh := clampf((y + 16.0) / 32.0, 0.0, 1.0)
	var c_forest := Color(0.14, 0.26, 0.10).lerp(Color(0.21, 0.36, 0.13), clampf(fh * 1.6, 0.0, 1.0))
	c_forest = c_forest.lerp(Color(0.28, 0.42, 0.16), clampf((fh - 0.55) * 2.2, 0.0, 1.0))
	c_forest = c_forest.lerp(Color(0.25, 0.20, 0.14), slope)

	# Snowy palette (icy blue-white valleys -> bright snow -> dark alpine slate cliffs)
	var sh := clampf((y - 2.0) / 26.0, 0.0, 1.0)
	var c_snow := Color(0.74, 0.82, 0.90).lerp(Color(0.95, 0.97, 1.00), sh)
	var snow_cliff := clampf((0.80 - normal.y) * 5.5, 0.0, 1.0)
	c_snow = c_snow.lerp(Color(0.26, 0.29, 0.35), snow_cliff)

	# Desert palette (warm ochre -> sunlit golden dunes -> terracotta sandstone cliffs)
	var dh := clampf((y + 4.0) / 14.0, 0.0, 1.0)
	var c_desert := Color(0.73, 0.56, 0.33).lerp(Color(0.91, 0.78, 0.52), dh)
	var desert_cliff := clampf((0.82 - normal.y) * 4.5, 0.0, 1.0)
	c_desert = c_desert.lerp(Color(0.56, 0.34, 0.21), desert_cliff)

	# Plains palette (vibrant meadow green -> warm golden grass -> soft dirt slopes)
	var ph := clampf((y + 6.0) / 12.0, 0.0, 1.0)
	var c_plains := Color(0.27, 0.45, 0.15).lerp(Color(0.46, 0.57, 0.20), ph)
	c_plains = c_plains.lerp(Color(0.36, 0.30, 0.19), slope * 0.8)

	# Blend the 4 biomes smoothly
	var wf: float = data["w_forest"]
	var ws: float = data["w_snow"]
	var wd: float = data["w_desert"]
	var wp: float = data["w_plains"]
	var col: Color = c_forest * wf + c_snow * ws + c_desert * wd + c_plains * wp

	# Subtle macro color variation so wide flat areas feel organic
	var macro := clampf(0.94 + (_forest_noise.get_noise_2d(normal.x * 40.0 + y, normal.z * 40.0) * 0.08), 0.86, 1.08)
	col *= macro

	# Rocky mountain border coloration (granite cliffs + snow-dusted peaks)
	var m_mask: float = data["mountain_mask"]
	if m_mask > 0.01:
		var rock_base := Color(0.27, 0.27, 0.30).lerp(Color(0.42, 0.41, 0.43), clampf(normal.y, 0.0, 1.0))
		var snow_cap := smoothstep(14.0, 24.0, y) * smoothstep(0.65, 0.90, normal.y)
		var m_col := rock_base.lerp(Color(0.92, 0.95, 0.99), snow_cap)
		col = col.lerp(m_col, clampf(m_mask * 1.25 + slope * m_mask, 0.0, 1.0))

	# Riverbank pebble/sand & wet riverbed silt
	var r_mask: float = data["river_mask"]
	if r_mask > 0.01:
		var shore_col := Color(0.47, 0.41, 0.30)
		var bed_col := Color(0.16, 0.19, 0.16)
		var wet := smoothstep(0.35, 0.85, r_mask)
		col = col.lerp(shore_col.lerp(bed_col, wet), smoothstep(0.12, 0.65, r_mask))

	# Packed-earth / stone path & bare earth around buildings (dry land)
	var p_mask: float = data.get("path_mask", 0.0)
	var b_mask: float = data.get("bare_earth", 0.0)
	var dirt_mask := maxf(p_mask, b_mask)
	if dirt_mask > 0.01 and r_mask < 0.45:
		var path_col := Color(0.46, 0.38, 0.28)
		col = col.lerp(path_col, clampf(dirt_mask * 0.88, 0.0, 0.88))

	col = col.lerp(col.darkened(0.18), smoothstep(0.05, 0.2, data.get("patch", 0.0)))
	return col


static func build_water_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode blend_mix, cull_back;

	uniform vec3 shallow_color : source_color = vec3(0.22, 0.78, 0.80);
	uniform vec3 deep_color : source_color = vec3(0.08, 0.48, 0.62);

	void vertex() {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y += sin(TIME * 2.2 + wp.x * 0.45 + wp.z * 0.35) * 0.06;
	}

	void fragment() {
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		ALBEDO = mix(deep_color, shallow_color, 0.45 + fresnel * 0.55);
		ROUGHNESS = 0.08;
		METALLIC = 0.0;
		ALPHA = 0.82;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func build_shared_terrain_material(_p_seed: int, roughness: float = 0.95) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = roughness
	return mat

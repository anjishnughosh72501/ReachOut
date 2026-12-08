@tool
class_name WorldBiomeMath
extends RefCounted

const SPAWN_POS := Vector2(315.0, 215.0)
const LANDMARK_PLAINS := Vector2(250.0, 250.0)
const LANDMARK_FOREST_VALLEY := Vector2(-260.0, 240.0)
const LANDMARK_SNOW_PASS := Vector2(-260.0, -260.0)
const LANDMARK_DESERT_CANYON := Vector2(40.0, -290.0)
const LANDMARK_GOAL_CITY := Vector2(360.0, -360.0)

const LANDMARK_PADS: Array[Dictionary] = [
	{"pos": LANDMARK_PLAINS, "flat_r": 38.0, "blend_r": 56.0},
	{"pos": LANDMARK_FOREST_VALLEY, "flat_r": 14.0, "blend_r": 28.0},
	{"pos": LANDMARK_SNOW_PASS, "flat_r": 14.0, "blend_r": 28.0},
	{"pos": LANDMARK_DESERT_CANYON, "flat_r": 16.0, "blend_r": 30.0},
	{"pos": LANDMARK_GOAL_CITY, "flat_r": 34.0, "blend_r": 56.0},
]

# Rotation: Spawn -> Plains Start -> Forest Valley -> Snow Pass -> Desert Canyon -> Goal City
const PATH_LINKS: Array = [
	[SPAWN_POS, LANDMARK_PLAINS],
	[LANDMARK_PLAINS, LANDMARK_FOREST_VALLEY],
	[LANDMARK_FOREST_VALLEY, LANDMARK_SNOW_PASS],
	[LANDMARK_SNOW_PASS, LANDMARK_DESERT_CANYON],
	[LANDMARK_DESERT_CANYON, LANDMARK_GOAL_CITY],
]

const SECONDARY_PATHS: Array = [
	[Vector2(0.0, 245.0), Vector2(15.0, 45.0)],
	[Vector2(15.0, 45.0), LANDMARK_PLAINS],
	[LANDMARK_SNOW_PASS, Vector2(-420.0, -120.0)],
	# Plains township cross-streets connecting houses and town districts
	[Vector2(130.0, 250.0), Vector2(420.0, 250.0)],
	[Vector2(250.0, 125.0), Vector2(250.0, 420.0)],
	[Vector2(145.0, 165.0), Vector2(390.0, 385.0)],
	[Vector2(155.0, 375.0), Vector2(395.0, 155.0)],
	# Desert oasis settlement path
	[LANDMARK_DESERT_CANYON, Vector2(210.0, -180.0)],
	[Vector2(210.0, -180.0), LANDMARK_GOAL_CITY],
]

const SECRET_PATHS: Array = [
	[Vector2(275.0, 120.0), Vector2(265.0, 10.0)],
	[Vector2(265.0, 10.0), Vector2(240.0, -130.0)],
	[LANDMARK_FOREST_VALLEY, Vector2(-420.0, 380.0)],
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


func _init(p_seed: int = 42, p_world_size: float = 1500.0, p_water_level: float = -3.2) -> void:
	world_seed = p_seed
	world_size = p_world_size
	water_level = p_water_level

	_forest_noise.seed = world_seed
	_forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest_noise.frequency = 0.0055
	_forest_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_forest_noise.fractal_octaves = 4

	_detail_noise.seed = world_seed + 1337
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.frequency = 0.025
	_detail_noise.fractal_octaves = 3

	_snow_ridge_noise.seed = world_seed + 201
	_snow_ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_snow_ridge_noise.frequency = 0.0065
	_snow_ridge_noise.fractal_octaves = 4

	_dune_noise.seed = world_seed + 303
	_dune_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_dune_noise.frequency = 0.007
	_dune_noise.fractal_octaves = 2

	_plains_noise.seed = world_seed + 404
	_plains_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_plains_noise.frequency = 0.004
	_plains_noise.fractal_octaves = 3

	_warp_noise.seed = world_seed + 555
	_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise.frequency = 0.004
	_warp_noise.fractal_octaves = 2

	_mountain_noise.seed = world_seed + 888
	_mountain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountain_noise.frequency = 0.012
	_mountain_noise.fractal_octaves = 4

	# Anchor Spawn area at Y = 0.0
	origin_offset = _sample_raw(SPAWN_POS.x, SPAWN_POS.y)["raw_y"]

	_pad_heights.clear()
	for pad in LANDMARK_PADS:
		var p: Vector2 = pad["pos"]
		var raw_y: float = _sample_raw(p.x, p.y)["raw_y"] - origin_offset
		_pad_heights.append(maxf(raw_y + 0.6, water_level + 1.6))


func _sample_raw(wx: float, wz: float) -> Dictionary:
	# Biome quadrants centered around (0, 0) in a 1500x1500 world:
	# SE (x>0, z>0): Plains (Start)
	# SW (x<0, z>0): Forest (Valley)
	# NW (x<0, z<0): Snow (High Pass)
	# NE (x>0, z<0): Desert (Canyon + Goal City)
	var warp_x := _warp_noise.get_noise_2d(wx, wz) * 48.0
	var warp_z := _warp_noise.get_noise_2d(wx + 413.0, wz - 277.0) * 48.0
	var dx := wx + warp_x
	var dz := wz + warp_z

	var blend_half := 110.0
	var east := smoothstep(-blend_half, blend_half, dx)
	var north := 1.0 - smoothstep(-blend_half, blend_half, dz)

	var w_forest := (1.0 - east) * (1.0 - north)
	var w_plains := east * (1.0 - north)
	var w_snow := (1.0 - east) * north
	var w_desert := east * north

	var detail := _detail_noise.get_noise_2d(wx, wz)

	# 1. Forest Valley: rolling hills + gentle natural depressions
	var depression := smoothstep(0.28, 0.65, _forest_noise.get_noise_2d(wx * 0.65 + 900.0, wz * 0.65 - 400.0)) * 3.8
	var h_forest := _forest_noise.get_noise_2d(wx, wz) * 11.0 - depression + detail * 1.4

	# 2. Snow High Pass (Highland Frontier): elevated scenic plateau + natural ridges
	var snow_ridge := 1.0 - absf(_snow_ridge_noise.get_noise_2d(wx, wz))
	var h_snow := 8.5 + pow(snow_ridge, 1.25) * 13.0 + detail * 1.3

	# 3. Desert / Canyon: dramatic elevation differences (tall dunes + basins + plateaus)
	var dune_sample := _dune_noise.get_noise_2d(wx * 0.55 + wz * 0.25, wz * 1.45)
	var dune_crest := 1.0 - absf(dune_sample)
	var desert_macro := _forest_noise.get_noise_2d(wx * 0.7 + 512.0, wz * 0.7 - 310.0) * 10.0
	var h_desert := 1.5 + pow(dune_crest, 1.35) * 14.5 + desert_macro + detail * 0.6

	# 4. Plains / Old Village & Riverlands: sweeping rolling grassy hills
	var h_plains := -0.4 + _plains_noise.get_noise_2d(wx, wz) * 8.5 + detail * 0.65

	var h := h_forest * w_forest + h_snow * w_snow + h_desert * w_desert + h_plains * w_plains

	# --- Interior Mountains in Forest & Snow (traversable through sides & middle) ---
	var wp_raw := Vector2(wx, wz)
	var interior_m := 0.0
	for peak_item in [Vector2(-360.0, 360.0), Vector2(-150.0, 390.0), Vector2(-360.0, -360.0), Vector2(-150.0, -390.0)]:
		var m_peak: Vector2 = peak_item
		var rel: Vector2 = wp_raw - m_peak
		var dm: float = rel.length()
		# Gentle walkable ring + open middle valley + traversable east/west/south/north side saddles
		var outer_rise := 1.0 - smoothstep(22.0, 92.0, dm)
		var inner_bowl := smoothstep(14.0, 30.0, dm)
		var side_pass := 1.0 - 0.55 * maxf(1.0 - smoothstep(0.0, 22.0, absf(rel.x)), 1.0 - smoothstep(0.0, 22.0, absf(rel.y)))
		interior_m = maxf(interior_m, outer_rise * inner_bowl * side_pass)
	if interior_m > 0.001:
		var m_ridge := 1.0 - absf(_mountain_noise.get_noise_2d(wx * 1.1, wz * 1.1))
		h += smoothstep(0.0, 1.0, interior_m) * (10.5 + pow(m_ridge, 1.2) * 9.5)

	# Carve walkable cave-tunnel passes into each mountain's inner valley
	for cave_item in [Vector2(-360.0, 322.0), Vector2(-150.0, 352.0), Vector2(-360.0, -322.0), Vector2(-150.0, -352.0)]:
		var cave_pos: Vector2 = cave_item
		var dc: float = wp_raw.distance_to(cave_pos)
		if dc < 24.0:
			var cave_cut := 1.0 - smoothstep(8.0, 24.0, dc)
			h -= cave_cut * 12.0

	# --- Sand Dune Mountains between Plains (z>0) and Desert (z<0) ---
	# Guides player to rotate: Plains -> Forest -> Snow -> Desert -> Goal City
	# Secret Dune Cleft at (265, 10) lowers the wall slightly for a hidden pass
	var cleft_dist := Vector2(wx - 265.0, wz - 10.0).length()
	var cleft_cut := 1.0 - smoothstep(10.0, 34.0, cleft_dist)
	var dune_wall := (1.0 - smoothstep(0.0, 82.0, absf(dz))) * smoothstep(20.0, 140.0, dx) * (1.0 - cleft_cut * 0.85)
	if dune_wall > 0.001:
		var wall_ridge := 1.0 - absf(_dune_noise.get_noise_2d(wx * 0.9, wz * 1.8))
		h += smoothstep(0.0, 1.0, dune_wall) * (16.0 + pow(wall_ridge, 1.2) * 14.0)

	# --- Outward-Facing Outer World Perimeter Mountains (+-750m) ---
	var half_world := world_size * 0.5
	var edge_wx := wx + warp_x * 0.5
	var edge_wz := wz + warp_z * 0.5
	var edge_dist := minf(
		minf(edge_wx + half_world, half_world - edge_wx),
		minf(edge_wz + half_world, half_world - edge_wz)
	)
	var rim_width := 95.0
	var mountain_mask := clampf(1.0 - smoothstep(0.0, rim_width, edge_dist), 0.0, 1.0)
	if mountain_mask > 0.001:
		var ridge := 1.0 - absf(_mountain_noise.get_noise_2d(wx, wz))
		var crag := pow(ridge, 1.35) * 28.0 + detail * 2.5
		h += smoothstep(0.0, 1.0, mountain_mask) * (14.0 + crag)

	# --- Winding River (Forest<->Plains south & Snow<->Desert north) ---
	var river_half_width := 22.0
	var r_south := (1.0 - smoothstep(0.0, river_half_width, absf(dx))) * smoothstep(-20.0, 40.0, dz)
	var r_north := (1.0 - smoothstep(0.0, river_half_width, absf(dx - 110.0))) * smoothstep(20.0, 90.0, -dz)
	var river_mask := clampf(maxf(r_south, r_north), 0.0, 1.0) * (1.0 - smoothstep(0.15, 0.55, mountain_mask)) * (1.0 - smoothstep(0.2, 0.6, dune_wall))

	return {
		"raw_y": h,
		"w_forest": w_forest,
		"w_snow": w_snow,
		"w_desert": w_desert,
		"w_plains": w_plains,
		"mountain_mask": maxf(mountain_mask, interior_m * 0.85),
		"interior_mountain": interior_m,
		"dune_wall": dune_wall,
		"river_mask": river_mask,
	}


func sample(wx: float, wz: float) -> Dictionary:
	var data := _sample_raw(wx, wz)
	var y: float = data["raw_y"] - origin_offset
	var river_mask: float = data["river_mask"]

	if river_mask > 0.001:
		var bank_blend := smoothstep(0.0, 0.75, river_mask)
		var channel_depth := smoothstep(0.32, 1.0, river_mask) * 1.9
		var target_y := water_level + 1.15 - channel_depth
		y = lerpf(y, target_y, bank_blend)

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
	if wp.distance_to(LANDMARK_GOAL_CITY) < 14.0:
		bare_earth = maxf(bare_earth, 1.0 - smoothstep(6.0, 14.0, wp.distance_to(LANDMARK_GOAL_CITY)))
	for off in VILLAGE_BLDG_OFFSETS:
		var d_b := wp.distance_to(LANDMARK_PLAINS + off)
		if d_b < 11.0:
			bare_earth = maxf(bare_earth, 1.0 - smoothstep(6.0, 11.0, d_b))

	data["path_mask"] = path_mask
	data["bare_earth"] = bare_earth
	data["patch"] = _detail_noise.get_noise_2d(wx * 1.7, wz * 1.7)
	data["y"] = y

	# Classify terrain into functional tiers: walkable / elevated / restricted
	var tier := "walkable"
	if data["mountain_mask"] > 0.45 or data.get("dune_wall", 0.0) > 0.65:
		tier = "restricted"
	elif y > 6.5:
		tier = "elevated"
	data["terrain_tier"] = tier
	return data


func get_path_mask(wx: float, wz: float, half_width: float = 3.5) -> float:
	var pt := Vector2(wx, wz)
	var best := _sample_path_list(pt, PATH_LINKS, half_width, 26.0)
	best = maxf(best, _sample_path_list(pt, SECONDARY_PATHS, half_width * 0.72, 16.0))
	best = maxf(best, _sample_path_list(pt, SECRET_PATHS, half_width * 0.55, 12.0))
	return best


func _sample_path_list(pt: Vector2, links: Array, half_width: float, sway_amp: float) -> float:
	var best := 0.0
	for link in links:
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		var ab := b - a
		var len_sq := ab.length_squared()
		if len_sq < 1.0:
			continue
		var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
		var proj := a + ab * t
		var perp := Vector2(-ab.y, ab.x).normalized()
		var sway := sin(t * PI * 3.0) * sway_amp * sin(t * PI)
		var dist := pt.distance_to(proj + perp * sway)
		var m := 1.0 - smoothstep(half_width * 0.45, half_width, dist)
		if m > best:
			best = m
	return best


func is_near_landmark_or_path(wx: float, wz: float, path_half_width: float = 4.5) -> bool:
	var wp := Vector2(wx, wz)
	for pad in LANDMARK_PADS:
		var flat_r: float = pad["flat_r"]
		if wp.distance_to(pad["pos"]) < flat_r + 2.5:
			return true
	# Keep bridges, route waypoints, caves, and secret/secondary discoveries clear
	for extra_pos in [
		Vector2(0.0, 245.0), Vector2(110.0, -310.0), Vector2(-260.0, -10.0),
		Vector2(-110.0, -275.0), Vector2(200.0, -325.0),
		Vector2(15.0, 45.0), Vector2(-420.0, -120.0), Vector2(265.0, 10.0), Vector2(-420.0, 380.0),
		Vector2(-360.0, 322.0), Vector2(-150.0, 352.0), Vector2(-360.0, -322.0), Vector2(-150.0, -352.0),
	]:
		if wp.distance_to(extra_pos) < 9.5:
			return true
	return get_path_mask(wx, wz, path_half_width) > 0.12


func get_biome_and_ground_hooks(wx: float, wz: float) -> Dictionary:
	var data := sample(wx, wz)
	var wf: float = data["w_forest"]
	var ws: float = data["w_snow"]
	var wd: float = data["w_desert"]
	var wp: float = data["w_plains"]

	var biome := "Plains"
	var best_w := wp
	if wf > best_w:
		best_w = wf; biome = "Forest"
	if ws > best_w:
		best_w = ws; biome = "Snow"
	if wd > best_w:
		biome = "Desert"

	var ground := "grass"
	if data["river_mask"] > 0.35:
		ground = "riverbed"
	elif data["path_mask"] > 0.25 or data["bare_earth"] > 0.25:
		ground = "dirt_path"
	elif data["mountain_mask"] > 0.35:
		ground = "rock"
	elif biome == "Snow":
		ground = "snow"
	elif biome == "Desert":
		ground = "sand"

	var route := "start_plains"
	var region_name := "Old Village"
	var p := Vector2(wx, wz)
	if p.distance_to(LANDMARK_GOAL_CITY) < 70.0:
		route = "goal_city"
		region_name = "Goal City"
	elif data["river_mask"] > 0.15:
		region_name = "Riverlands"
	elif biome == "Forest":
		route = "forest_valley"
		region_name = "Whispering Woods"
	elif biome == "Snow":
		route = "snow_pass"
		region_name = "Highland Frontier"
	elif biome == "Desert":
		route = "desert_canyon"
		region_name = "Highland Frontier"

	return {"biome": biome, "region_name": region_name, "ground_type": ground, "route": route}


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

	var fh := clampf((y + 14.0) / 28.0, 0.0, 1.0)
	var c_forest := Color(0.11, 0.25, 0.09).lerp(Color(0.19, 0.37, 0.12), clampf(fh * 1.6, 0.0, 1.0))
	c_forest = c_forest.lerp(Color(0.26, 0.44, 0.15), clampf((fh - 0.55) * 2.2, 0.0, 1.0))
	c_forest = c_forest.lerp(Color(0.24, 0.19, 0.13), slope)

	var sh := clampf((y - 2.0) / 24.0, 0.0, 1.0)
	var c_snow := Color(0.68, 0.80, 0.94).lerp(Color(0.96, 0.98, 1.00), sh)
	var snow_cliff := clampf((0.80 - normal.y) * 5.5, 0.0, 1.0)
	c_snow = c_snow.lerp(Color(0.24, 0.28, 0.36), snow_cliff)

	var dh := clampf((y + 4.0) / 18.0, 0.0, 1.0)
	var c_desert := Color(0.80, 0.59, 0.31).lerp(Color(0.95, 0.81, 0.50), dh)
	var desert_cliff := clampf((0.82 - normal.y) * 4.5, 0.0, 1.0)
	c_desert = c_desert.lerp(Color(0.62, 0.34, 0.20), desert_cliff)

	var ph := clampf((y + 6.0) / 12.0, 0.0, 1.0)
	var c_plains := Color(0.26, 0.48, 0.14).lerp(Color(0.48, 0.62, 0.19), ph)
	c_plains = c_plains.lerp(Color(0.36, 0.29, 0.18), slope * 0.8)

	var wf: float = data["w_forest"]
	var ws: float = data["w_snow"]
	var wd: float = data["w_desert"]
	var wp: float = data["w_plains"]
	var col: Color = c_forest * wf + c_snow * ws + c_desert * wd + c_plains * wp

	var dune_wall: float = data.get("dune_wall", 0.0)
	if dune_wall > 0.01:
		col = col.lerp(Color(0.86, 0.69, 0.42), clampf(dune_wall * 1.1, 0.0, 1.0))

	var m_mask: float = data["mountain_mask"]
	if m_mask > 0.01:
		var rock_base := Color(0.27, 0.27, 0.30).lerp(Color(0.42, 0.41, 0.43), clampf(normal.y, 0.0, 1.0))
		var snow_cap := smoothstep(14.0, 24.0, y) * smoothstep(0.65, 0.90, normal.y)
		var m_col := rock_base.lerp(Color(0.92, 0.95, 0.99), snow_cap)
		col = col.lerp(m_col, clampf(m_mask * 1.25 + slope * m_mask, 0.0, 1.0))

	var r_mask: float = data["river_mask"]
	if r_mask > 0.01:
		var shore_col := Color(0.47, 0.41, 0.30)
		var bed_col := Color(0.16, 0.19, 0.16)
		var wet := smoothstep(0.35, 0.85, r_mask)
		col = col.lerp(shore_col.lerp(bed_col, wet), smoothstep(0.12, 0.65, r_mask))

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
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = roughness
	return mat

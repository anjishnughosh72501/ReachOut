@tool
extends Node3D

@export_tool_button("Generate / Refresh Landmarks & Paths") var refresh_button = _generate_landmarks
@export var world_seed: int = 42
@export var world_size: float = 1500.0
@export var water_level: float = -3.2

const PREFAB_DIR := "res://assets/prefabs/"
const NATURE_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"

var _math: WorldBiomeMath
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var existing := get_node_or_null("_GeneratedLandmarks")
	if existing == null:
		_generate_landmarks()
	else:
		_ensure_bridge_collisions(existing)


func _ensure_bridge_collisions(root: Node) -> void:
	for group in root.get_children():
		for child in group.get_children():
			if "Bridge" in child.scene_file_path and not _has_static_body(child):
				_add_exact_mesh_collision(child)


func _has_static_body(node: Node) -> bool:
	if node is StaticBody3D:
		return true
	for child in node.get_children():
		if _has_static_body(child):
			return true
	return false


func _generate_landmarks() -> void:
	var old := get_node_or_null("_GeneratedLandmarks")
	if old != null:
		remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "_GeneratedLandmarks"
	add_child(root)
	_set_editor_owner(root)

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	_rng.seed = world_seed + 9090

	_build_plains_start_hamlet(root)
	_build_forest_valley(root)
	_build_riverlands(root)
	_build_snow_pass(root)
	_build_desert_canyon(root)
	_build_goal_city(root)
	_build_waypoints(root)
	_build_secondary_and_secret_discoveries(root)
	_build_caves(root)
	_build_environmental_storytelling(root)
	_build_distant_mountain_ring(root)
	_build_connecting_paths(root)


func _set_editor_owner(node: Node) -> void:
	if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
		node.owner = get_tree().edited_scene_root


func _build_plains_start_hamlet(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_PLAINS
	var grp := Node3D.new()
	grp.name = "PlainsStartHamlet"
	parent.add_child(grp)
	_set_editor_owner(grp)

	var inn_off := Vector2(-18.0, -16.0)
	var house_off := Vector2(18.0, -13.0)
	var smith_off := Vector2(16.0, 17.0)
	var stand_off := Vector2(-13.5, 11.5)

	_place_prefab(grp, PREFAB_DIR + "fantasy_inn.tscn", c + inn_off, atan2(-inn_off.x, -inn_off.y))
	_place_prefab(grp, PREFAB_DIR + "fantasy_house.tscn", c + house_off, atan2(-house_off.x, -house_off.y))
	_place_prefab(grp, PREFAB_DIR + "blacksmith.tscn", c + smith_off, atan2(-smith_off.x, -smith_off.y))

	# Additional Plains village buildings (all with standardized trimesh collision)
	var stable_off := Vector2(-28.0, 4.0)
	var barracks_off := Vector2(2.0, -28.0)
	var sawmill_off := Vector2(-26.0, 22.0)
	var house1_off := Vector2(28.0, 4.0)
	var house2_off := Vector2(-2.0, 28.0)
	_place_prefab(grp, PREFAB_DIR + "fantasy_stable.tscn", c + stable_off, atan2(-stable_off.x, -stable_off.y))
	_place_prefab(grp, PREFAB_DIR + "fantasy_barracks.tscn", c + barracks_off, atan2(-barracks_off.x, -barracks_off.y))
	_place_prefab(grp, PREFAB_DIR + "fantasy_sawmill.tscn", c + sawmill_off, atan2(-sawmill_off.x, -sawmill_off.y))
	_place_prefab(grp, PREFAB_DIR + "fantasy_house_var1.tscn", c + house1_off, atan2(-house1_off.x, -house1_off.y))
	_place_prefab(grp, PREFAB_DIR + "fantasy_house_var2.tscn", c + house2_off, atan2(-house2_off.x, -house2_off.y))

	_place_prefab(grp, PREFAB_DIR + "well.tscn", c, 0.2)
	_place_prefab(grp, PREFAB_DIR + "market_stand.tscn", c + stand_off, atan2(-stand_off.x, -stand_off.y))
	_place_prefab(grp, PREFAB_DIR + "cart.tscn", c + Vector2(6.5, 6.5), -0.9)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", c + Vector2(-5.5, -4.5), 0.5)

	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", c + inn_off + Vector2(6.5, 5.5), 0.4)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", c + inn_off + Vector2(8.0, 4.5), 0.9)
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", c + inn_off + Vector2(-7.5, 6.5), 0.6)
	_place_prop(grp, NATURE_DIR + "Plant Big.glb", c + inn_off + Vector2(-6.5, -5.0), 0.2, 1.4, false)
	_place_prop(grp, NATURE_DIR + "Fern.glb", c + house_off + Vector2(5.5, 5.0), 1.1, 1.3, false)
	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", c + house_off + Vector2(-5.5, 5.5), 0.2)
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", c + house_off + Vector2(7.0, -3.5), 1.4)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", c + smith_off + Vector2(-6.0, -4.5), 0.7)
	_place_prefab(grp, PREFAB_DIR + "hay.tscn", c + stand_off + Vector2(-5.5, -3.5), 0.2)

	# Medium-dense randomized medieval buildings across the Plains biome
	_build_plains_settlement_outskirts(grp, c)

	# Small decorative village garden by the Inn & House
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", c + Vector2(-2.0, -14.0), 0.0)
	_place_prop(grp, NATURE_DIR + "Flower Group.glb", c + Vector2(-2.0, -12.0), 0.3, 0.55, false)
	_place_prop(grp, NATURE_DIR + "Flower Group.glb", c + Vector2(0.5, -12.2), 1.4, 0.50, false)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", c + Vector2(2.5, -11.5), -0.4)


func _build_plains_settlement_outskirts(parent: Node3D, hamlet_center: Vector2) -> void:
	var bldg_pool := [
		"fantasy_house.tscn",
		"fantasy_house_var1.tscn",
		"fantasy_house_var2.tscn",
		"fantasy_inn.tscn",
		"blacksmith.tscn",
		"fantasy_stable.tscn",
		"fantasy_barracks.tscn",
		"fantasy_sawmill.tscn",
		"market_stand.tscn",
		"mill.tscn",
	]
	var clutter_pool := ["barrel.tscn", "crate.tscn", "bench.tscn", "fence.tscn", "hay.tscn", "cart.tscn"]

	var placed_pts: Array[Vector2] = [hamlet_center, WorldBiomeMath.SPAWN_POS]
	var target_buildings := 58
	var placed := 0
	var tries := 0
	var min_spacing_sq := 17.5 * 17.5

	while placed < target_buildings and tries < 900:
		tries += 1
		var p := Vector2(_rng.randf_range(95.0, 480.0), _rng.randf_range(105.0, 480.0))
		if p.distance_to(hamlet_center) < 48.0 or p.distance_to(WorldBiomeMath.SPAWN_POS) < 24.0:
			continue
		if _math.is_near_landmark_or_path(p.x, p.y, 6.5):
			continue

		var too_close := false
		for o in placed_pts:
			if p.distance_squared_to(o) < min_spacing_sq:
				too_close = true
				break
		if too_close:
			continue

		var data := _math.sample(p.x, p.y)
		if data["y"] < water_level + 1.2 or data["river_mask"] > 0.08 or data.get("dune_wall", 0.0) > 0.15:
			continue
		if _math.get_normal(p.x, p.y).y < 0.85:
			continue

		var b_file: String = bldg_pool[_rng.randi_range(0, bldg_pool.size() - 1)]
		var rot_y := _rng.randf_range(0.0, TAU)
		_place_prefab(parent, PREFAB_DIR + b_file, p, rot_y)

		# Add 1-2 small village props beside each building
		var c_file: String = clutter_pool[_rng.randi_range(0, clutter_pool.size() - 1)]
		var side := Vector2(cos(rot_y), sin(rot_y)) * _rng.randf_range(6.5, 9.0)
		_place_prefab(parent, PREFAB_DIR + c_file, p + side, _rng.randf_range(0.0, TAU))

		placed_pts.append(p)
		placed += 1


func _build_riverlands(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RiverlandsCrossings"
	parent.add_child(grp)
	_set_editor_owner(grp)

	# South wooden bridge crossing between Old Village (Plains) & Whispering Woods
	_place_bridge(grp, Vector2(0.0, 245.0), 0.02)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", Vector2(20.0, 232.0), -0.8)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", Vector2(-18.0, 230.0), 0.5)

	# North wooden bridge crossing between Desert Canyon & Goal City
	_place_bridge(grp, Vector2(110.0, -310.0), -0.22)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", Vector2(88.0, -296.0), 0.0)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", Vector2(130.0, -298.0), 1.2)


func _place_bridge(parent: Node3D, pos_2d: Vector2, rot_y: float) -> void:
	var path := PREFAB_DIR + "wooden_bridge.tscn"
	if not ResourceLoader.exists(path):
		return
	var res := load(path)
	if not (res is PackedScene):
		return
	var inst := (res as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	var bridge := inst as Node3D
	# Seat bridge deck just above water_level so approaches meet the riverbanks cleanly
	bridge.position = Vector3(pos_2d.x, water_level + 0.55, pos_2d.y)
	bridge.rotation = Vector3(0.0, rot_y, 0.0)
	parent.add_child(bridge)
	_set_editor_owner(bridge)


func _build_forest_valley(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_FOREST_VALLEY
	var grp := Node3D.new()
	grp.name = "ForestValleyGazebo"
	parent.add_child(grp)
	_set_editor_owner(grp)

	_place_prefab(grp, PREFAB_DIR + "gazebo.tscn", c, 0.4)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", c + Vector2(8.0, 6.0), 0.0)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", c + Vector2(-7.0, 4.8), 0.8)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", c + Vector2(7.0, -5.0), -2.3)
	_place_prefab(grp, PREFAB_DIR + "well.tscn", c + Vector2(-8.5, -7.5), 0.3)


func _build_snow_pass(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_SNOW_PASS
	var grp := Node3D.new()
	grp.name = "SnowHighPassLookout"
	parent.add_child(grp)
	_set_editor_owner(grp)

	_place_prefab(grp, PREFAB_DIR + "bell_tower.tscn", c, 0.2)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", c + Vector2(6.5, 5.8), 0.0)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", c + Vector2(-5.8, 4.5), 0.5)
	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", c + Vector2(-6.8, 3.2), 0.1)
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", c + Vector2(8.2, -3.8), 0.8)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", c + Vector2(9.5, 2.0), -1.1)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", c + Vector2(-9.0, -6.0), 0.6)


func _build_desert_canyon(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_DESERT_CANYON
	var grp := Node3D.new()
	grp.name = "DesertCanyonOutpost"
	parent.add_child(grp)
	_set_editor_owner(grp)

	_place_prefab(grp, PREFAB_DIR + "mill.tscn", c + Vector2(0.0, -6.0), -0.5)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", c + Vector2(-6.8, 6.8), 0.0)
	_place_prefab(grp, PREFAB_DIR + "cart.tscn", c + Vector2(8.0, 6.0), 1.2)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", c + Vector2(-10.5, -5.0), 0.7)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", c + Vector2(5.2, 4.0), 0.3)


func _build_goal_city(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_GOAL_CITY
	var grp := Node3D.new()
	grp.name = "GoalMainCity"
	parent.add_child(grp)
	_set_editor_owner(grp)

	_place_prefab(grp, PREFAB_DIR + "fantasy_inn.tscn", c + Vector2(-20.0, -18.0), 0.5)
	_place_prefab(grp, PREFAB_DIR + "fantasy_house.tscn", c + Vector2(20.0, -15.0), -0.7)
	_place_prefab(grp, PREFAB_DIR + "blacksmith.tscn", c + Vector2(18.0, 18.0), -2.4)
	_place_prefab(grp, PREFAB_DIR + "bell_tower.tscn", c + Vector2(-18.0, 18.0), 2.3)
	_place_prefab(grp, PREFAB_DIR + "well.tscn", c, 0.0)
	_place_prefab(grp, PREFAB_DIR + "market_stand.tscn", c + Vector2(-10.0, 7.0), 0.9)
	_place_prefab(grp, PREFAB_DIR + "market_stand.tscn", c + Vector2(10.0, 6.0), -0.9)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", c + Vector2(0.0, -10.0), 0.0)

	# Cheap distant goal beacon spire (always visible from spawn 1000+ m away)
	var spire := _build_distant_goal_spire()
	var gy := _math.get_height(c.x, c.y)
	spire.position = Vector3(c.x, gy, c.y)
	grp.add_child(spire)
	_set_editor_owner(spire)


func _build_waypoints(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RouteWaypoints"
	parent.add_child(grp)
	_set_editor_owner(grp)

	# Interest points every ~220-260m (30-60s of walking) along the rotation
	var stops := [
		{"pos": Vector2(0.0, 245.0), "asset": "bonfire.tscn", "extra": "bench.tscn"},
		{"pos": Vector2(-260.0, -10.0), "asset": "village_rocks.tscn", "extra": "bonfire.tscn"},
		{"pos": Vector2(-110.0, -275.0), "asset": "cart.tscn", "extra": "crate.tscn"},
		{"pos": Vector2(200.0, -325.0), "asset": "bonfire.tscn", "extra": "fence.tscn"},
	]
	for s in stops:
		var p: Vector2 = s["pos"]
		_place_prefab(grp, PREFAB_DIR + s["asset"], p, 0.4)
		_place_prefab(grp, PREFAB_DIR + s["extra"], p + Vector2(4.5, 3.5), 1.1)


func _build_secondary_and_secret_discoveries(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SecondaryAndSecretRoutes"
	parent.add_child(grp)
	_set_editor_owner(grp)

	# Secondary: Riverside Scenic Overlook (15, 45)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", Vector2(15.0, 45.0), -1.2)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", Vector2(19.0, 47.0), 0.0)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", Vector2(11.0, 42.0), 0.7)

	# Secondary: Western Highland Cliff Overlook (-420, -120)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", Vector2(-420.0, -120.0), 0.8)
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", Vector2(-424.0, -116.0), 0.8)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", Vector2(-415.0, -124.0), 1.4)

	# Secret: Hidden Dune Cleft Oasis (265, 10)
	_place_prefab(grp, PREFAB_DIR + "cart.tscn", Vector2(265.0, 10.0), 0.6)
	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", Vector2(268.0, 12.0), 0.2)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", Vector2(262.0, 8.0), 0.0)
	_place_prefab(grp, PREFAB_DIR + "well.tscn", Vector2(270.0, 6.0), 1.1)

	# Secret: Hidden Whispering Woods Shrine Clearing (-420, 380)
	_place_prefab(grp, PREFAB_DIR + "gazebo.tscn", Vector2(-420.0, 380.0), 0.9)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", Vector2(-414.0, 384.0), -0.6)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", Vector2(-425.0, 376.0), 0.0)


func _build_caves(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "MountainCaves"
	parent.add_child(grp)
	_set_editor_owner(grp)

	# Forest / Jungle mountain caves & inner valleys
	_build_single_cave(grp, Vector2(-360.0, 322.0), Vector2(-360.0, 360.0), true)
	_build_single_cave(grp, Vector2(-150.0, 352.0), Vector2(-150.0, 390.0), true)
	# Snow mountain caves & inner valleys
	_build_single_cave(grp, Vector2(-360.0, -322.0), Vector2(-360.0, -360.0), false)
	_build_single_cave(grp, Vector2(-150.0, -352.0), Vector2(-150.0, -390.0), false)


func _build_single_cave(parent: Node3D, center: Vector2, inner_valley: Vector2, open_south: bool) -> void:
	var dir_z := -1.0 if open_south else 1.0
	var floor_y := _math.get_height(center.x, center.y)
	# Frame cave tunnel sides and overhead arch with large Rock Medium boulders
	var rock_spots := [
		{"off": Vector2(-5.5, 0.0), "h": 0.0, "sc": 5.5, "rot": 0.4},
		{"off": Vector2(5.5, 0.0), "h": 0.0, "sc": 5.5, "rot": 2.1},
		{"off": Vector2(-4.5, dir_z * 5.0), "h": 0.0, "sc": 5.8, "rot": 1.2},
		{"off": Vector2(4.5, dir_z * 5.0), "h": 0.0, "sc": 5.8, "rot": 0.8},
		# Overhead rock roof arch (open at the far end so player walks into the inner valley)
		{"off": Vector2(0.0, dir_z * 1.5), "h": 5.2, "sc": 6.8, "rot": 0.5},
		{"off": Vector2(0.0, dir_z * 5.0), "h": 5.5, "sc": 6.4, "rot": 2.4},
	]
	for rs in rock_spots:
		var p: Vector2 = center + rs["off"]
		_place_prop(parent, NATURE_DIR + "Rock Medium.glb", p, rs["rot"], rs["sc"], true, floor_y + rs["h"] - _math.get_height(p.x, p.y))

	_place_prefab(parent, PREFAB_DIR + "bonfire.tscn", center + Vector2(0.0, dir_z * 2.5), 0.0)
	_place_prefab(parent, PREFAB_DIR + "crate.tscn", center + Vector2(-2.5, dir_z * 3.5), 0.5)
	_place_prefab(parent, PREFAB_DIR + "barrel.tscn", center + Vector2(2.6, dir_z * 3.2), 1.1)

	# Inner mountain valley campsite reward inside the crater
	_place_prefab(parent, PREFAB_DIR + "well.tscn", inner_valley, 0.3)
	_place_prefab(parent, PREFAB_DIR + "bonfire.tscn", inner_valley + Vector2(5.0, 4.0), 0.0)
	_place_prefab(parent, PREFAB_DIR + "bench.tscn", inner_valley + Vector2(-4.5, 3.5), 0.8)


func _build_environmental_storytelling(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "EnvironmentalStorytelling"
	parent.add_child(grp)
	_set_editor_owner(grp)

	# 1. Abandoned Traveler's Camp at the Whispering Woods edge
	var camp := Vector2(-125.0, 195.0)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", camp, 0.0)
	_place_prefab(grp, PREFAB_DIR + "cart.tscn", camp + Vector2(5.5, -3.0), 2.1)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", camp + Vector2(-3.2, 2.4), 0.7)
	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", camp + Vector2(-4.4, 1.5), 1.4)
	_place_prefab(grp, PREFAB_DIR + "bench.tscn", camp + Vector2(2.5, 4.0), -0.9)

	# 2. Riverlands Small Ruins & Waterfall Feature
	var falls := Vector2(6.0, 130.0)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", falls + Vector2(-5.0, 0.0), 0.4)
	_place_prefab(grp, PREFAB_DIR + "well.tscn", falls + Vector2(9.0, 4.0), 0.9)
	_place_prefab(grp, PREFAB_DIR + "fence.tscn", falls + Vector2(12.0, -2.0), 1.3)
	_build_waterfall_feature(grp, falls)

	# 3. Highland Frontier Isolated Watch-Ruins
	var ruins := Vector2(-165.0, -195.0)
	_place_prefab(grp, PREFAB_DIR + "gazebo.tscn", ruins, 1.1)
	_place_prefab(grp, PREFAB_DIR + "bonfire.tscn", ruins + Vector2(5.5, 4.5), 0.0)
	_place_prefab(grp, PREFAB_DIR + "village_rocks.tscn", ruins + Vector2(-7.0, -5.5), 0.6)

	# 4. Desert Caravan Wreckage
	var wreck := Vector2(155.0, -245.0)
	_place_prefab(grp, PREFAB_DIR + "cart.tscn", wreck, -1.8)
	_place_prefab(grp, PREFAB_DIR + "barrel.tscn", wreck + Vector2(4.2, 2.5), 0.5)
	_place_prefab(grp, PREFAB_DIR + "crate.tscn", wreck + Vector2(-3.8, 3.0), 1.2)
	_place_prefab(grp, PREFAB_DIR + "hay.tscn", wreck + Vector2(2.0, -4.0), 0.4)


func _build_waterfall_feature(parent: Node3D, pos_2d: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 3.2
	var h := 6.5
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-w, h, -1.5))
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(w, h, -1.5))
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(w * 1.15, 0.0, 1.2))
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-w, h, -1.5))
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(w * 1.15, 0.0, 1.2))
	st.set_normal(Vector3.FORWARD); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-w * 1.15, 0.0, 1.2))

	var wf := MeshInstance3D.new()
	wf.name = "RiverlandsWaterfall"
	wf.mesh = st.commit()
	wf.position = Vector3(pos_2d.x, water_level, pos_2d.y)
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode blend_mix, cull_disabled;
	void fragment() {
		float foam = sin(UV.y * 18.0 - TIME * 5.5) * 0.5 + 0.5;
		ALBEDO = mix(vec3(0.22, 0.78, 0.80), vec3(0.88, 0.96, 1.0), foam * 0.45);
		ALPHA = 0.80;
		ROUGHNESS = 0.1;
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	wf.material_override = mat
	wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wf)
	_set_editor_owner(wf)


func _place_prefab(parent: Node3D, path: String, pos_2d: Vector2, rot_y: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var res := load(path)
	if not (res is PackedScene):
		return
	var inst := (res as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	var prop := inst as Node3D
	prop.position = Vector3(pos_2d.x, _math.get_height(pos_2d.x, pos_2d.y), pos_2d.y)
	prop.rotation = Vector3(0.0, rot_y, 0.0)
	parent.add_child(prop)
	_set_editor_owner(prop)


func _build_distant_goal_spire() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_r := 4.5
	var top_y := 58.0
	var sides := 6
	var apex := Vector3(0.0, top_y, 0.0)
	for i in range(sides):
		var a0 := float(i) / float(sides) * TAU
		var a1 := float(i + 1) / float(sides) * TAU
		var v0 := Vector3(cos(a0) * base_r, 0.0, sin(a0) * base_r)
		var v1 := Vector3(cos(a1) * base_r, 0.0, sin(a1) * base_r)
		var n := (v0 + v1).normalized()
		st.set_normal(n); st.add_vertex(v0)
		st.set_normal(n); st.add_vertex(v1)
		st.set_normal(Vector3.UP); st.add_vertex(apex)

	var mi := MeshInstance3D.new()
	mi.name = "GoalBeaconSpire"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.32)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.35)
	mat.emission_energy_multiplier = 0.6
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 0.0
	return mi


func _build_distant_mountain_ring(parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segments := 48
	# Square is +-750m (corners at ~1060m), so place distant peaks well outside at 1120-1320m
	var inner_r := 1120.0
	var outer_r := 1320.0
	var base_y := -18.0

	for i in range(segments):
		var a0 := float(i) / float(segments) * TAU
		var a1 := float(i + 1) / float(segments) * TAU
		var am := (a0 + a1) * 0.5
		var peak_h := 115.0 + sin(float(i) * 2.3) * 38.0 + cos(float(i) * 4.1) * 22.0

		var v_in0 := Vector3(cos(a0) * inner_r, base_y, sin(a0) * inner_r)
		var v_in1 := Vector3(cos(a1) * inner_r, base_y, sin(a1) * inner_r)
		var v_mid := Vector3(cos(am) * (inner_r - 35.0), base_y, sin(am) * (inner_r - 35.0))
		var v_peak := Vector3(cos(am) * ((inner_r + outer_r) * 0.5), peak_h, sin(am) * ((inner_r + outer_r) * 0.5))

		var c_base := Color(0.36, 0.42, 0.50)
		var c_peak := Color(0.90, 0.94, 0.99)

		for tri in [[v_in0, v_mid, v_peak], [v_mid, v_in1, v_peak]]:
			var v0: Vector3 = tri[0]
			var v1: Vector3 = tri[1]
			var v2: Vector3 = tri[2]
			var n: Vector3 = (v1 - v0).cross(v2 - v0).normalized()
			if n.y < 0.0:
				n = -n
			st.set_normal(n); st.set_color(c_base); st.add_vertex(v0)
			st.set_normal(n); st.set_color(c_base); st.add_vertex(v1)
			st.set_normal(n); st.set_color(c_peak); st.add_vertex(v2)

	var ring := MeshInstance3D.new()
	ring.name = "DistantMountainRing"
	ring.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = 0.0
	parent.add_child(ring)
	_set_editor_owner(ring)


func _place_prop(
	parent: Node3D, path: String, pos_2d: Vector2, rot_y: float,
	scale_val: float, add_collider: bool, y_offset: float = -0.04
) -> void:
	if not ResourceLoader.exists(path):
		return
	var res := load(path)
	if not (res is PackedScene):
		return
	var inst := (res as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return

	var prop := inst as Node3D
	var y := _math.get_height(pos_2d.x, pos_2d.y) + y_offset
	prop.position = Vector3(pos_2d.x, y, pos_2d.y)
	prop.rotation = Vector3(0.0, rot_y, 0.0)
	prop.scale = Vector3.ONE * scale_val

	if add_collider:
		_add_exact_mesh_collision(prop)

	parent.add_child(prop)
	_set_editor_owner(prop)


func _add_exact_mesh_collision(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).create_trimesh_collision()
	for child in node.get_children():
		_add_exact_mesh_collision(child)


func _build_connecting_paths(parent: Node3D) -> void:
	var stone_xforms: Array[Transform3D] = []
	var pebble_xforms: Array[Transform3D] = []

	for link in WorldBiomeMath.PATH_LINKS:
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		var ab := b - a
		var dist := ab.length()
		var perp := Vector2(-ab.y, ab.x).normalized()
		var steps := int(dist / 5.0)

		for s in range(3, steps - 2):
			var t := float(s) / float(steps)
			var sway := sin(t * PI * 3.0) * 26.0 * sin(t * PI)
			var center := a + ab * t + perp * sway

			var pt := center + perp * _rng.randf_range(-1.5, 1.5)
			var y := _math.get_height(pt.x, pt.y)
			if y < water_level + 0.05:
				continue

			var normal := _math.get_normal(pt.x, pt.y)
			var up := Vector3.UP.lerp(normal, 0.7).normalized()
			var sc := _rng.randf_range(0.85, 1.35)
			var xform := Transform3D(
				Basis(Quaternion(Vector3.UP, up) * Quaternion(Vector3.UP, _rng.randf_range(0.0, TAU))).scaled(Vector3.ONE * sc),
				Vector3(pt.x, y - 0.05, pt.y)
			)
			if s % 2 == 0:
				stone_xforms.append(xform)
			else:
				pebble_xforms.append(xform)

	var path_grp := Node3D.new()
	path_grp.name = "ConnectingPaths"
	parent.add_child(path_grp)
	_set_editor_owner(path_grp)

	_spawn_path_multimesh(path_grp, "PathStones", NATURE_DIR + "Rock Path Round Small.glb", stone_xforms, 75.0)
	_spawn_path_multimesh(path_grp, "PathPebbles", NATURE_DIR + "Pebble Round.glb", pebble_xforms, 55.0)


func _spawn_path_multimesh(parent: Node3D, label: String, glb_path: String, xforms: Array[Transform3D], vis_end: float) -> void:
	if xforms.is_empty():
		return
	var entries := WorldPropScatterer._get_mesh_entries(glb_path, false)
	for e_idx in range(entries.size()):
		var entry: Dictionary = entries[e_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = entry["mesh"]
		mm.instance_count = xforms.size()
		var local_xform: Transform3D = entry["transform"]
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] * local_xform)

		var mm_inst := MultiMeshInstance3D.new()
		mm_inst.name = "%s_%d" % [label, e_idx]
		mm_inst.multimesh = mm
		mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_inst.visibility_range_end = vis_end
		mm_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mm_inst)
		_set_editor_owner(mm_inst)

@tool
extends Node3D

@export_tool_button("Generate / Refresh Landmarks & Paths") var refresh_button = _generate_landmarks
@export var world_seed: int = 42
@export var world_size: float = 250.0
@export var water_level: float = -3.2

const VILLAGE_DIR := "res://assets/Medieval Village Pack-glb/"
const NATURE_DIR := "res://assets/Stylized Nature MegaKit.undefined-glb/"
const BLDG_SCALE := 2.25
const PROP_SCALE := 2.0

var _math: WorldBiomeMath
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_generate_landmarks()


func _generate_landmarks() -> void:
	var old := get_node_or_null("_GeneratedLandmarks")
	if old != null:
		remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "_GeneratedLandmarks"
	add_child(root)

	_math = WorldBiomeMath.new(world_seed, world_size, water_level)
	_rng.seed = world_seed + 9090

	_build_forest_landmark(root)
	_build_plains_hamlet(root)
	_build_desert_outpost(root)
	_build_snow_lookout(root)
	_build_connecting_paths(root)


func _build_forest_landmark(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_FOREST
	var grp := Node3D.new()
	grp.name = "ForestGazeboClearing"
	parent.add_child(grp)

	_place_prop(grp, VILLAGE_DIR + "Gazebo.glb", c, 0.4, BLDG_SCALE, true, Vector3(4.2, 4.0, 4.2))
	_place_prop(grp, VILLAGE_DIR + "Bonfire.glb", c + Vector2(8.0, 6.0), 0.0, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Bench.glb", c + Vector2(-7.0, 4.8), 0.8, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Bench.glb", c + Vector2(7.0, -5.0), -2.3, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Well.glb", c + Vector2(-8.5, -7.5), 0.3, PROP_SCALE, true, Vector3(1.8, 2.5, 1.8))


func _build_plains_hamlet(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_PLAINS
	var grp := Node3D.new()
	grp.name = "PlainsRiversideHamlet"
	parent.add_child(grp)

	# Minimal 3-building riverside hamlet (scaled to match ProtoController height)
	_place_prop(grp, VILLAGE_DIR + "Fantasy Inn.glb", c + Vector2(-14.0, -13.0), 0.4, BLDG_SCALE, true, Vector3(7.0, 6.0, 6.0))
	_place_prop(grp, VILLAGE_DIR + "Fantasy House.glb", c + Vector2(15.0, -10.5), -0.6, BLDG_SCALE, true, Vector3(5.5, 5.0, 5.5))
	_place_prop(grp, VILLAGE_DIR + "Blacksmith.glb", c + Vector2(13.0, 14.0), -2.3, BLDG_SCALE, true, Vector3(6.0, 5.0, 5.5))

	# Village square centerpiece & props
	_place_prop(grp, VILLAGE_DIR + "Well.glb", c, 0.2, PROP_SCALE, true, Vector3(1.8, 2.5, 1.8))
	_place_prop(grp, VILLAGE_DIR + "Market Stand.glb", c + Vector2(-11.5, 9.5), 1.1, PROP_SCALE, true, Vector3(3.0, 2.5, 2.0))
	_place_prop(grp, VILLAGE_DIR + "Cart.glb", c + Vector2(5.5, 5.5), -0.9, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Bench.glb", c + Vector2(-4.8, -3.8), 0.5, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Barrel.glb", c + Vector2(8.0, 10.5), 0.4, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Crate.glb", c + Vector2(9.2, 9.8), 0.9, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Hay.glb", c + Vector2(-16.5, 6.5), 0.2, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Fence.glb", c + Vector2(-19.0, -2.5), 1.5, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Fence.glb", c + Vector2(19.5, 2.5), 1.6, PROP_SCALE, false)


func _build_desert_outpost(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_DESERT
	var grp := Node3D.new()
	grp.name = "DesertMillOutpost"
	parent.add_child(grp)

	_place_prop(grp, VILLAGE_DIR + "Mill.glb", c + Vector2(0.0, -6.0), -0.5, BLDG_SCALE, true, Vector3(5.0, 8.0, 5.0))
	_place_prop(grp, VILLAGE_DIR + "Bonfire.glb", c + Vector2(-6.8, 6.8), 0.0, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Cart.glb", c + Vector2(8.0, 6.0), 1.2, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Rocks.glb", c + Vector2(-10.5, -5.0), 0.7, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Crate.glb", c + Vector2(5.2, 4.0), 0.3, PROP_SCALE, false)


func _build_snow_lookout(parent: Node3D) -> void:
	var c := WorldBiomeMath.LANDMARK_SNOW
	var grp := Node3D.new()
	grp.name = "SnowBellLookout"
	parent.add_child(grp)

	_place_prop(grp, VILLAGE_DIR + "Bell Tower.glb", c, 0.2, BLDG_SCALE, true, Vector3(4.0, 9.0, 4.0))
	_place_prop(grp, VILLAGE_DIR + "Bonfire.glb", c + Vector2(6.5, 5.8), 0.0, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Crate.glb", c + Vector2(-5.8, 4.5), 0.5, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Barrel.glb", c + Vector2(-6.8, 3.2), 0.1, PROP_SCALE, false)
	_place_prop(grp, VILLAGE_DIR + "Fence.glb", c + Vector2(8.2, -3.8), 0.8, PROP_SCALE, false)


func _place_prop(
	parent: Node3D, path: String, pos_2d: Vector2, rot_y: float,
	scale_val: float, add_collider: bool, box_size: Vector3 = Vector3(3.0, 3.0, 3.0)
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
	var y := _math.get_height(pos_2d.x, pos_2d.y) - 0.12
	prop.position = Vector3(pos_2d.x, y, pos_2d.y)
	prop.rotation = Vector3(0.0, rot_y, 0.0)
	prop.scale = Vector3.ONE * scale_val

	if add_collider:
		var body := StaticBody3D.new()
		var col_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = box_size
		col_shape.shape = box
		col_shape.position = Vector3(0.0, box_size.y * 0.5, 0.0)
		body.add_child(col_shape)
		prop.add_child(body)

	parent.add_child(prop)


func _build_connecting_paths(parent: Node3D) -> void:
	var stone_xforms: Array[Transform3D] = []
	var pebble_xforms: Array[Transform3D] = []
	var edge_bush_xforms: Array[Transform3D] = []

	for link in WorldBiomeMath.PATH_LINKS:
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		var ab := b - a
		var dist := ab.length()
		var perp := Vector2(-ab.y, ab.x).normalized()
		var steps := int(dist / 3.2)

		for s in range(3, steps - 2):
			var t := float(s) / float(steps)
			var sway := sin(t * PI * 3.0) * 14.0 * sin(t * PI)
			var center := a + ab * t + perp * sway

			# Stepping stone along the path
			var pt := center + perp * _rng.randf_range(-1.4, 1.4)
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

			# Occasional framing bush/flower just outside the path edge
			if s % 4 == 0:
				var side := 1.0 if _rng.randf() > 0.5 else -1.0
				var ep := center + perp * (side * _rng.randf_range(3.8, 5.2))
				var ey := _math.get_height(ep.x, ep.y)
				if ey >= water_level + 0.35:
					var esc := _rng.randf_range(0.8, 1.25)
					edge_bush_xforms.append(Transform3D(
						Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * esc),
						Vector3(ep.x, ey - 0.08, ep.y)
					))

	var path_grp := Node3D.new()
	path_grp.name = "ConnectingPaths"
	parent.add_child(path_grp)

	_spawn_path_multimesh(path_grp, "PathStones", NATURE_DIR + "Rock Path Round Small.glb", stone_xforms, 75.0)
	_spawn_path_multimesh(path_grp, "PathPebbles", NATURE_DIR + "Pebble Round.glb", pebble_xforms, 55.0)
	_spawn_path_multimesh(path_grp, "PathEdgeBushes", NATURE_DIR + "Bush with Flowers.glb", edge_bush_xforms, 85.0)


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

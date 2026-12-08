@tool
class_name PrefabWrapper
extends Node3D

@export var model_scale: float = 1.0:
	set(v):
		model_scale = maxf(0.05, v)
		if is_node_ready():
			_apply_standardization()

@export var ground_sink: float = 0.04:
	set(v):
		ground_sink = v
		if is_node_ready():
			_apply_standardization()

@export_enum("none", "trimesh", "box") var collision_mode: String = "none"


func _ready() -> void:
	_apply_standardization()


func _apply_standardization() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return

	model.scale = Vector3.ONE * model_scale
	model.position = Vector3.ZERO

	var aabb := _compute_local_aabb(model)
	if aabb.size != Vector3.ZERO:
		# Shift model so its lowest vertex rests at Y = -ground_sink
		model.position.y = -aabb.position.y - ground_sink

	if not Engine.is_editor_hint() and collision_mode != "none" and not _has_static_body(self):
		if collision_mode == "trimesh":
			_add_trimesh(model)
		elif collision_mode == "box" and aabb.size != Vector3.ZERO:
			_add_box(aabb)


func _compute_local_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Dictionary] = [{"node": root, "xform": root.transform}]
	while not stack.is_empty():
		var item: Dictionary = stack.pop_back()
		var n: Node = item["node"]
		var xf: Transform3D = item["xform"]
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var m_aabb := xf * mi.mesh.get_aabb()
				if first:
					result = m_aabb
					first = false
				else:
					result = result.merge(m_aabb)
		for c in n.get_children():
			var c_xf := xf
			if c is Node3D:
				c_xf = xf * (c as Node3D).transform
			stack.append({"node": c, "xform": c_xf})
	return result


func _has_static_body(node: Node) -> bool:
	if node is StaticBody3D:
		return true
	for c in node.get_children():
		if _has_static_body(c):
			return true
	return false


func _add_trimesh(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).create_trimesh_collision()
	for c in node.get_children():
		_add_trimesh(c)


func _add_box(aabb: AABB) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	col.shape = box
	col.position = Vector3(aabb.get_center().x, aabb.size.y * 0.5 - ground_sink, aabb.get_center().z)
	body.add_child(col)
	add_child(body)


# ProtoController v1.1 - Modified for Prospect
extends CharacterBody3D

@export var can_move: bool = true
@export var has_gravity: bool = true
@export var can_jump: bool = true
@export var can_sprint: bool = true
@export var can_crouch: bool = true

@export_group("Movement Speeds")
@export var base_speed: float = 7.0
@export var sprint_speed: float = 10.0
@export var crouch_speed: float = 3.5
@export var jump_velocity: float = 4.5
@export var acceleration: float = 20.0

@export_group("Mouse")
@export var look_speed: float = 0.002

@export_group("Crouching")
@export var standing_height: float = 1.8
@export var crouching_height: float = 1.1

@export_group("Input Actions")
@export var input_left: String = "move_left"
@export var input_right: String = "move_right"
@export var input_forward: String = "move_forward"
@export var input_back: String = "move_back"
@export var input_jump: String = "jump"
@export var input_sprint: String = "sprint"
@export var input_crouch: String = "crouch"

@onready var head: Node3D = $Head
@onready var collider: CollisionShape3D = $Collider

var mouse_captured := false
var look_rotation := Vector2.ZERO
var is_crouching := false

var standing_head_height: float
var standing_collider_height: float

func _ready() -> void:
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	standing_head_height = head.position.y
	standing_collider_height = (collider.shape as CapsuleShape3D).height
	check_input_mappings()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			capture_mouse()

	if event.is_action_pressed("ui_cancel"):
		release_mouse()

	if mouse_captured and event is InputEventMouseMotion:
		rotate_look(event.relative)

func _physics_process(delta: float) -> void:

	# Gravity
	if has_gravity and not is_on_floor():
		velocity += get_gravity() * delta

	# Crouching
	if can_crouch:
		set_crouch(Input.is_action_pressed(input_crouch))

	# Jumping
	if can_jump and not is_crouching:
		if Input.is_action_just_pressed(input_jump) and is_on_floor():
			velocity.y = jump_velocity

	# Movement speed
	var move_speed := base_speed

	if is_crouching:
		move_speed = crouch_speed
	elif can_sprint and Input.is_action_pressed(input_sprint):
		move_speed = sprint_speed

	# WASD movement relative to player direction
	if can_move:
		var input_dir := Input.get_vector(
			input_left,
			input_right,
			input_forward,
			input_back
		)

		var move_dir := (transform.basis * Vector3(
			input_dir.x, 0, input_dir.y
		)).normalized()

		velocity.x = move_dir.x * move_speed
		velocity.z = move_dir.z * move_speed
	else:
		velocity.x = 0
		velocity.z = 0

	move_and_slide()


func set_crouch(value: bool) -> void:
	if is_crouching == value:
		return

	# Only stand up if there is enough room overhead.
	if not value and is_crouching:
		var shape := collider.shape as CapsuleShape3D
		var height_difference := standing_collider_height - crouching_height
		var motion := Vector3.UP * height_difference

		if test_move(global_transform, motion):
			return

	is_crouching = value

	var shape := collider.shape as CapsuleShape3D

	if is_crouching:
		shape.height = crouching_height
		collider.position.y = crouching_height / 2.0
		head.position.y = crouching_height - 0.1
	else:
		shape.height = standing_collider_height
		collider.position.y = standing_collider_height / 2.0
		head.position.y = standing_head_height


func rotate_look(rot_input: Vector2) -> void:
	look_rotation.x -= rot_input.y * look_speed
	look_rotation.x = clampf(
		look_rotation.x,
		deg_to_rad(-85),
		deg_to_rad(85)
	)

	look_rotation.y -= rot_input.x * look_speed

	transform.basis = Basis()
	rotate_y(look_rotation.y)

	head.transform.basis = Basis()
	head.rotate_x(look_rotation.x)


func capture_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_captured = true


func release_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	mouse_captured = false


func check_input_mappings() -> void:
	var actions := [
		input_left,
		input_right,
		input_forward,
		input_back,
		input_jump,
		input_sprint,
		input_crouch
	]

	for action in actions:
		if not InputMap.has_action(action):
			push_error("Missing Input Action: " + action)

extends CharacterBody3D
class_name Player

signal initiated_dialogue(Area2D)

@onready var model: Node3D = %Model
@onready var animation_handler: Node3D = $"Animation Handler"
@onready var collider = $CollisionShape3D
@onready var dialogue_interactables_finder: Area3D = $Node3D/Dialogue_Interactables_Finder

const SPEED = 5.4
const ACCEL = 26.0
const JUMP_VELOCITY = 4.5

var direction: Vector3 = Vector3.ZERO
var is_sitting: bool = false
var _pre_sit_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	SceneInstances.player = self


func sit_on(seat_pos: Vector3, facing_dir: Vector3) -> void:
	if is_sitting:
		return
	_pre_sit_pos = global_position
	is_sitting = true
	velocity = Vector3.ZERO
	collider.disabled = true
	global_position = Vector3(seat_pos.x, global_position.y, seat_pos.z)
	if facing_dir.length_squared() > 0.001:
		direction = Vector3(facing_dir.x, 0.0, facing_dir.z).normalized()
	if animation_handler != null and animation_handler.has_method("set_sitting"):
		animation_handler.set_sitting(true)


func stand_up() -> void:
	if not is_sitting:
		return
	is_sitting = false
	global_position = _pre_sit_pos
	collider.disabled = false
	if animation_handler != null and animation_handler.has_method("set_sitting"):
		animation_handler.set_sitting(false)
	GameStates.nearby_interactables_changed.emit()


func get_move_rotation():
	return global_position + direction


func _input(event: InputEvent) -> void:
	if GameStates.scene_on_going:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			GameStates.cycle_interactable(-1)
		elif event.keycode == KEY_E:
			GameStates.cycle_interactable(1)
		elif GameStates.get_valid_interactables().size() > 1:
			# Arrow keys cycle nearby targets cleanly when multiple interactions are in reach
			if event.keycode == KEY_UP or event.keycode == KEY_LEFT:
				GameStates.cycle_interactable(-1)
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_DOWN or event.keycode == KEY_RIGHT:
				GameStates.cycle_interactable(1)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			GameStates.cycle_interactable(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			GameStates.cycle_interactable(1)


func handle_dialogue_interactions():
	if GameStates.scene_on_going:
		return
	if Input.is_action_just_pressed("interact"):
		if is_sitting:
			stand_up()
			return
		var target := GameStates.get_selected_interactable()
		if target != null:
			if target is Dialogue_Actionable:
				initiated_dialogue.emit(target)
			GameStates.trigger_interactable(target)


func handle_movement_controls(delta: float):
	var input_dir := Vector2.ZERO
	if GameStates.get_valid_interactables().size() > 1:
		input_dir = Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
		)
	else:
		input_dir = Input.get_vector("left", "right", "forward", "backward")

	if is_sitting:
		if input_dir.length_squared() > 0.05:
			stand_up()
		velocity = Vector3.ZERO
		return

	var move_direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	Global.player_movement_direction = input_dir

	if move_direction != Vector3.ZERO:
		direction = move_direction
		velocity.x = move_toward(velocity.x, move_direction.x * SPEED, ACCEL * delta)
		velocity.z = move_toward(velocity.z, move_direction.z * SPEED, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * 1.3 * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * 1.3 * delta)


func _physics_process(delta: float) -> void:
	if not GameStates.scene_on_going:
		handle_movement_controls(delta)
	else:
		velocity = Vector3.ZERO

	animation_handler.move_velocity = velocity
	Misc.tween_look_at_target(model, get_move_rotation(), delta)

	handle_dialogue_interactions()
	move_and_slide()

extends Node3D

@export var model: Node3D

var anim_player: AnimationPlayer
var move_velocity = Vector3.ZERO
var is_sitting: bool = false

var state: Enums.STATES = Enums.STATES.IDLE


func _ready() -> void:
	anim_player = model.get_node("AnimationPlayer") as AnimationPlayer
	anim_player.connect("animation_finished", _on_animation_finished)
	anim_player.play("Idle")


func _process(_delta: float) -> void:
	if is_sitting:
		return
	state_handler()


func set_sitting(sitting: bool) -> void:
	if is_sitting == sitting:
		return
	is_sitting = sitting
	if anim_player == null:
		return
	if is_sitting:
		if anim_player.has_animation("7SIT DOWN"):
			anim_player.play("7SIT DOWN")
		elif anim_player.has_animation("6SITTING IDLE"):
			anim_player.play("6SITTING IDLE")
	else:
		if anim_player.has_animation("8STAND UP"):
			anim_player.play("8STAND UP")
		else:
			anim_player.play("Idle")


func state_handler():
	if move_velocity.length_squared() > 0.04:
		change_state_to(Enums.STATES.WALK)
	else:
		change_state_to(Enums.STATES.IDLE)


func change_state_to(new_state: Enums.STATES):
	if state == new_state:
		if not anim_player.is_playing():
			_play_state_anim()
		return
	state = new_state
	_play_state_anim()


func _play_state_anim() -> void:
	if anim_player == null:
		return
	match state:
		Enums.STATES.IDLE:
			if anim_player.has_animation("Idle"):
				anim_player.play("Idle")
		Enums.STATES.WALK:
			if anim_player.has_animation("Walk"):
				anim_player.play("Walk")


func _on_animation_finished(anim_name: String):
	if is_sitting:
		if anim_name == "7SIT DOWN" and anim_player.has_animation("6SITTING IDLE"):
			anim_player.play("6SITTING IDLE")
		elif anim_name == "6SITTING IDLE":
			anim_player.play("6SITTING IDLE")
		return
	_play_state_anim()

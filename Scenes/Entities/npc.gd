extends Node3D
class_name NPC

@export var npc_id: Enums.NPCS
@export var hint_label_text: String = "Talk (X)"
@export var label_distance_from_models_head: float = 0.2

@onready var npc_name_label: Label3D = %tag
@onready var navAgent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D
@onready var dialogue_actionable: Dialogue_Actionable = $Dialogue_Actionable

const MAX_MOVE_SPEED: float = 6.2
const ACCEL: float = 18.0
const ARRIVE_RADIUS: float = 0.45

var target_to_focus_on: Vector3 = Vector3.ZERO
var has_focus_target: bool = false
var default_position: Vector3
var top_of_npc_head_position: Vector3

var _current_speed: float = 0.0
var _walk_clock: float = 0.0
var _model_base_y: float = 0.0
var _anim_player: AnimationPlayer = null
var _is_walking: bool = false


func _ready() -> void:
	default_position = global_position
	if npc_id in Cache.npc_models:
		model = Cache.npc_models[npc_id].instantiate()
		add_child(model)
		_model_base_y = model.position.y
		_anim_player = _find_anim_player(model)
		if _anim_player != null and _anim_player.has_animation("Idle"):
			_anim_player.play("Idle")

	if npc_id in Cache.npc_dialogues:
		dialogue_actionable.dialogue_resource = Cache.npc_dialogues[npc_id]

	# Friendly capitalized display name instead of ALL_CAPS_ENUM
	var raw_key: String = str(Enums.NPCS.keys()[npc_id])
	npc_name_label.text = "Godswill's Body" if raw_key == "DEAD_NPC" else raw_key.replace("_", " ").capitalize()
	dialogue_actionable.update_hint_label_to(hint_label_text)

	put_hint_and_npc_name_label_labels_above_models_head()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


func _process(delta: float) -> void:
	var moving := not navAgent.is_navigation_finished()
	if moving:
		var dist_to_final := Vector2(global_position.x, global_position.z).distance_to(
			Vector2(navAgent.target_position.x, navAgent.target_position.z)
		)
		if dist_to_final <= ARRIVE_RADIUS:
			moving = false
		else:
			pathfind(delta, dist_to_final)

	if not moving:
		_current_speed = move_toward(_current_speed, 0.0, ACCEL * 1.4 * delta)
		if has_focus_target:
			focus_on_target(delta)

	_update_walk_visuals(moving, delta)


func move_to(target_position: Vector3):
	has_focus_target = true
	navAgent.target_position = target_position
	await navAgent.navigation_finished


func snap_to(target_position: Vector3, look_at_pos: Vector3 = Vector3.INF) -> void:
	# Instant cinematic staging behind a noir cut (zero awkward gliding!)
	global_position = Vector3(target_position.x, global_position.y, target_position.z)
	navAgent.target_position = global_position
	_current_speed = 0.0
	_is_walking = false
	if model != null:
		model.position.y = _model_base_y
		model.rotation.z = 0.0
		if _anim_player != null and _anim_player.has_animation("Idle"):
			_anim_player.play("Idle")
	if look_at_pos != Vector3.INF:
		target_to_focus_on = look_at_pos
		has_focus_target = true
		var dir := Vector3(look_at_pos.x - global_position.x, 0.0, look_at_pos.z - global_position.z)
		if dir.length_squared() > 0.0001:
			var angle := atan2(dir.x, dir.z)
			rotation.y = angle


func pathfind(delta: float, dist_to_final: float) -> void:
	var next_path_pos := navAgent.get_next_path_position()
	var dir := Vector3(next_path_pos.x - global_position.x, 0.0, next_path_pos.z - global_position.z)
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()

	# Smooth ease-in/ease-out deceleration near arrival so NPCs don't snap or slide
	var desired_speed := MAX_MOVE_SPEED * clampf(dist_to_final / 2.2, 0.25, 1.0)
	_current_speed = move_toward(_current_speed, desired_speed, ACCEL * delta)
	global_position += dir * _current_speed * delta

	# Face walking direction smoothly while moving
	Misc.tween_look_at(self, dir, delta, Vector3.UP, 10.0)


func focus_on_target(delta: float) -> void:
	Misc.tween_look_at_target(self, target_to_focus_on, delta, Vector3.UP, 8.0)


func _update_walk_visuals(moving: bool, delta: float) -> void:
	if model == null:
		return
	if moving != _is_walking:
		_is_walking = moving
		if _anim_player != null:
			if moving and _anim_player.has_animation("Walk"):
				_anim_player.play("Walk")
			elif not moving and _anim_player.has_animation("Idle"):
				_anim_player.play("Idle")

	if moving:
		_walk_clock += delta * 11.5
		model.position.y = _model_base_y + absf(sin(_walk_clock)) * 0.11
		model.rotation.z = sin(_walk_clock) * 0.045
	else:
		model.position.y = lerpf(model.position.y, _model_base_y, minf(1.0, delta * 12.0))
		model.rotation.z = lerpf(model.rotation.z, 0.0, minf(1.0, delta * 12.0))


func put_hint_and_npc_name_label_labels_above_models_head() -> void:
	var perfect_height = Misc.get_top_of_models_head(model, global_position).y

	var dialgue_hint_label = dialogue_actionable.hint_label
	npc_name_label.global_position.y = perfect_height + label_distance_from_models_head
	dialgue_hint_label.global_position.y = perfect_height + label_distance_from_models_head * 2.2

	top_of_npc_head_position = global_position
	top_of_npc_head_position.y = npc_name_label.global_position.y

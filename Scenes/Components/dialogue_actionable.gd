extends Area3D
class_name Dialogue_Actionable

signal dialogue_finished
signal dialogue_started

@onready var active_region_marker: MeshInstance3D = $ActiveRegionMarker
@onready var hint_label: Label3D = $Label3D

@export var active = true ## Defines whether the dialogue will be interactable
@export var start_on_player_detected = true ## If false.. just means an external script will activate the dialogue
@export var is_designed_to_start_with_a_timer = false ## Just Extra Information for more streamlined Filtering Checks
@export var delete_on_dialogue_finished = false ## If its a scene, that occurs once
@export_group("Dialogue Depencies")
@export var dialogue_start: String = "start"
@export var hint_label_text: String = "Talk (X)"
@export var dialogue_resource: DialogueResource
@export_group("State Dependencies")
@export var global_state_condition_to_check_to_become_active = "" ## The GameState Variable the dialogue requires to appear or diappear. Note that "state_is_expected_to_be_true" and this variable need to true for the dialogue to be "active"
@export var state_is_expected_to_be_true = true

func _ready() -> void:
	hint_label.hide()
	DialogueManager.connect("dialogue_ended", _on_dialogue_finished)
	DialogueManager.connect("dialogue_started", _on_dialogue_started)
	
	active = global_state_condition_to_check_to_become_active == ""
	if not start_on_player_detected:
		active_region_marker.hide()
	
	update_hint_label_to(hint_label_text)
	
func update_hint_label_to(text: String):
	hint_label.text = text
	
func get_display_label() -> String:
	var p := get_parent()
	if p != null and "npc_id" in p:
		var raw_key: String = str(Enums.NPCS.keys()[p.npc_id])
		if raw_key == "DEAD_NPC":
			return "Inspect Godswill's Body"
		return "Talk to " + raw_key.replace("_", " ").capitalize()
	return hint_label_text if hint_label_text != "" else name


func _process(_delta: float) -> void:
	if global_state_condition_to_check_to_become_active != "":
		var cond: bool = bool(GameStates.get(global_state_condition_to_check_to_become_active)) == bool(state_is_expected_to_be_true)
		active = cond
		visible = cond
	if GameStates.scene_on_going:
		hint_label.hide()
	elif not start_on_player_detected and GameStates.nearby_interactables.has(self):
		# Highlight ONLY the currently selected target's 3D prompt so multiple NPCs never clash
		var selected := GameStates.get_selected_interactable()
		hint_label.visible = (selected == self)


func start_dialogue():
	if GameStates.scene_on_going or dialogue_resource == null:
		return
	GameStates.scene_on_going = true
	DialogueManager.show_dialogue_balloon_scene(Cache.custom_dialogue_balloon_scene, dialogue_resource, dialogue_start)


func _on_body_entered(_body: Node3D) -> void:
	if not active:
		return
	if start_on_player_detected:
		active_region_marker.hide()
		start_dialogue()
	else:
		GameStates.register_nearby_interactable(self)


func _on_body_exited(_body: Node3D) -> void:
	hint_label.hide()
	GameStates.unregister_nearby_interactable(self)


func _exit_tree() -> void:
	GameStates.unregister_nearby_interactable(self)
	
func _on_dialogue_finished(ended_dialogue_resource: DialogueResource):
	if dialogue_resource == ended_dialogue_resource:
		dialogue_finished.emit()
		GameStates.unlock_scene_soon()
		if delete_on_dialogue_finished:
			queue_free()
		SceneInstances.current_dialogue_actionable = null
		
func _on_dialogue_started(started_dialogue_resource: DialogueResource):
	if dialogue_resource == started_dialogue_resource:
		dialogue_started.emit()
		GameStates.scene_on_going = true
		SceneInstances.current_dialogue_actionable = self

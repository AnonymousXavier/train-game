extends MeshInstance3D

@onready var actionable: Area3D = $Actionable


func _ready() -> void:
	if actionable != null:
		if actionable.has_node("Label3D"):
			actionable.get_node("Label3D").visible = false
		if actionable.has_signal("in_range") and not actionable.in_range.is_connected(_on_in_range):
			actionable.in_range.connect(_on_in_range)
		if actionable.has_signal("out_of_range") and not actionable.out_of_range.is_connected(_on_out_of_range):
			actionable.out_of_range.connect(_on_out_of_range)


func get_display_label() -> String:
	if SceneInstances.player != null and SceneInstances.player.get("is_sitting"):
		return "Stand Up"
	return "Sit Down"


func start_interaction() -> void:
	var p := SceneInstances.player
	if p == null:
		return
	if p.get("is_sitting"):
		p.stand_up()
	else:
		# Place David cleanly on the seat cushion facing outward along the carriage
		var seat_pos := global_position + Vector3(0.0, 0.25, 0.0)
		var facing := global_transform.basis.x.normalized()
		p.sit_on(seat_pos, facing)
	GameStates.nearby_interactables_changed.emit()


func _on_in_range(_body) -> void:
	GameStates.register_nearby_interactable(self)


func _on_out_of_range(_body) -> void:
	GameStates.unregister_nearby_interactable(self)


func _exit_tree() -> void:
	GameStates.unregister_nearby_interactable(self)

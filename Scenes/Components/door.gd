extends Node3D

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var actionable: Area3D = $Actionable
enum STATE {OPEN, CLOSED}

var state: STATE = STATE.CLOSED
var _occupants: int = 0


func _ready() -> void:
	# Automatic sliding train doors: hide manual "Open (X)" prompt & trigger on proximity
	if actionable != null:
		if actionable.has_node("Label3D"):
			actionable.get_node("Label3D").visible = false
		if actionable.has_signal("in_range") and not actionable.in_range.is_connected(_on_actionable_in_range):
			actionable.in_range.connect(_on_actionable_in_range)


func _on_actionable_in_range(_body) -> void:
	_occupants += 1
	if state == STATE.CLOSED:
		anim_player.play("open")
		state = STATE.OPEN


func _on_actionable_activated() -> void:
	# Handled automatically on proximity now
	pass


func _on_actionable_out_of_range(_body) -> void:
	_occupants = maxi(0, _occupants - 1)
	if _occupants == 0 and state == STATE.OPEN:
		anim_player.play_backwards("open")
		state = STATE.CLOSED

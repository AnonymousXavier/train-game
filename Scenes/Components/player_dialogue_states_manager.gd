extends Node3D

@onready var just_heard_scream_dialogue: Dialogue_Actionable = $"Just Heard Scream Dialogue"
@onready var delay_timer: Timer = $DelayTimer

func _ready() -> void:
	# Permanently disable the old intrusive modal Area3D so it never auto-triggers on spawn
	if just_heard_scream_dialogue != null:
		just_heard_scream_dialogue.active = false
		just_heard_scream_dialogue.monitoring = false
		just_heard_scream_dialogue.monitorable = false
		just_heard_scream_dialogue.visible = false

func _on_game_start_delay_timer_timeout() -> void: ## Diegetic opening scream (no intrusive modal freeze)
	GameStates.Checkpoint_One[Enums.CHECKPOINT_ONE.JUST_HEARD_SCREAM] = true
	GameStates.chose_to_investigate_scream = true
	GameStates.set_objective("Follow the scream to the Dining Car →")
	GameStates.scream_triggered.emit()

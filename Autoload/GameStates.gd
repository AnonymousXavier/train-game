extends Node

signal state_changed
signal clue_added(title: String)
signal scream_triggered
signal time_changed(day: int, period: String, caption: String)
signal deadline_reached
signal case_solved(ending_title: String, ending_body: String, ending_tag: String)
signal nearby_interactables_changed

# Active manual Dialogue_Actionable targets currently within player's 360° reach
var nearby_interactables: Array = []
var selected_interactable_idx: int = 0

var actions_done: int = 0  ## Sum of all Actions
var scene_on_going: bool = false
var current_objective: String = "Settle into the Middle Class Car"

var chose_to_investigate_scream: bool = false
var has_questioned_festus_before: bool = false

# Day & Time-of-Day tracking (3 Days to Eadricsburh)
var current_day: int = 1
var time_of_day: String = "Morning"  # "Morning", "Afternoon", "Evening"
var action_slots_used: int = 0
var action_slots_max: int = 2
var pending_time_advance: bool = false
var pending_day_jump: int = 0
var deadline_triggered: bool = false
var endings_unlocked: Array[String] = []

# Story flags
var heard_midnight_conversation: bool = false
var heard_conversation_from: Array[String] = []
var found_missing_cups: bool = false
var has_diana_search_permission: bool = false
var diary_unlocked: bool = false
var searched_gideon_luggage: bool = false
var inspected_corpse: bool = false

# Completed investigation beats (prevents double-charging Actions & unlocks crisp recaps!)
var completed_actions: Dictionary = {}

# Evidence inventory: id -> {title, summary, details}
var inventory: Dictionary = {}

# Chronological Case Timeline Log
var case_log: Array[String] = [
	"Day 1 · Morning: Boarded the Songhai Southern Railway bound for Eadricsburh (3-day journey)."
]

# Suspect dossier notes: suspect_name -> Array[String]
var suspect_notes: Dictionary = {
	"Diana Robinson": ["Wolf Corps Enforcer & Godswill's partner. Armed, ruthless, and deeply suspicious of David."],
	"Maidbot 723": ["Songhai Southern Railway automaton. Serves as maid and train pilot."],
	"Lord Henry": ["Colonial noble occupying First Class. Despises the Wolf Corps and commoners alike."],
	"Gideon": ["Lord Henry's stoic, towering bodyguard."],
	"Racheal Solomon": ["Woman in mourning clothes who discovered Godswill's body in the dining car."],
	"Festus": ["Shifty passenger David recognizes from his old detective days."],
	"Godswill Samson": ["The Victim. Native Songhai Wolf Corps Enforcer found dead with blood from mouth, nose, and eyes — no stab or blunt wounds."],
}

var Checkpoint_One = {
	Enums.CHECKPOINT_ONE.JUST_HEARD_SCREAM: false,
	Enums.CHECKPOINT_ONE.SCREAM_INVESTIGATION_SCENE: false,
	Enums.CHECKPOINT_ONE.INVESTIGATE_DEAD_BODY: false,
	Enums.CHECKPOINT_ONE.MAIDBOT_FINDS_YOU_IN_STORAGE: false
}

var CheckPoints = {
	Enums.CHECKPOINTS.ONE: Checkpoint_One
}


func _ready() -> void:
	call_deferred("_connect_dialogue_manager")


func _connect_dialogue_manager() -> void:
	if DialogueManager != null and not DialogueManager.dialogue_ended.is_connected(_on_any_dialogue_ended):
		DialogueManager.dialogue_ended.connect(_on_any_dialogue_ended)


func _on_any_dialogue_ended(_resource: Resource) -> void:
	unlock_scene_soon()


func unlock_scene_soon() -> void:
	await get_tree().process_frame
	scene_on_going = false
	nearby_interactables_changed.emit()
	# Run queued time-of-day transition smoothly AFTER the dialogue balloon closes!
	if pending_day_jump > 0:
		var target_day := pending_day_jump
		pending_day_jump = 0
		pending_time_advance = false
		_apply_day_jump(target_day)
	elif pending_time_advance:
		pending_time_advance = false
		advance_time_of_day()


func register_nearby_interactable(node: Node) -> void:
	if node == null or nearby_interactables.has(node):
		return
	nearby_interactables.append(node)
	_sort_nearby_interactables()
	selected_interactable_idx = clampi(selected_interactable_idx, 0, maxi(0, nearby_interactables.size() - 1))
	nearby_interactables_changed.emit()


func unregister_nearby_interactable(node: Node) -> void:
	if nearby_interactables.has(node):
		nearby_interactables.erase(node)
		selected_interactable_idx = clampi(selected_interactable_idx, 0, maxi(0, nearby_interactables.size() - 1))
		nearby_interactables_changed.emit()


func get_valid_interactables() -> Array:
	var valid: Array = []
	for item in nearby_interactables:
		if not is_instance_valid(item):
			continue
		if item.has_method("start_interaction"):
			valid.append(item)
		elif item.get("active") and item.get("dialogue_resource") != null and not item.get("start_on_player_detected"):
			valid.append(item)
	nearby_interactables = valid
	if valid.size() > 1:
		_sort_nearby_interactables()
	if valid.is_empty():
		selected_interactable_idx = 0
	else:
		selected_interactable_idx = posmod(selected_interactable_idx, valid.size())
	return valid


func _sort_nearby_interactables() -> void:
	if SceneInstances.player == null:
		return
	var ppos: Vector3 = SceneInstances.player.global_position
	nearby_interactables.sort_custom(func(a, b) -> bool:
		if not is_instance_valid(a) or not is_instance_valid(b):
			return false
		return (a as Node3D).global_position.distance_squared_to(ppos) < (b as Node3D).global_position.distance_squared_to(ppos)
	)


func cycle_interactable(step: int) -> void:
	var valid := get_valid_interactables()
	if valid.size() <= 1:
		return
	selected_interactable_idx = posmod(selected_interactable_idx + step, valid.size())
	nearby_interactables_changed.emit()


func get_selected_interactable() -> Node:
	var valid := get_valid_interactables()
	if valid.is_empty():
		return null
	return valid[selected_interactable_idx]


func trigger_interactable(target: Node = null) -> void:
	if scene_on_going:
		return
	var chosen := target if target != null else get_selected_interactable()
	if chosen == null or not is_instance_valid(chosen):
		return
	if chosen.has_method("start_interaction"):
		chosen.start_interaction()
	elif chosen.has_method("start_dialogue"):
		chosen.start_dialogue()


func set_objective(text: String) -> void:
	current_objective = text
	state_changed.emit()


func log_event(text: String) -> void:
	var entry := "Day %d · %s: %s" % [current_day, time_of_day, text]
	if not case_log.has(entry):
		case_log.append(entry)
		state_changed.emit()


func add_clue(id: String, title: String, summary: String, details: String = "") -> void:
	if inventory.has(id):
		return
	inventory[id] = {
		"title": title,
		"summary": summary,
		"details": details if details != "" else summary,
	}
	log_event("Found evidence — %s (%s)" % [title, summary])
	clue_added.emit(title)
	# Auto-unlock Godswill's Diary the instant you hold both the Brass Key & Diary (zero fiddly UI!)
	if can_unlock_diary():
		unlock_diary()
	else:
		state_changed.emit()


func has_clue(id: String) -> bool:
	return inventory.has(id)


func add_suspect_note(suspect: String, note: String) -> void:
	if not suspect_notes.has(suspect):
		suspect_notes[suspect] = []
	var notes: Array = suspect_notes[suspect]
	if not notes.has(note):
		notes.append(note)
		state_changed.emit()


func record_midnight_conversation(source_name: String) -> void:
	heard_midnight_conversation = true
	if not heard_conversation_from.has(source_name):
		heard_conversation_from.append(source_name)
		log_event("%s heard a hushed midnight conversation last night." % source_name)
	state_changed.emit()


func has_done(action_id: String) -> bool:
	return completed_actions.get(action_id, false)


func mark_done(action_id: String, action_cost: int = 1) -> void:
	var already := has_done(action_id)
	completed_actions[action_id] = true
	if not already and action_cost > 0:
		use_action(action_cost)
	else:
		state_changed.emit()


func use_action(count: int = 1) -> void:
	actions_done += count
	action_slots_used = mini(action_slots_used + count, action_slots_max)
	if action_slots_used >= action_slots_max:
		if scene_on_going:
			pending_time_advance = true
			state_changed.emit()
		else:
			advance_time_of_day()
	else:
		state_changed.emit()


func set_day_at_least(day: int) -> void:
	if scene_on_going:
		pending_day_jump = maxi(pending_day_jump, day)
		return
	_apply_day_jump(day)


func _apply_day_jump(day: int) -> void:
	var prev_day := current_day
	current_day = maxi(current_day, day)
	time_of_day = "Morning"
	action_slots_used = 0
	action_slots_max = 2
	var cap := "Day %d — Morning. The train rolls closer to Eadricsburh..." % current_day
	if current_day != prev_day:
		log_event("A new day dawns aboard the Eadricsburh Express.")
		time_changed.emit(current_day, time_of_day, cap)
	state_changed.emit()


func advance_time_of_day() -> void:
	action_slots_used = 0
	var caption := ""
	match time_of_day:
		"Morning":
			time_of_day = "Afternoon"
			action_slots_max = 2
			caption = "Day %d — Afternoon. Warm sunset light slants through the carriages..." % current_day
			if current_day == 1:
				current_objective = "Inspect the corpse & question passengers (2 Actions)"
			elif current_day == 2:
				current_objective = "Use Diana's authority to search luggage & read the Diary"
		"Afternoon":
			time_of_day = "Evening"
			action_slots_max = 1
			caption = "Day %d — Evening. Night falls over the Songhai plains..." % current_day
			if current_day == 1:
				current_objective = "Evening (1 Action): Investigate Kitchen/Storage or question a suspect"
			elif current_day == 2:
				current_objective = "Evening (1 Action): Wrap up final searches before Day 3"
		"Evening":
			if current_day >= 3:
				# Hard 3-Day Deadline! The train pulls into Eadricsburh Station!
				action_slots_used = action_slots_max
				deadline_triggered = true
				current_objective = "Eadricsburh Station — Time is up! Face Diana's ultimatum."
				log_event("Day 3 Evening ended. The train pulls into Eadricsburh Station — time is up!")
				deadline_reached.emit()
				state_changed.emit()
				return
			time_of_day = "Morning"
			current_day = mini(current_day + 1, 3)
			action_slots_max = 2
			if current_day == 2:
				caption = "Day 2 — Morning. Two days left until Eadricsburh..."
				current_objective = "Report your findings to Diana Robinson"
			else:
				caption = "Day 3 — Final Morning. Eadricsburh lies on the horizon..."
				current_objective = "Final Day! Finish leads & confront Diana before night ends."
			log_event("Day %d begins." % current_day)

	time_changed.emit(current_day, time_of_day, caption)
	state_changed.emit()


func can_unlock_diary() -> bool:
	return has_clue("sock_key") and has_clue("locked_diary") and not diary_unlocked


func has_decisive_proof_against_gideon() -> bool:
	# Requires physical evidence from Gideon's luggage AND context from Lord Henry about Gideon's past!
	return has_clue("poison_bottle") and has_clue("gideon_photo") and has_done("henry_inquire_gideon")


func can_join_rebellion() -> bool:
	return has_clue("srn_envelope") and has_clue("empty_pistol")


func can_frame_lord_henry() -> bool:
	return has_clue("poison_bottle")


func can_escape_with_festus() -> bool:
	return has_done("festus_pressure")


func trigger_case_solved(title: String, body: String, tag: String = "ENDING") -> void:
	if not endings_unlocked.has(tag):
		endings_unlocked.append(tag)
	log_event("%s: %s" % [tag, title])
	case_solved.emit(title, body, tag)


func reset_full_run() -> void:
	actions_done = 0
	scene_on_going = false
	current_objective = "Settle into the Middle Class Car"
	chose_to_investigate_scream = false
	has_questioned_festus_before = false
	current_day = 1
	time_of_day = "Morning"
	action_slots_used = 0
	action_slots_max = 2
	pending_time_advance = false
	pending_day_jump = 0
	deadline_triggered = false
	heard_midnight_conversation = false
	heard_conversation_from.clear()
	found_missing_cups = false
	has_diana_search_permission = false
	diary_unlocked = false
	searched_gideon_luggage = false
	inspected_corpse = false
	completed_actions.clear()
	inventory.clear()
	nearby_interactables.clear()
	selected_interactable_idx = 0
	case_log = ["Day 1 · Morning: Boarded the Songhai Southern Railway bound for Eadricsburh (3-day journey)."]
	Checkpoint_One[Enums.CHECKPOINT_ONE.JUST_HEARD_SCREAM] = false
	Checkpoint_One[Enums.CHECKPOINT_ONE.SCREAM_INVESTIGATION_SCENE] = false
	Checkpoint_One[Enums.CHECKPOINT_ONE.INVESTIGATE_DEAD_BODY] = false
	Checkpoint_One[Enums.CHECKPOINT_ONE.MAIDBOT_FINDS_YOU_IN_STORAGE] = false
	state_changed.emit()


func unlock_diary() -> bool:
	if not can_unlock_diary():
		return false
	diary_unlocked = true
	inventory["locked_diary"]["title"] = "Godswill's Diary (Unlocked)"
	inventory["locked_diary"]["summary"] = "Secret journal revealing Godswill's peace mission to Eadricsburh."
	inventory["locked_diary"]["details"] = (
		"ENTRY #1: The Wolves Corp is violent, vicious, and cruel. The commander forgets I am a native as well.\n\n"
		+ "ENTRY #4: My countrymen whisper 'traitor'; the Mercians see 'a sheep in a den of wolves.' Is change really possible like this?\n\n"
		+ "ENTRY #10: Promoted after a grueling year. I am to be assigned a partner tomorrow and given independence to execute my plans.\n\n"
		+ "ENTRY #12: My partner is Diana — a Mercian. Surprisingly, I see no disgust in her eyes.\n\n"
		+ "ENTRY #17: An informant connected me to a Songhai Resistance Network (SRN) representative. He wants to negotiate peaceful disarmament in Eadricsburh.\n\n"
		+ "ENTRY #18: Caught the last train to Eadricsburh. A detective we purged is aboard — and someone affiliated with the SRN is lurking here too."
	)
	add_suspect_note("Godswill Samson", "Diary reveals he was secretly traveling to Eadricsburh to negotiate peace with the SRN.")
	log_event("Unlocked Godswill's Diary using the brass key from his sock.")
	clue_added.emit("Godswill's Diary Unlocked!")
	state_changed.emit()
	return true

extends CanvasLayer
## Visual-Novel Dual-Portrait Dialogue Balloon for 3 Days to Die
## Features expressive left/right character busts (David on left, NPC on right),
## automatic emotion sprite selection, speaker highlight bounce, and instant
## Space / Enter / Click / 1-9 hotkey controls.

const PORTRAIT_DIR := "res://Assets/Profile Sprites/Processed/"

@export var dialogue_resource: DialogueResource
@export var start_from_title: String = ""
@export var auto_start: bool = false
@export var next_action: StringName = &"ui_accept"
@export var skip_action: StringName = &"ui_cancel"

@onready var audio_stream_player: AudioStreamPlayer = %AudioStreamPlayer
@onready var balloon: Control = %Balloon
@onready var character_label: RichTextLabel = %CharacterLabel
@onready var dialogue_label: DialogueLabel = %DialogueLabel
@onready var responses_menu: DialogueResponsesMenu = %ResponsesMenu
@onready var progress: Polygon2D = %Progress
@onready var left_portrait: TextureRect = %LeftPortrait
@onready var right_portrait: TextureRect = %RightPortrait
@onready var divider: ColorRect = %Divider

var temporary_game_states: Array = []
var is_waiting_for_input: bool = false
var will_hide_balloon: bool = false
var locals: Dictionary = {}
var _locale: String = TranslationServer.get_locale()

var _tex_cache: Dictionary = {}
var _current_right_char: String = ""
var _left_base_top: float = -410.0
var _right_base_top: float = -410.0

var dialogue_line: DialogueLine:
	set(value):
		if value:
			dialogue_line = value
			apply_dialogue_line()
		else:
			balloon.hide()
			GameStates.unlock_scene_soon()
			if owner == null:
				queue_free()
			else:
				hide()
	get:
		return dialogue_line

var mutation_cooldown: Timer = Timer.new()


func _ready() -> void:
	add_to_group("active_dialogue_balloons")
	balloon.hide()
	left_portrait.hide()
	right_portrait.hide()
	_left_base_top = left_portrait.offset_top
	_right_base_top = right_portrait.offset_top

	Engine.get_singleton("DialogueManager").mutated.connect(_on_mutated)

	if responses_menu.next_action.is_empty():
		responses_menu.next_action = next_action
	# Prevent Space-spamming from accidentally picking Option 1 when choices appear
	responses_menu.auto_focus_first_item = false
	# Hide unmet [if ...] choices instead of showing them greyed out!
	responses_menu.hide_failed_responses = true

	mutation_cooldown.timeout.connect(_on_mutation_cooldown_timeout)
	add_child(mutation_cooldown)

	if auto_start:
		if not is_instance_valid(dialogue_resource):
			assert(false, DMConstants.get_error_message(DMConstants.ERR_MISSING_RESOURCE_FOR_AUTOSTART))
		start()


func _load_portrait(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename]
	var abs_path := ProjectSettings.globalize_path(PORTRAIT_DIR + filename)
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[filename] = tex
	return tex


func _resolve_speaker(raw_char: String, line_text: String) -> Dictionary:
	var low := raw_char.to_lower().strip_edges()
	var tlow := (raw_char + " " + line_text).to_lower()
	var result := {
		"id": "narrator",
		"display": raw_char,
		"side": "none",
		"file": "",
		"flip_h": false,
		"color": Color(0.84, 0.78, 0.68),
	}

	if low == "" or low == "???":
		result["display"] = raw_char
		return result

	if low.begins_with("you") or "david" in low:
		result["id"] = "david"
		result["display"] = "David Amos" if low == "you" else raw_char.replace("You", "David")
		result["side"] = "left"
		result["file"] = "DavidNeutral.png"
		result["color"] = Color(0.98, 0.82, 0.46)
		return result

	if "diana" in low or "partner" in low:
		result["id"] = "diana"
		result["display"] = "Diana Robinson"
		result["side"] = "right"
		result["flip_h"] = true
		result["color"] = Color(0.96, 0.64, 0.34)
		var f := "DanDeputySuspicious.png"
		if "shout" in tlow or "now!" in tlow or "dammit" in tlow:
			f = "DanDeputyShouting.png"
		elif "shock" in tlow or "shaken" in tlow or "wh-what" in tlow:
			f = "DanDeputyShock.png"
		elif "fuck" in tlow or "bastard" in tlow or "piss" in tlow:
			f = "DanDeputyPissed.png"
		elif "anger" in tlow or "glare" in tlow or "joke" in tlow or "mutt" in tlow:
			f = "DanDeputyAnger.png"
		elif "gun" in tlow or "shot" in tlow or "threat" in tlow or "confess" in tlow:
			f = "DanDeputyHostile.png"
		elif "sigh" in tlow or "fine" in tlow or "tired" in tlow or "asleep" in tlow:
			f = "DanDeputyTired.png"
		result["file"] = f
		return result

	if "maid" in low or "723" in low:
		result["id"] = "maidbot"
		result["display"] = "Maidbot 723"
		result["side"] = "right"
		result["flip_h"] = true
		result["color"] = Color(0.96, 0.56, 0.52)
		var f := "DanMaidNeutral.png"
		if "spaz" in tlow or "emergency" in tlow or "intruder" in tlow or "self-defen" in tlow or "revolu" in tlow:
			f = "DanMaidHostile.png"
		elif "calculat" in tlow or "clause" in tlow or "strange" in tlow:
			f = "DanMaidThoughtful.png"
		elif "handbook" in tlow or "affirmative" in tlow or "designated" in tlow or "policy" in tlow:
			f = "DanMaidExplaining.png"
		elif "service" in tlow or "enjoy" in tlow or "thank you" in tlow or "young master" in tlow:
			f = "DanMaidDelight.png"
		elif "slip" in tlow or "pardon" in tlow or "?" in line_text:
			f = "DanMaidConfused.png"
		result["file"] = f
		return result

	if "henry" in low or "noble" in low:
		result["id"] = "henry"
		result["display"] = "Lord Henry"
		result["side"] = "right"
		result["flip_h"] = true
		result["color"] = Color(0.94, 0.88, 0.68)
		var f := "DanNobleNeutral.png"
		if "peasant" in tlow or "commoner" in tlow or "mutt" in tlow or "handkerchief" in tlow or "shit" in tlow:
			f = "DanNobleDisgust.png"
		elif "hahaha" in tlow or "funny" in tlow or "screwy" in tlow or "mock" in tlow:
			f = "DanNobleSmug.png"
		elif "betters" in tlow or "milord" in tlow or "father" in tlow:
			f = "DanNoblePrideful.png"
		elif "yawn" in tlow or "boring" in tlow or "tired" in tlow or "done here" in tlow:
			f = "DanNobleTired.png"
		elif "oh." in tlow or "surpris" in tlow:
			f = "DanNobleSurprised.png"
		result["file"] = f
		return result

	if "festus" in low or "thief" in low:
		result["id"] = "festus"
		result["display"] = "Festus"
		result["side"] = "right"
		result["flip_h"] = true
		result["color"] = Color(0.84, 0.72, 0.56)
		var f := "DanThiefAnxious.png"
		if "whisper" in tlow or "didn't hear it" in tlow:
			f = "DanThiefWhispering.png"
		elif "shock" in tlow or "what's this" in tlow:
			f = "DanThiefShock.png"
		elif "panic" in tlow or "swear" in tlow or "hasty" in tlow or "please" in tlow:
			f = "DanThiefFearful.png"
		elif "fuck" in tlow or "waste" in tlow or "breath" in tlow:
			f = "DanThiefPissed.png"
		elif "rat" in tlow or "blame" in tlow or "end of story" in tlow:
			f = "DanThiefAnger.png"
		elif "night owl" in tlow or "just great" in tlow or "waking up" in tlow:
			f = "DanThiefTired.png"
		result["file"] = f
		return result

	if "racheal" in low or "rachael" in low or "business" in low:
		result["id"] = "rachael"
		result["display"] = "Racheal Solomon"
		result["side"] = "right"
		result["flip_h"] = false
		result["color"] = Color(0.78, 0.72, 0.92)
		result["file"] = "RachaelNeutral.png"
		return result

	if "gideon" in low or "bodyguard" in low:
		result["id"] = "gideon"
		result["display"] = "Gideon"
		result["side"] = "right"
		result["flip_h"] = false
		result["color"] = Color(0.86, 0.48, 0.42)
		result["file"] = "GideonNeutral.png"
		return result

	if "godswill" in low or "corpse" in low or "enforcer" in low:
		result["id"] = "godswill"
		result["display"] = "Godswill Samson"
		result["side"] = "right"
		result["flip_h"] = true
		result["color"] = Color(0.62, 0.74, 0.62)
		result["file"] = "DanEnforcerDead.png"
		return result

	return result


func _update_portraits(info: Dictionary, line_text: String) -> void:
	# Always keep David ready on the left once dialogue starts
	if left_portrait.texture == null:
		left_portrait.texture = _load_portrait("DavidNeutral.png")
		left_portrait.visible = left_portrait.texture != null

	# If inspecting the corpse without a character name, show dead Godswill on the right
	var side: String = info["side"]
	if side == "none" and ("corpse" in line_text.to_lower() or "rigor mortis" in line_text.to_lower()):
		right_portrait.texture = _load_portrait("DanEnforcerDead.png")
		right_portrait.flip_h = true
		right_portrait.visible = right_portrait.texture != null
		_current_right_char = "godswill"

	if side == "left":
		var tex := _load_portrait(info["file"])
		if tex != null:
			left_portrait.texture = tex
			left_portrait.visible = true
		_set_portrait_emphasis(left_portrait, _left_base_top, true)
		if right_portrait.visible:
			_set_portrait_emphasis(right_portrait, _right_base_top, false)
	elif side == "right":
		var tex := _load_portrait(info["file"])
		if tex != null:
			var is_new_char: bool = (_current_right_char != info["id"])
			_current_right_char = info["id"]
			right_portrait.texture = tex
			right_portrait.flip_h = bool(info["flip_h"])
			right_portrait.visible = true
			if is_new_char:
				right_portrait.modulate.a = 0.0
				var fade := create_tween()
				fade.tween_property(right_portrait, "modulate:a", 1.0, 0.16)
		_set_portrait_emphasis(right_portrait, _right_base_top, true)
		if left_portrait.visible:
			_set_portrait_emphasis(left_portrait, _left_base_top, false)
	else:
		# Narrator line: gently dim both portraits so narration pops
		if left_portrait.visible:
			_set_portrait_emphasis(left_portrait, _left_base_top, false)
		if right_portrait.visible:
			_set_portrait_emphasis(right_portrait, _right_base_top, false)


func _set_portrait_emphasis(rect: TextureRect, base_top: float, is_active: bool) -> void:
	var mat := rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("dim_amount", 0.0 if is_active else 0.78)
		mat.set_shader_parameter("outline_width", 3.2 if is_active else 1.5)
	var target_top := base_top - (12.0 if is_active else 0.0)
	var tw := create_tween()
	tw.tween_property(rect, "offset_top", target_top, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if is_instance_valid(dialogue_line):
		progress.visible = not dialogue_label.is_typing and dialogue_line.responses.size() == 0 and not dialogue_line.has_tag("voice")


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not balloon.visible:
		return
	get_viewport().set_input_as_handled()

	var confirm_pressed: bool = event.is_action_pressed(next_action) or event.is_action_pressed(&"interact")

	if dialogue_label.is_typing:
		if confirm_pressed or event.is_action_pressed(skip_action):
			dialogue_label.skip_typing()
		return

	if dialogue_line == null:
		return

	if dialogue_line.responses.size() > 0:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_W, KEY_A, KEY_UP, KEY_LEFT:
					_move_response_focus(-1)
					return
				KEY_S, KEY_D, KEY_DOWN, KEY_RIGHT:
					_move_response_focus(1)
					return
			if confirm_pressed:
				var focused := get_viewport().gui_get_focus_owner()
				if focused is Button and focused.get_parent() == responses_menu:
					focused.pressed.emit()
					return
			var idx: int = event.keycode - KEY_1
			if idx >= 0 and idx < dialogue_line.responses.size():
				var resp: DialogueResponse = dialogue_line.responses[idx]
				if resp.is_allowed:
					next(resp.next_id)
		return

	if is_waiting_for_input and (confirm_pressed or event.is_action_pressed(skip_action)):
		next(dialogue_line.next_id)


func _move_response_focus(step: int) -> void:
	var btns: Array[Button] = []
	for child in responses_menu.get_children():
		if child is Button and child.visible and not child.disabled:
			btns.append(child as Button)
	if btns.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var cur_idx := btns.find(focused)
	if focused == null or cur_idx == -1:
		# First navigation press highlights top option (Down/S) or bottom option (Up/W)
		btns[0 if step > 0 else btns.size() - 1].grab_focus()
	else:
		btns[posmod(cur_idx + step, btns.size())].grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _locale != TranslationServer.get_locale() and is_instance_valid(dialogue_label):
		_locale = TranslationServer.get_locale()
		var visible_ratio = dialogue_label.visible_ratio
		dialogue_line = await dialogue_resource.get_next_dialogue_line(dialogue_line.id)
		if visible_ratio < 1:
			dialogue_label.skip_typing()


func start(with_dialogue_resource: DialogueResource = null, title: String = "", extra_game_states: Array = []) -> void:
	temporary_game_states = [self] + extra_game_states
	is_waiting_for_input = false
	_current_right_char = ""
	right_portrait.hide()
	if is_instance_valid(with_dialogue_resource):
		dialogue_resource = with_dialogue_resource
	if not title.is_empty():
		start_from_title = title
	dialogue_line = await dialogue_resource.get_next_dialogue_line(start_from_title, temporary_game_states)
	show()


func apply_dialogue_line() -> void:
	mutation_cooldown.stop()

	progress.hide()
	is_waiting_for_input = false
	balloon.focus_mode = Control.FOCUS_ALL
	balloon.grab_focus()

	var speaker_info := _resolve_speaker(dialogue_line.character, dialogue_line.text)
	var has_name: bool = not str(speaker_info["display"]).is_empty()
	# Keep CharacterLabel visible as an expanding spacer so SKIP >> stays pinned top-right!
	character_label.visible = true
	divider.visible = has_name
	if has_name:
		character_label.modulate = speaker_info["color"]
		character_label.text = "[center][b]%s[/b][/center]" % tr(str(speaker_info["display"]), "dialogue")
	else:
		character_label.text = ""

	_update_portraits(speaker_info, dialogue_line.text)

	dialogue_label.hide()
	dialogue_label.dialogue_line = dialogue_line

	responses_menu.hide()
	responses_menu.responses = dialogue_line.responses

	balloon.show()
	will_hide_balloon = false

	dialogue_label.show()
	if not dialogue_line.text.is_empty():
		dialogue_label.type_out()
		await dialogue_label.finished_typing

	if dialogue_line.has_tag("voice"):
		audio_stream_player.stream = load(dialogue_line.get_tag_value("voice"))
		audio_stream_player.play()
		await audio_stream_player.finished
		next(dialogue_line.next_id)
	elif dialogue_line.responses.size() > 0:
		balloon.focus_mode = Control.FOCUS_NONE
		responses_menu.show()
		call_deferred("_clear_response_focus")
	elif dialogue_line.time != "":
		var time = dialogue_line.text.length() * 0.02 if dialogue_line.time == "auto" else dialogue_line.time.to_float()
		await get_tree().create_timer(time).timeout
		next(dialogue_line.next_id)
	else:
		is_waiting_for_input = true
		balloon.focus_mode = Control.FOCUS_ALL
		balloon.grab_focus()


func _clear_response_focus() -> void:
	# Leave all response choices unselected until the player deliberately presses
	# WASD / Arrows, clicks, or hits a number key (prevents accidental Space-spam clicks!)
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


func next(next_id: String) -> void:
	dialogue_line = await dialogue_resource.get_next_dialogue_line(next_id, temporary_game_states)


#region Signals

func _on_mutation_cooldown_timeout() -> void:
	if will_hide_balloon:
		will_hide_balloon = false
		balloon.hide()


func _on_mutated(_mutation: Dictionary) -> void:
	if not _mutation.is_inline:
		is_waiting_for_input = false
		will_hide_balloon = true
		mutation_cooldown.start(0.1)


func _on_balloon_gui_input(event: InputEvent) -> void:
	var skip_button_was_pressed: bool = event.is_action_pressed(skip_action)
	if dialogue_label.is_typing:
		var mouse_was_clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
		if mouse_was_clicked or skip_button_was_pressed:
			get_viewport().set_input_as_handled()
			dialogue_label.skip_typing()
		return

	if not is_waiting_for_input:
		return
	if dialogue_line.responses.size() > 0:
		return

	get_viewport().set_input_as_handled()

	if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT:
		next(dialogue_line.next_id)
	elif event.is_action_pressed(next_action) or skip_button_was_pressed:
		next(dialogue_line.next_id)


func _on_responses_menu_response_selected(response: DialogueResponse) -> void:
	next(response.next_id)


func _on_skip_pressed() -> void:
	while dialogue_line != null:
		if dialogue_line.responses.size() > 0:
			break
		var scout_line = await dialogue_resource.get_next_dialogue_line(dialogue_line.next_id, temporary_game_states)
		if scout_line == null or scout_line.id == dialogue_line.id:
			break
		dialogue_line = scout_line

#endregion

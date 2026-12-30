extends Control

## Redesigned Prestige Noir Death Screen for 3 Days to Die

var _card: PanelContainer = null
var _fade_bg: ColorRect = null


func _ready() -> void:
	# Replace the old placeholder layout with a crisp crimson-noir dossier death screen
	for c in get_children():
		c.queue_free()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_noir_death_screen()
	visibility_changed.connect(_on_visibility_changed)


func _make_style(bg: Color, border: Color, radius: int = 6, bw: int = 2, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


func _build_noir_death_screen() -> void:
	_fade_bg = ColorRect.new()
	_fade_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_bg.color = Color(0.08, 0.015, 0.02, 0.86)
	add_child(_fade_bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_bg.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(540, 290)
	_card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.03, 0.035, 0.96), Color(0.76, 0.22, 0.20, 0.95), 8, 2, 28))
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_card.add_child(vbox)

	var tag := Label.new()
	tag.text = "EADRICSBURH EXPRESS  ·  CASE GONE COLD"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.86, 0.42, 0.36))
	vbox.add_child(tag)

	var title := Label.new()
	title.text = "YOU DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(0.96, 0.24, 0.22))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(title)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(260, 2)
	sep.color = Color(0.78, 0.26, 0.22, 0.65)
	var sep_wrap := CenterContainer.new()
	sep_wrap.add_child(sep)
	vbox.add_child(sep_wrap)

	var sub := Label.new()
	sub.text = "The train thunders on through the dark.\nAnother secret buried before Eadricsburh."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.88, 0.82, 0.76))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var retry_btn := Button.new()
	retry_btn.text = "Return to Last Checkpoint"
	retry_btn.add_theme_font_size_override("font_size", 15)
	retry_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
	retry_btn.add_theme_stylebox_override("normal", _make_style(Color(0.24, 0.09, 0.08, 0.95), Color(0.92, 0.66, 0.34), 5, 2, 10))
	retry_btn.add_theme_stylebox_override("hover", _make_style(Color(0.36, 0.13, 0.11, 0.98), Color(1.0, 0.82, 0.44), 5, 2, 10))
	retry_btn.add_theme_stylebox_override("focus", _make_style(Color(0.36, 0.13, 0.11, 0.98), Color(1.0, 0.82, 0.44), 5, 2, 10))
	retry_btn.pressed.connect(_on_return_to_last_checkpoint_pressed)
	btn_row.add_child(retry_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Day 1"
	restart_btn.add_theme_font_size_override("font_size", 15)
	restart_btn.add_theme_color_override("font_color", Color(0.84, 0.80, 0.76))
	restart_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.07, 0.08, 0.92), Color(0.50, 0.40, 0.34), 5, 1, 10))
	restart_btn.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.12, 0.13, 0.95), Color(0.86, 0.68, 0.40), 5, 2, 10))
	restart_btn.pressed.connect(_on_restart_pressed)
	btn_row.add_child(restart_btn)


func _on_visibility_changed() -> void:
	if visible and _fade_bg != null and _card != null:
		_fade_bg.modulate.a = 0.0
		_card.scale = Vector2(0.92, 0.92)
		_card.pivot_offset = _card.size * 0.5
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_fade_bg, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_card, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_return_to_last_checkpoint_pressed() -> void:
	GameStates.scene_on_going = false
	Misc.reset_scene_to_last_checkpoint()
	hide()


func _on_restart_pressed() -> void:
	hide()
	GameStates.reset_full_run()
	get_tree().reload_current_scene()

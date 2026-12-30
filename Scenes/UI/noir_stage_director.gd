extends CanvasLayer
class_name NoirStageDirector

## Cinematic Noir Cut Overlay, Stylized Time-of-Day Transition Cards & Foley SFX
## - Scene Staging Cuts: crisp blackout + italic beat caption + door/footstep/gunshot foley
## - Time-of-Day Transitions: color-coded atmospheric backdrop + animated Sun / Sunset /
##   Crescent Moon emblem + gold film-stripe wipe ("DAY 2", "D-DAY", Afternoon/Evening icons)

signal camera_kick_requested(strength: float, duration: float)


class CelestialEmblem extends Control:
	var mode: String = "Morning"  # "Morning", "Afternoon", "Evening", "Deadline"
	var spin: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(130, 130)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if visible:
			spin += delta * 0.45
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var ring_col := Color(0.96, 0.80, 0.44, 0.90)
		# Outer delicate compass ring
		draw_arc(c, 54.0, 0.0, TAU, 48, Color(ring_col.r, ring_col.g, ring_col.b, 0.35), 2.0, true)
		draw_arc(c, 46.0, 0.0, TAU, 48, ring_col, 2.5, true)

		match mode:
			"Evening":
				# Glowing silver-ivory crescent moon + twinkling stars
				var moon_bg := Color(0.05, 0.07, 0.16)
				draw_circle(c + Vector2(-4, -2), 24.0, Color(0.94, 0.92, 0.80))
				draw_circle(c + Vector2(10, -7), 20.5, moon_bg)
				var pulse := 0.75 + 0.25 * sin(spin * 5.0)
				draw_circle(c + Vector2(20, -18), 3.6 * pulse, Color(1.0, 0.95, 0.72))
				draw_circle(c + Vector2(24, 10), 2.6 * pulse, Color(0.84, 0.92, 1.0))
				draw_circle(c + Vector2(-24, 20), 2.2 * pulse, Color(0.95, 0.92, 0.82))
			"Afternoon":
				# Warm golden-orange setting sun dipping over horizon lines
				var sun_col := Color(1.0, 0.62, 0.24)
				draw_circle(c + Vector2(0, 4), 20.0, sun_col)
				for i in range(7):
					var ang := PI + float(i) * (PI / 6.0)
					var p0 := c + Vector2(0, 4) + Vector2(cos(ang), sin(ang)) * 25.0
					var p1 := c + Vector2(0, 4) + Vector2(cos(ang), sin(ang)) * 37.0
					draw_line(p0, p1, Color(1.0, 0.78, 0.38), 3.0, true)
				# Horizon water/plains bands
				draw_line(c + Vector2(-34, 14), c + Vector2(34, 14), Color(0.98, 0.82, 0.48), 3.0, true)
				draw_line(c + Vector2(-24, 22), c + Vector2(24, 22), Color(0.95, 0.68, 0.34, 0.75), 2.2, true)
				draw_line(c + Vector2(-14, 29), c + Vector2(14, 29), Color(0.90, 0.56, 0.28, 0.55), 1.8, true)
			"Deadline":
				# Crimson-gold station bell / warning star
				var col := Color(0.98, 0.34, 0.30)
				draw_circle(c, 16.0, col)
				for i in range(8):
					var ang := spin + float(i) * (TAU / 8.0)
					draw_line(c + Vector2(cos(ang), sin(ang)) * 21.0, c + Vector2(cos(ang), sin(ang)) * 38.0, Color(1.0, 0.82, 0.44), 3.0, true)
			_:
				# Crisp rotating Morning Sun (Dawn)
				var sun_col := Color(1.0, 0.86, 0.36)
				draw_circle(c, 19.0, sun_col)
				for i in range(12):
					var ang := spin + float(i) * (TAU / 12.0)
					var inner := 24.0
					var outer := 38.0 if i % 2 == 0 else 32.0
					draw_line(c + Vector2(cos(ang), sin(ang)) * inner, c + Vector2(cos(ang), sin(ang)) * outer, sun_col, 2.8, true)


var blackout: ColorRect
var flash_rect: ColorRect
var caption_label: Label

# Stylized Time-of-Day Card UI
var time_backdrop: ColorRect
var time_card_box: VBoxContainer
var emblem: CelestialEmblem
var stripe_line: ColorRect
var time_title_label: Label
var time_sub_label: Label

var sfx_player: AudioStreamPlayer


func _ready() -> void:
	layer = 115

	# 1. Standard Noir Scene-Cut Blackout
	blackout = ColorRect.new()
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.color = Color(0.02, 0.015, 0.025, 0.0)
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(blackout)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blackout.add_child(center)

	caption_label = Label.new()
	caption_label.add_theme_font_size_override("font_size", 22)
	caption_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.78, 1.0))
	caption_label.modulate.a = 0.0
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(caption_label)

	# 2. Calm Translucent Time-of-Day Overlay (lets the LIVE 3D sky & Sun/Moon timelapse shine behind it!)
	time_backdrop = ColorRect.new()
	time_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	time_backdrop.color = Color(0.05, 0.07, 0.16, 0.0)
	time_backdrop.visible = false
	time_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(time_backdrop)

	var tcenter := CenterContainer.new()
	tcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_backdrop.add_child(tcenter)

	var card_pill := PanelContainer.new()
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.04, 0.03, 0.05, 0.56)
	pill_sb.border_color = Color(0.90, 0.72, 0.38, 0.65)
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(10)
	pill_sb.set_content_margin_all(22)
	card_pill.add_theme_stylebox_override("panel", pill_sb)
	card_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcenter.add_child(card_pill)

	time_card_box = VBoxContainer.new()
	time_card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	time_card_box.add_theme_constant_override("separation", 10)
	time_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_pill.add_child(time_card_box)

	var ewrap := CenterContainer.new()
	ewrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_card_box.add_child(ewrap)

	emblem = CelestialEmblem.new()
	emblem.pivot_offset = Vector2(65, 65)
	ewrap.add_child(emblem)

	var swrap := CenterContainer.new()
	swrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_card_box.add_child(swrap)

	stripe_line = ColorRect.new()
	stripe_line.custom_minimum_size = Vector2(280, 2)
	stripe_line.color = Color(0.96, 0.80, 0.44, 0.85)
	stripe_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swrap.add_child(stripe_line)

	time_title_label = Label.new()
	time_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_title_label.add_theme_font_size_override("font_size", 42)
	time_title_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78))
	time_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_card_box.add_child(time_title_label)

	time_sub_label = Label.new()
	time_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_sub_label.add_theme_font_size_override("font_size", 15)
	time_sub_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.74, 0.90))
	time_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_card_box.add_child(time_sub_label)

	# 3. Gunshot Muzzle Flash Overlay
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1.0, 0.94, 0.78, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)

	sfx_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.75
	sfx_player.stream = gen
	sfx_player.volume_db = -8.0
	add_child(sfx_player)
	sfx_player.play()


func play_foley(kind: String) -> void:
	var pb := sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var sr := 22050.0
	var avail := pb.get_frames_available()
	if avail <= 0:
		return

	match kind:
		"gunshot":
			var n := mini(int(0.32 * sr), avail)
			for i in range(n):
				var t := float(i) / sr
				var crack := randf_range(-1.0, 1.0) * exp(-t * 28.0)
				var boom := sin(t * TAU * 85.0 * exp(-t * 6.0)) * exp(-t * 14.0) * 0.7
				var s := clampf((crack * 0.85 + boom) * 0.85, -0.95, 0.95)
				pb.push_frame(Vector2(s, s))
		"door_burst":
			var n := mini(int(0.28 * sr), avail)
			for i in range(n):
				var t := float(i) / sr
				var thud := sin(t * TAU * 62.0) * exp(-t * 22.0) * 0.9
				var rattle := randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.45
				var s := clampf((thud + rattle) * 0.75, -0.9, 0.9)
				pb.push_frame(Vector2(s, s))
		"footsteps", "disperse":
			var n := mini(int(0.55 * sr), avail)
			var beats := [0.02, 0.14, 0.25, 0.37, 0.46]
			for i in range(n):
				var t := float(i) / sr
				var s := 0.0
				for b: float in beats:
					var dt := t - b
					if dt >= 0.0 and dt < 0.05:
						var env := exp(-dt * 65.0)
						s += (sin(dt * TAU * 115.0) * 0.55 + randf_range(-0.45, 0.45)) * env
				s = clampf(s * 0.55, -0.85, 0.85)
				pb.push_frame(Vector2(s, s))
		"chime_day":
			# Warm vintage brass railway chime for new Day / D-Day
			var n := mini(int(0.65 * sr), avail)
			for i in range(n):
				var t := float(i) / sr
				var env := exp(-t * 4.5)
				var s := (sin(t * TAU * 392.0) * 0.5 + sin(t * TAU * 587.3) * 0.35 + sin(t * TAU * 784.0) * 0.15) * env * 0.42
				pb.push_frame(Vector2(s, s))
		"chime_shift":
			# Soft atmospheric shift tone for Afternoon / Evening
			var n := mini(int(0.45 * sr), avail)
			for i in range(n):
				var t := float(i) / sr
				var env := exp(-t * 6.0)
				var s := (sin(t * TAU * 293.6) * 0.6 + sin(t * TAU * 440.0) * 0.3) * env * 0.35
				pb.push_frame(Vector2(s, s))


func play_gunshot_flash() -> void:
	play_foley("gunshot")
	camera_kick_requested.emit(0.24, 0.35)
	flash_rect.color.a = 0.78
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tw.finished


func run_time_transition(on_switch: Callable, day: int, period: String, subtitle: String = "", is_deadline: bool = false) -> void:
	# Gentle, calm atmospheric tint (NOT an opaque jarring flash!) so you watch the LIVE 3D
	# Sun/Moon arc across the sky and watch the background sweep smoothly into the new time of day!
	var bg_col := Color(0.14, 0.22, 0.34, 1.0)
	var target_bg_alpha := 0.22
	var stripe_col := Color(0.98, 0.84, 0.40, 0.9)
	var show_big_title := false
	var big_title := ""
	var small_sub := subtitle

	if is_deadline:
		emblem.mode = "Deadline"
		bg_col = Color(0.14, 0.03, 0.04, 1.0)
		target_bg_alpha = 0.72
		stripe_col = Color(0.98, 0.38, 0.34, 0.92)
		show_big_title = true
		big_title = "EADRICSBURH STATION"
		small_sub = "Your three days are up."
	else:
		emblem.mode = period
		match period:
			"Morning":
				bg_col = Color(0.16, 0.26, 0.40, 1.0)
				target_bg_alpha = 0.20
				stripe_col = Color(1.0, 0.86, 0.42, 0.92)
				show_big_title = true
				if day >= 3:
					big_title = "D - DAY"
					small_sub = "Final Day — Eadricsburh lies on the horizon"
				else:
					big_title = "DAY %d" % day
					small_sub = "Two days left until Eadricsburh" if day == 2 else "Three days until Eadricsburh"
			"Afternoon":
				bg_col = Color(0.32, 0.14, 0.08, 1.0)
				target_bg_alpha = 0.16
				stripe_col = Color(1.0, 0.68, 0.30, 0.9)
				show_big_title = false
				small_sub = "AFTERNOON"
			"Evening":
				bg_col = Color(0.05, 0.07, 0.17, 1.0)
				target_bg_alpha = 0.22
				stripe_col = Color(0.76, 0.82, 0.98, 0.85)
				show_big_title = false
				small_sub = "EVENING"

	time_title_label.visible = show_big_title
	time_title_label.text = big_title
	time_sub_label.visible = (small_sub != "")
	time_sub_label.text = small_sub
	stripe_line.color = stripe_col

	time_backdrop.visible = true
	time_backdrop.color = Color(bg_col.r, bg_col.g, bg_col.b, 0.0)
	var card_pill := time_card_box.get_parent() as Control
	if card_pill != null:
		card_pill.modulate.a = 0.0
	emblem.scale = Vector2(0.84, 0.84)
	stripe_line.custom_minimum_size = Vector2(20, 2)

	# Trigger the LIVE 3D sky & Sun/Moon timelapse IMMEDIATELY so the background sweeps smoothly
	# behind the train while the sleek emblem & Day title glide into view!
	if on_switch.is_valid():
		on_switch.call()

	play_foley("door_burst" if is_deadline else ("chime_day" if show_big_title else "chime_shift"))

	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(time_backdrop, "color:a", target_bg_alpha, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if card_pill != null:
		tw_in.tween_property(card_pill, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw_in.tween_property(emblem, "scale", Vector2(1.0, 1.0), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(stripe_line, "custom_minimum_size:x", 260.0 if show_big_title else 140.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_in.finished

	var hold := 1.25 if (show_big_title or is_deadline) else 0.95
	await get_tree().create_timer(hold).timeout

	var tw_out := create_tween().set_parallel(true)
	tw_out.tween_property(time_backdrop, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if card_pill != null:
		tw_out.tween_property(card_pill, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	await tw_out.finished

	time_backdrop.visible = false


func run_cut(on_blackout: Callable, caption: String = "", sfx: String = "footsteps") -> void:
	caption_label.text = caption
	caption_label.modulate.a = 0.0

	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(blackout, "color:a", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if caption != "":
		tw_in.tween_property(caption_label, "modulate:a", 1.0, 0.22)
	await tw_in.finished

	if sfx != "":
		play_foley(sfx)
	if sfx == "door_burst":
		camera_kick_requested.emit(0.14, 0.22)

	if on_blackout.is_valid():
		on_blackout.call()

	var hold := 0.85 if caption != "" else 0.22
	await get_tree().create_timer(hold).timeout

	var tw_out := create_tween().set_parallel(true)
	tw_out.tween_property(blackout, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if caption != "":
		tw_out.tween_property(caption_label, "modulate:a", 0.0, 0.18)
	await tw_out.finished

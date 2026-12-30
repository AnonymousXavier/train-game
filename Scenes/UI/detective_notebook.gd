extends Control
class_name DetectiveNotebookUI

## Minimalist HUD & RimWorld-Style Pull-Up Case Drawer for 3 Days to Die
## - Top-left: Circular Morning Sun / Sunset / Crescent Moon dial synced with Time of Day
##   + compact Day/Time & Actions counter + current objective
## - Bottom-left: Always-accessible "Case [Tab]" button (works EVEN during dialogue!)
##   that slides up a compact 3-tab drawer (Inventory | Suspects | Case Log) and
##   auto-hides whenever you click outside it
## - Top-right: Minimalist "||" display/audio menu + Ending victory card

signal visual_action_requested(action_name: String)


class DayDialWidget extends Control:
	var day_num: int = 1
	var period: String = "Morning"  # "Morning", "Afternoon", "Evening"

	func _init() -> void:
		custom_minimum_size = Vector2(54, 54)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := 24.0
		# Medallion background tinted subtly by time of day
		var bg := Color(0.10, 0.14, 0.22, 0.90)
		if period == "Afternoon":
			bg = Color(0.22, 0.11, 0.08, 0.90)
		elif period == "Evening":
			bg = Color(0.05, 0.06, 0.12, 0.92)
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 36, Color(0.84, 0.64, 0.32, 0.96), 2.2, true)

		if period == "Evening":
			# Glowing silver crescent moon + 2 tiny stars
			draw_circle(c + Vector2(-2, -1), 10.0, Color(0.92, 0.90, 0.76))
			draw_circle(c + Vector2(4, -3), 8.5, bg)
			draw_circle(c + Vector2(9, -8), 1.6, Color(1.0, 0.94, 0.72))
			draw_circle(c + Vector2(10, 5), 1.2, Color(0.85, 0.90, 1.0))
		elif period == "Afternoon":
			# Low amber setting sun over horizon bar
			var sun_col := Color(0.98, 0.58, 0.24)
			draw_circle(c + Vector2(0, 2), 9.0, sun_col)
			for i in range(5):
				var ang := PI + float(i) * (PI / 4.0)
				draw_line(c + Vector2(0, 2) + Vector2(cos(ang), sin(ang)) * 11.5, c + Vector2(0, 2) + Vector2(cos(ang), sin(ang)) * 16.0, sun_col, 2.0, true)
			draw_line(c + Vector2(-15, 7), c + Vector2(15, 7), Color(0.88, 0.68, 0.36), 2.0, true)
		else:
			# Crisp bright golden Morning sun
			var sun_col := Color(1.0, 0.84, 0.34)
			draw_circle(c, 8.2, sun_col)
			for i in range(8):
				var ang := float(i) * (TAU / 8.0)
				draw_line(c + Vector2(cos(ang), sin(ang)) * 11.5, c + Vector2(cos(ang), sin(ang)) * 16.2, sun_col, 2.0, true)


var day_dial: DayDialWidget
var day_actions_label: Label
var objective_label: Label
var top_left_box: Control

var drawer_toggle_btn: Button
var drawer_panel: PanelContainer
var drawer_open: bool = false
var tab_evidence_btn: Button
var tab_suspects_btn: Button
var tab_log_btn: Button
var list_scroll: ScrollContainer
var item_list: VBoxContainer
var detail_title: Label
var detail_body: RichTextLabel
var unlock_diary_btn: Button

var menu_btn: Button
var menu_panel: PanelContainer
var menu_open: bool = false
var menu_status_labels: Dictionary = {}

var toast_panel: PanelContainer
var toast_label: Label
var toast_timer: float = 0.0

var scream_banner: PanelContainer
var scream_timer: float = 0.0

var interact_panel: PanelContainer
var interact_vbox: VBoxContainer

var ending_backdrop: ColorRect
var ending_tag_lbl: Label
var ending_title_lbl: Label
var ending_body_lbl: Label
var ending_count_lbl: Label

var active_tab: String = "evidence"  # "evidence", "suspects", "log"
var selected_key: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	GameStates.state_changed.connect(_refresh)
	GameStates.clue_added.connect(_show_toast)
	GameStates.scream_triggered.connect(_show_scream_banner)
	GameStates.case_solved.connect(_show_ending)
	GameStates.nearby_interactables_changed.connect(_refresh_interact_picker)
	_refresh()
	_refresh_interact_picker()


func _make_box_style(bg: Color, border: Color, radius: int = 5, bw: int = 2, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


func _build_ui() -> void:
	# 1. Top-Left Minimalist Day/Time Dial + Actions Counter
	top_left_box = VBoxContainer.new()
	top_left_box.position = Vector2(14, 12)
	top_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_theme_constant_override("separation", 4)
	add_child(top_left_box)

	var dial_row := HBoxContainer.new()
	dial_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial_row.add_theme_constant_override("separation", 10)
	top_left_box.add_child(dial_row)

	day_dial = DayDialWidget.new()
	dial_row.add_child(day_dial)

	var meta_col := VBoxContainer.new()
	meta_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_col.alignment = BoxContainer.ALIGNMENT_CENTER
	dial_row.add_child(meta_col)

	day_actions_label = Label.new()
	day_actions_label.add_theme_font_size_override("font_size", 15)
	day_actions_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.78))
	day_actions_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	day_actions_label.add_theme_constant_override("shadow_offset_x", 1)
	day_actions_label.add_theme_constant_override("shadow_offset_y", 1)
	meta_col.add_child(day_actions_label)

	objective_label = Label.new()
	objective_label.add_theme_font_size_override("font_size", 12)
	objective_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42))
	objective_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	objective_label.add_theme_constant_override("shadow_offset_x", 1)
	objective_label.add_theme_constant_override("shadow_offset_y", 1)
	meta_col.add_child(objective_label)

	# 2. Top-Right Minimalist "||" Menu Button + Popover
	menu_btn = Button.new()
	menu_btn.text = "||"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.anchor_left = 1.0
	menu_btn.anchor_right = 1.0
	menu_btn.offset_left = -52
	menu_btn.offset_right = -14
	menu_btn.offset_top = 12
	menu_btn.offset_bottom = 46
	menu_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.06, 0.07, 0.86), Color(0.76, 0.58, 0.30, 0.9), 4, 2, 4))
	menu_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.18, 0.12, 0.09, 0.94), Color(0.96, 0.78, 0.38), 4, 2, 4))
	menu_btn.pressed.connect(_toggle_menu)
	add_child(menu_btn)

	menu_panel = PanelContainer.new()
	menu_panel.anchor_left = 1.0
	menu_panel.anchor_right = 1.0
	menu_panel.offset_left = -246
	menu_panel.offset_right = -14
	menu_panel.offset_top = 52
	menu_panel.offset_bottom = 264
	menu_panel.visible = false
	menu_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.06, 0.07, 0.95), Color(0.76, 0.58, 0.30), 5, 2, 10))
	add_child(menu_panel)

	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 6)
	menu_panel.add_child(mbox)

	var mtitle := Label.new()
	mtitle.text = "DISPLAY & TIME"
	mtitle.add_theme_font_size_override("font_size", 13)
	mtitle.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42))
	mbox.add_child(mtitle)

	for pair in [
		["pixel", "Pixel Scale [P]"],
		["mood", "Time / Sky [L]"],
		["cam", "Camera View [V]"],
		["dither", "Bayer Dither [F]"],
		["audio", "Rail SFX [M]"],
	]:
		var btn := Button.new()
		btn.text = pair[1]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		var act: String = pair[0]
		btn.pressed.connect(func() -> void: visual_action_requested.emit(act))
		mbox.add_child(btn)
		menu_status_labels[act] = btn

	# 3. Bottom-Left ALWAYS-AVAILABLE Case [Tab] Button + Pull-Up Drawer
	drawer_toggle_btn = Button.new()
	drawer_toggle_btn.text = "Case [Tab] (0)"
	drawer_toggle_btn.focus_mode = Control.FOCUS_NONE
	drawer_toggle_btn.anchor_top = 1.0
	drawer_toggle_btn.anchor_bottom = 1.0
	drawer_toggle_btn.offset_left = 14
	drawer_toggle_btn.offset_right = 142
	drawer_toggle_btn.offset_top = -46
	drawer_toggle_btn.offset_bottom = -12
	drawer_toggle_btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.06, 0.07, 0.90), Color(0.76, 0.58, 0.30, 0.92), 4, 2, 6))
	drawer_toggle_btn.add_theme_stylebox_override("hover", _make_box_style(Color(0.20, 0.13, 0.09, 0.96), Color(0.98, 0.80, 0.40), 4, 2, 6))
	drawer_toggle_btn.pressed.connect(toggle_drawer)
	add_child(drawer_toggle_btn)

	drawer_panel = PanelContainer.new()
	drawer_panel.anchor_top = 1.0
	drawer_panel.anchor_bottom = 1.0
	drawer_panel.offset_left = 14
	drawer_panel.offset_right = 440
	drawer_panel.offset_top = -410
	drawer_panel.offset_bottom = -52
	drawer_panel.visible = false
	drawer_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.07, 0.05, 0.06, 0.96), Color(0.82, 0.62, 0.30, 0.96), 6, 2, 10))
	add_child(drawer_panel)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 6)
	drawer_panel.add_child(dvbox)

	var dheader := HBoxContainer.new()
	dheader.add_theme_constant_override("separation", 5)
	dvbox.add_child(dheader)

	tab_evidence_btn = Button.new()
	tab_evidence_btn.text = "Clues"
	tab_evidence_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_evidence_btn.focus_mode = Control.FOCUS_NONE
	tab_evidence_btn.pressed.connect(func() -> void: _switch_tab("evidence"))
	dheader.add_child(tab_evidence_btn)

	tab_suspects_btn = Button.new()
	tab_suspects_btn.text = "Suspects"
	tab_suspects_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_suspects_btn.focus_mode = Control.FOCUS_NONE
	tab_suspects_btn.pressed.connect(func() -> void: _switch_tab("suspects"))
	dheader.add_child(tab_suspects_btn)

	tab_log_btn = Button.new()
	tab_log_btn.text = "Timeline"
	tab_log_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_log_btn.focus_mode = Control.FOCUS_NONE
	tab_log_btn.pressed.connect(func() -> void: _switch_tab("log"))
	dheader.add_child(tab_log_btn)

	var dsplit := HBoxContainer.new()
	dsplit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsplit.add_theme_constant_override("separation", 8)
	dvbox.add_child(dsplit)

	list_scroll = ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(142, 0)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsplit.add_child(list_scroll)

	item_list = VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list.add_theme_constant_override("separation", 4)
	list_scroll.add_child(item_list)

	var detail_box := PanelContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.04, 0.05, 0.90), Color(0.42, 0.32, 0.20), 4, 1, 8))
	dsplit.add_child(detail_box)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 6)
	detail_box.add_child(right_vbox)

	detail_title = Label.new()
	detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_title.add_theme_font_size_override("font_size", 14)
	detail_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.46))
	right_vbox.add_child(detail_title)

	detail_body = RichTextLabel.new()
	detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_body.bbcode_enabled = false
	detail_body.add_theme_font_size_override("normal_font_size", 12)
	detail_body.add_theme_color_override("default_color", Color(0.91, 0.87, 0.80))
	right_vbox.add_child(detail_body)

	unlock_diary_btn = Button.new()
	unlock_diary_btn.text = "Unlock with Sock Key"
	unlock_diary_btn.visible = false
	unlock_diary_btn.focus_mode = Control.FOCUS_NONE
	unlock_diary_btn.pressed.connect(func() -> void:
		GameStates.unlock_diary()
		_select_item("locked_diary")
	)
	right_vbox.add_child(unlock_diary_btn)

	# 4. Clue Logged Toast (top-right, beside || button)
	toast_panel = PanelContainer.new()
	toast_panel.anchor_left = 1.0
	toast_panel.anchor_right = 1.0
	toast_panel.offset_left = -360
	toast_panel.offset_right = -62
	toast_panel.offset_top = 12
	toast_panel.offset_bottom = 48
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.15, 0.10, 0.06, 0.94), Color(0.96, 0.74, 0.32), 4, 2, 6))
	add_child(toast_panel)

	toast_label = Label.new()
	toast_label.add_theme_font_size_override("font_size", 13)
	toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.70))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)

	# 5. Diegetic Scream Subtitle Banner (bottom-center, non-blocking)
	scream_banner = PanelContainer.new()
	scream_banner.anchor_left = 0.5
	scream_banner.anchor_right = 0.5
	scream_banner.anchor_top = 1.0
	scream_banner.anchor_bottom = 1.0
	scream_banner.offset_left = -310
	scream_banner.offset_right = 310
	scream_banner.offset_top = -84
	scream_banner.offset_bottom = -28
	scream_banner.visible = false
	scream_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scream_banner.add_theme_stylebox_override("panel", _make_box_style(Color(0.16, 0.04, 0.05, 0.92), Color(0.92, 0.34, 0.32), 5, 2, 8))
	add_child(scream_banner)

	var scream_lbl := Label.new()
	scream_lbl.text = "\"AHHHHHHHHHHH!!\" — A woman's scream echoes from the Dining Car →"
	scream_lbl.add_theme_font_size_override("font_size", 15)
	scream_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.86))
	scream_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scream_banner.add_child(scream_lbl)

	# 5b. Bottom-Center Multi-Target Interaction Picker (clickable + Q/E + Scroll + X)
	interact_panel = PanelContainer.new()
	interact_panel.anchor_left = 0.5
	interact_panel.anchor_right = 0.5
	interact_panel.anchor_top = 1.0
	interact_panel.anchor_bottom = 1.0
	interact_panel.offset_left = -165
	interact_panel.offset_right = 165
	interact_panel.offset_top = -140
	interact_panel.offset_bottom = -16
	interact_panel.visible = false
	interact_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.04, 0.05, 0.90), Color(0.80, 0.60, 0.30, 0.92), 6, 2, 8))
	add_child(interact_panel)

	interact_vbox = VBoxContainer.new()
	interact_vbox.alignment = BoxContainer.ALIGNMENT_END
	interact_vbox.add_theme_constant_override("separation", 4)
	interact_panel.add_child(interact_vbox)

	# 6. Case Closed / Victory Ending Overlay
	ending_backdrop = ColorRect.new()
	ending_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending_backdrop.color = Color(0.02, 0.015, 0.025, 0.88)
	ending_backdrop.visible = false
	add_child(ending_backdrop)

	var ecenter := CenterContainer.new()
	ecenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending_backdrop.add_child(ecenter)

	var epanel := PanelContainer.new()
	epanel.custom_minimum_size = Vector2(660, 360)
	epanel.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.06, 0.06, 0.97), Color(0.92, 0.72, 0.34), 8, 3, 24))
	ecenter.add_child(epanel)

	var evbox := VBoxContainer.new()
	evbox.alignment = BoxContainer.ALIGNMENT_CENTER
	evbox.add_theme_constant_override("separation", 12)
	epanel.add_child(evbox)

	ending_tag_lbl = Label.new()
	ending_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_tag_lbl.add_theme_font_size_override("font_size", 13)
	ending_tag_lbl.add_theme_color_override("font_color", Color(0.86, 0.66, 0.36))
	evbox.add_child(ending_tag_lbl)

	ending_title_lbl = Label.new()
	ending_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_title_lbl.add_theme_font_size_override("font_size", 28)
	ending_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.44))
	evbox.add_child(ending_title_lbl)

	ending_body_lbl = Label.new()
	ending_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_body_lbl.add_theme_font_size_override("font_size", 15)
	ending_body_lbl.add_theme_color_override("font_color", Color(0.94, 0.90, 0.82))
	evbox.add_child(ending_body_lbl)

	ending_count_lbl = Label.new()
	ending_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_count_lbl.add_theme_font_size_override("font_size", 13)
	ending_count_lbl.add_theme_color_override("font_color", Color(0.74, 0.70, 0.62))
	evbox.add_child(ending_count_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	evbox.add_child(btn_row)

	var restart_btn := Button.new()
	restart_btn.text = "Play Again (Hunt Other Endings)"
	restart_btn.pressed.connect(func() -> void:
		ending_backdrop.visible = false
		GameStates.reset_full_run()
		get_tree().reload_current_scene()
	)
	btn_row.add_child(restart_btn)

	var explore_btn := Button.new()
	explore_btn.text = "Keep Exploring Train"
	explore_btn.pressed.connect(func() -> void:
		ending_backdrop.visible = false
		GameStates.deadline_triggered = false
	)
	btn_row.add_child(explore_btn)


func update_menu_labels(pixel_str: String, mood_str: String, cam_str: String, dither_str: String, audio_str: String) -> void:
	if menu_status_labels.has("pixel"):
		(menu_status_labels["pixel"] as Button).text = "[P] Pixel: %s" % pixel_str
	if menu_status_labels.has("mood"):
		(menu_status_labels["mood"] as Button).text = "[L] Sky: %s" % mood_str
	if menu_status_labels.has("cam"):
		(menu_status_labels["cam"] as Button).text = "[V] Cam: %s" % cam_str
	if menu_status_labels.has("dither"):
		(menu_status_labels["dither"] as Button).text = "[F] Dither: %s" % dither_str
	if menu_status_labels.has("audio"):
		(menu_status_labels["audio"] as Button).text = "[M] Rail SFX: %s" % audio_str


func set_dial_period(period: String) -> void:
	if day_dial != null:
		day_dial.period = period
		day_dial.queue_redraw()


func toggle_drawer() -> void:
	drawer_open = not drawer_open
	drawer_panel.visible = drawer_open
	if drawer_open:
		_refresh()
		drawer_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(drawer_panel, "modulate:a", 1.0, 0.14)


func _toggle_menu() -> void:
	menu_open = not menu_open
	menu_panel.visible = menu_open


func _switch_tab(tab_name: String) -> void:
	active_tab = tab_name
	selected_key = ""
	_refresh()


func _show_toast(clue_title: String) -> void:
	toast_label.text = "CLUE: %s" % clue_title
	toast_panel.visible = true
	toast_timer = 3.2


func _show_scream_banner() -> void:
	scream_banner.visible = true
	scream_timer = 4.5


func _show_ending(title: String, body: String, tag: String = "ENDING") -> void:
	Misc.close_active_dialogues()
	ending_tag_lbl.text = tag
	ending_title_lbl.text = title
	ending_body_lbl.text = body
	ending_count_lbl.text = "Endings Discovered This Session: %d / 5" % GameStates.endings_unlocked.size()
	ending_backdrop.visible = true


func _refresh() -> void:
	day_dial.day_num = GameStates.current_day
	day_dial.period = GameStates.time_of_day
	day_dial.queue_redraw()

	var day_str := "D-Day" if GameStates.current_day >= 3 else ("Day %d" % GameStates.current_day)
	day_actions_label.text = "%s · %s   |   Actions: %d/%d" % [
		day_str,
		GameStates.time_of_day,
		GameStates.action_slots_used,
		GameStates.action_slots_max,
	]
	objective_label.text = GameStates.current_objective
	var star := " ★" if GameStates.can_unlock_diary() else ""
	drawer_toggle_btn.text = "Case [Tab] (%d)%s" % [GameStates.inventory.size(), star]

	for c in item_list.get_children():
		c.queue_free()

	tab_evidence_btn.disabled = (active_tab == "evidence")
	tab_suspects_btn.disabled = (active_tab == "suspects")
	tab_log_btn.disabled = (active_tab == "log")

	if active_tab == "log":
		list_scroll.visible = false
		unlock_diary_btn.visible = false
		detail_title.text = "Case Timeline (3 Days to Eadricsburh)"
		var lines: PackedStringArray = []
		for entry in GameStates.case_log:
			lines.append("• " + str(entry))
		detail_body.text = "\n\n".join(lines)
		return

	list_scroll.visible = true
	if active_tab == "evidence":
		if GameStates.inventory.is_empty():
			detail_title.text = "Empty Satchel"
			detail_body.text = "Inspect the corpse, search cabins, and question passengers to collect clues."
			unlock_diary_btn.visible = false
		else:
			var keys := GameStates.inventory.keys()
			if selected_key == "" or not GameStates.inventory.has(selected_key):
				selected_key = str(keys[0])
			for k in keys:
				var entry: Dictionary = GameStates.inventory[k]
				var btn := Button.new()
				btn.text = entry["title"]
				btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				btn.focus_mode = Control.FOCUS_NONE
				btn.add_theme_font_size_override("font_size", 12)
				var captured := str(k)
				btn.pressed.connect(func() -> void: _select_item(captured))
				item_list.add_child(btn)
			_select_item(selected_key)
	else:
		unlock_diary_btn.visible = false
		var keys := GameStates.suspect_notes.keys()
		if selected_key == "" or not GameStates.suspect_notes.has(selected_key):
			selected_key = str(keys[0])
		for k in keys:
			var btn := Button.new()
			btn.text = str(k)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_font_size_override("font_size", 12)
			var captured := str(k)
			btn.pressed.connect(func() -> void: _select_item(captured))
			item_list.add_child(btn)
		_select_item(selected_key)


func _select_item(key: String) -> void:
	selected_key = key
	if active_tab == "evidence" and GameStates.inventory.has(key):
		var entry: Dictionary = GameStates.inventory[key]
		detail_title.text = entry["title"]
		detail_body.text = entry["details"]
		unlock_diary_btn.visible = ((key == "locked_diary" or key == "sock_key") and GameStates.can_unlock_diary())
	elif active_tab == "suspects" and GameStates.suspect_notes.has(key):
		detail_title.text = key
		var lines: PackedStringArray = []
		for note in GameStates.suspect_notes[key]:
			lines.append("• " + str(note))
		detail_body.text = "\n\n".join(lines)
		unlock_diary_btn.visible = false


func _input(event: InputEvent) -> void:
	# Always allow Tab to open/close Case Drawer (even mid-interrogation!)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			toggle_drawer()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_ESCAPE and drawer_open:
			drawer_open = false
			drawer_panel.visible = false
			get_viewport().set_input_as_handled()
			return

	# RimWorld-style auto-hide when clicking outside the drawer or menu
	if event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		if drawer_open:
			var inside_drawer := drawer_panel.get_global_rect().has_point(pos) or drawer_toggle_btn.get_global_rect().has_point(pos)
			if not inside_drawer:
				drawer_open = false
				drawer_panel.visible = false
		if menu_open:
			var inside_menu := menu_panel.get_global_rect().has_point(pos) or menu_btn.get_global_rect().has_point(pos)
			if not inside_menu:
				menu_open = false
				menu_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and not GameStates.scene_on_going:
			_toggle_menu()
			get_viewport().set_input_as_handled()


func _refresh_interact_picker() -> void:
	if interact_panel == null or interact_vbox == null:
		return
	for c in interact_vbox.get_children():
		c.queue_free()

	if GameStates.scene_on_going:
		interact_panel.visible = false
		return

	var targets := GameStates.get_valid_interactables()
	if targets.is_empty():
		interact_panel.visible = false
		return

	interact_panel.visible = true
	var sel_idx := GameStates.selected_interactable_idx
	for i in range(targets.size()):
		var item = targets[i]
		var lbl_text: String = item.get_display_label() if item.has_method("get_display_label") else item.name
		var is_sel := (i == sel_idx)
		var btn := Button.new()
		btn.text = ("▸ [X] " + lbl_text) if is_sel else ("    " + lbl_text)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 13)
		if is_sel:
			btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.22, 0.14, 0.09, 0.96), Color(0.98, 0.80, 0.40), 4, 2, 6))
			btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
		else:
			btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.08, 0.06, 0.07, 0.78), Color(0.42, 0.34, 0.24, 0.7), 4, 1, 5))
			btn.add_theme_color_override("font_color", Color(0.78, 0.74, 0.68))
		var captured_item = item
		btn.pressed.connect(func() -> void: GameStates.trigger_interactable(captured_item))
		interact_vbox.add_child(btn)

	# Auto-size panel height snugly to its items (no top header label)
	interact_panel.offset_top = -(targets.size() * 36 + 22)


func _process(delta: float) -> void:
	# Keep Case [Tab] button ALWAYS available even during dialogue!
	drawer_toggle_btn.visible = true
	objective_label.visible = not GameStates.scene_on_going
	if interact_panel != null and GameStates.scene_on_going and interact_panel.visible:
		interact_panel.visible = false

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false
	if scream_timer > 0.0:
		scream_timer -= delta
		if scream_timer <= 0.0:
			scream_banner.visible = false

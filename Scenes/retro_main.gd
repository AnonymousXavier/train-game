extends Control

## Retro Pixel-3D Wrapper for 3 Days to Die
## Renders World (world.res) inside a crisp SubViewport with warm brass cutaway
## lighting, scrolling countryside, and procedural rail audio, while keeping
## Dual-Portrait Dialogue Balloons and the Minimalist RimWorld-style HUD razor-sharp.

const TRAIN_BACKDROP_SCRIPT := preload("res://Scenes/Components/train_backdrop.gd")
const NOTEBOOK_UI_SCRIPT := preload("res://Scenes/UI/detective_notebook.gd")
const NOIR_DIRECTOR_SCRIPT := preload("res://Scenes/UI/noir_stage_director.gd")
const CARRIAGE_SHELL_SHADER := preload("res://Shaders/vintage_carriage_shell.gdshader")
const FURNITURE_SHADER := preload("res://Shaders/vintage_furniture.gdshader")
const RETRO_CHAR_SHADER := preload("res://Shaders/retro_character.gdshader")

@onready var viewport_container: SubViewportContainer = $ViewportContainer
@onready var sub_viewport: SubViewport = $ViewportContainer/SubViewport
@onready var world: Node3D = $ViewportContainer/SubViewport/World
@onready var crisp_overlay: CanvasLayer = $CrispOverlay

var pixel_scales: Array[int] = [1, 2, 3]
var pixel_scale_idx: int = 0
var dither_enabled: bool = false
var cutaway_camera: bool = true
var active_period: String = "Morning"  # Synced automatically with GameStates.time_of_day ("Morning", "Afternoon", "Evening")
var train_audio_enabled: bool = true
var scream_shake_time: float = 0.0
var scream_shake_strength: float = 0.14

var cam: Camera3D = null
var orig_cam_pos: Vector3 = Vector3.ZERO
var orig_cam_rot: Vector3 = Vector3.ZERO
var orig_cam_fov: float = 75.0
var orig_cam_default_pos: Vector3 = Vector3.ZERO

var env_node: WorldEnvironment = null
var sky_mat_live: ProceduralSkyMaterial = null
var sconce_lights: Array[OmniLight3D] = []
var train_wheels: Array[Node3D] = []
var outdoor_sun: DirectionalLight3D = null
var backdrop: Node3D = null
var notebook_ui: Control = null
var sway_clock: float = 0.0

# Procedural train rail clack-clack audio
var rail_player: AudioStreamPlayer = null
var rail_phase: float = 0.0
var rail_clack_clock: float = 0.0


func _ready() -> void:
	# Keep GameOver UI crisp at native resolution
	var game_over := world.get_node_or_null("GameOver")
	if game_over != null:
		game_over.reparent(crisp_overlay, false)

	# Mount minimalist HUD + RimWorld-style lower-left drawer + top-right || menu
	notebook_ui = NOTEBOOK_UI_SCRIPT.new()
	notebook_ui.name = "DetectiveNotebookUI"
	crisp_overlay.add_child(notebook_ui)
	crisp_overlay.move_child(notebook_ui, 0)
	if notebook_ui.has_signal("visual_action_requested"):
		notebook_ui.connect("visual_action_requested", _on_visual_action)

	# Mount Cinematic Noir Stage Director (fade cuts, gunshot flash, foley SFX)
	var director := NOIR_DIRECTOR_SCRIPT.new()
	director.name = "NoirStageDirector"
	add_child(director)
	SceneInstances.noir_director = director
	if director.has_signal("camera_kick_requested"):
		director.connect("camera_kick_requested", func(strength: float, dur: float) -> void:
			scream_shake_strength = strength
			scream_shake_time = maxf(scream_shake_time, dur)
		)

	# Mount scrolling countryside, rails & night signal lanterns behind the train
	backdrop = TRAIN_BACKDROP_SCRIPT.new()
	backdrop.name = "TrainBackdrop"
	world.add_child(backdrop)

	cam = world.get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		orig_cam_pos = cam.position
		orig_cam_rot = cam.rotation_degrees
		orig_cam_fov = cam.fov
		if "default_position" in cam:
			orig_cam_default_pos = cam.default_position

	env_node = world.get_node_or_null("WorldEnvironment") as WorldEnvironment

	_setup_train_lighting()
	_apply_vintage_train_materials()
	_apply_retro_character_materials()
	_build_train_undercarriage()
	_setup_rail_audio()
	_apply_pixel_settings()
	_apply_camera_framing()
	active_period = GameStates.time_of_day
	_apply_lighting_mood(0.0)
	_update_menu_status()
	GameStates.scream_triggered.connect(func() -> void:
		scream_shake_strength = 0.14
		scream_shake_time = 0.45
	)
	GameStates.time_changed.connect(_on_time_changed)
	GameStates.deadline_reached.connect(_on_deadline_reached)
	GameStates.state_changed.connect(_sync_world_triggers)


func _on_deadline_reached() -> void:
	# Train arrives at Eadricsburh Station — Stylized Crimson Deadline Card → Final Showdown!
	var arrive_fn := func() -> void:
		active_period = "Evening"
		_apply_lighting_mood(1.2)
		_update_menu_status()

	if SceneInstances.noir_director != null and SceneInstances.noir_director.has_method("run_time_transition"):
		await SceneInstances.noir_director.run_time_transition(arrive_fn, 3, "Evening", "Your three days are up.", true)
	else:
		arrive_fn.call()

	Misc.close_active_dialogues()
	GameStates.scene_on_going = true
	DialogueManager.show_dialogue_balloon_scene(Cache.custom_dialogue_balloon_scene, Cache.npc_dialogue_diana, "final_deadline")


func _sync_world_triggers() -> void:
	# Permanently disable the Day 1 Kitchen ambush trigger once you've searched the kitchen!
	if GameStates.has_done("kitchen_cups_search"):
		var trap := world.get_node_or_null("Dialogues/MaidBot Catches You Sneaking")
		if trap != null:
			trap.set("active", false)
			if trap is Area3D:
				(trap as Area3D).monitoring = false
				(trap as Area3D).monitorable = false
			trap.visible = false


func _car_prefix(marker_name: String) -> String:
	var s := marker_name
	while s.length() > 0 and s[s.length() - 1].is_valid_int():
		s = s.substr(0, s.length() - 1)
	return s


func _setup_train_lighting() -> void:
	outdoor_sun = DirectionalLight3D.new()
	outdoor_sun.name = "RetroOutdoorKey"
	outdoor_sun.shadow_enabled = true
	outdoor_sun.rotation_degrees = Vector3(-28.0, 165.0, 0.0)
	world.add_child(outdoor_sun)

	var train_inner := world.get_node_or_null("Train/Train")
	if train_inner == null:
		return

	var existing_light_root := train_inner.get_node_or_null("Light")
	if existing_light_root != null:
		for node in _get_all_descendants(existing_light_root):
			if node is Light3D:
				(node as Light3D).light_color = Color(1.0, 0.78, 0.48)
				(node as Light3D).light_energy = minf((node as Light3D).light_energy, 1.1)

	# Group window markers by car so we mount brass sconces at exact midpoints
	# on the wooden "T" pillars BETWEEN windows (flush on back wall z = -3.76, y = 1.38)!
	var markers_group := train_inner.get_node_or_null("LightsMarkersFront")
	if markers_group == null:
		return

	var by_car: Dictionary = {}
	for child in markers_group.get_children():
		if child is Node3D:
			var pref := _car_prefix(child.name)
			if not by_car.has(pref):
				by_car[pref] = []
			by_car[pref].append((child as Node3D).position.x)

	for pref in by_car.keys():
		var xs: Array = by_car[pref]
		xs.sort()
		for i in range(xs.size() - 1):
			var gap: float = float(xs[i + 1]) - float(xs[i])
			# Only place on adjacent window pillars (spacing ~6.0-7.0 units)
			if gap < 4.5 or gap > 8.5:
				continue
			var pillar_x: float = (float(xs[i]) + float(xs[i + 1])) * 0.5
			var fixture := _build_sconce_fixture()
			fixture.name = "WallSconce_%s_%d" % [pref, i]
			# Mounted higher (y = 1.92) right on the unbroken upper floral frieze strip so
			# NO sconce ever floats in a wide window in any carriage!
			fixture.position = Vector3(pillar_x, 1.92, -3.76)
			train_inner.add_child(fixture)

			var sconce := OmniLight3D.new()
			sconce.light_color = Color(1.0, 0.72, 0.34)
			sconce.light_energy = 1.15
			sconce.omni_range = 10.5
			sconce.omni_attenuation = 1.35
			sconce.shadow_enabled = false
			sconce.position = Vector3(0.0, 0.05, 0.55)
			fixture.add_child(sconce)
			sconce_lights.append(sconce)


func _build_sconce_fixture() -> Node3D:
	var root := Node3D.new()
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.56, 0.24)
	brass_mat.metallic = 0.65
	brass_mat.roughness = 0.35

	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color(1.0, 0.92, 0.72)
	shade_mat.emission_enabled = true
	shade_mat.emission = Color(1.0, 0.78, 0.40)
	shade_mat.emission_energy_multiplier = 2.4

	var plate := MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.14, 0.28, 0.07)
	plate.mesh = pmesh
	plate.material_override = brass_mat
	root.add_child(plate)

	var arm := MeshInstance3D.new()
	var amesh := BoxMesh.new()
	amesh.size = Vector3(0.05, 0.05, 0.16)
	arm.mesh = amesh
	arm.material_override = brass_mat
	arm.position = Vector3(0.0, 0.02, 0.08)
	root.add_child(arm)

	var shade := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.065
	smesh.bottom_radius = 0.135
	smesh.height = 0.22
	smesh.radial_segments = 6
	shade.mesh = smesh
	shade.material_override = shade_mat
	shade.position = Vector3(0.0, 0.14, 0.14)
	root.add_child(shade)
	return root


func _load_pixel_tex(rel_path: String) -> ImageTexture:
	var abs_path := ProjectSettings.globalize_path(rel_path)
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _apply_vintage_train_materials() -> void:
	var train_inner := world.get_node_or_null("Train/Train")
	if train_inner == null:
		return

	var labels_node := train_inner.get_node_or_null("Labels")
	if labels_node != null:
		labels_node.visible = false

	var tex_mahogany := _load_pixel_tex("res://Assets/Textures/Retro/mahogany_wood.png")
	var tex_wallpaper := _load_pixel_tex("res://Assets/Textures/Retro/floral_wallpaper.png")
	var tex_velvet := _load_pixel_tex("res://Assets/Textures/Retro/burgundy_velvet.png")
	var tex_oak := _load_pixel_tex("res://Assets/Textures/Retro/oak_planks.png")
	var tex_crate := _load_pixel_tex("res://Assets/Textures/Retro/storage_crate.png")
	if tex_mahogany == null or tex_wallpaper == null or tex_velvet == null or tex_oak == null:
		return

	var car_wall_tints: Dictionary = {
		"High Class Cargo": [Color(1.05, 0.94, 0.78), Color(0.95, 0.84, 0.78)],
		"Middle Class Cargo": [Color(1.0, 0.96, 0.88), Color(1.0, 0.95, 0.90)],
		"Dinning Room": [Color(0.95, 0.92, 0.84), Color(0.92, 0.85, 0.80)],
		"Lower Class Cargo": [Color(0.76, 0.74, 0.70), Color(0.82, 0.76, 0.68)],
		"Kicthen": [Color(0.78, 0.80, 0.76), Color(0.72, 0.70, 0.68)],
		"Storage Room": [Color(0.60, 0.56, 0.50), Color(0.68, 0.60, 0.52)],
	}
	var walls_node := train_inner.get_node_or_null("Walls")
	if walls_node != null:
		for child in walls_node.get_children():
			if child is MeshInstance3D:
				var mat := ShaderMaterial.new()
				mat.shader = CARRIAGE_SHELL_SHADER
				mat.set_shader_parameter("tex_mahogany", tex_mahogany)
				mat.set_shader_parameter("tex_wallpaper", tex_wallpaper)
				mat.set_shader_parameter("tex_floor", tex_oak)
				mat.set_shader_parameter("tex_carpet", tex_velvet)
				if car_wall_tints.has(child.name):
					var pair: Array = car_wall_tints[child.name]
					mat.set_shader_parameter("wallpaper_tint", pair[0])
					mat.set_shader_parameter("wood_tint", pair[1])
				(child as MeshInstance3D).material_override = mat

	var driver := train_inner.get_node_or_null("Driver Cargo")
	if driver is MeshInstance3D:
		var iron_mat := StandardMaterial3D.new()
		iron_mat.albedo_color = Color(0.14, 0.13, 0.17)
		iron_mat.metallic = 0.45
		iron_mat.roughness = 0.6
		(driver as MeshInstance3D).material_override = iron_mat

	var nav := train_inner.get_node_or_null("NavRegion")
	if nav == null:
		return
	for car in nav.get_children():
		var is_storage := (car.name == "Storage Cargo" or car.name == "Kitchen Cargo")
		var v_tint := Color(1.0, 1.0, 1.0)
		var w_tint := Color(1.0, 1.0, 1.0)
		if car.name == "High Class Cargo":
			v_tint = Color(1.12, 0.88, 0.92)
		elif car.name == "Lower Class Cargo":
			v_tint = Color(0.55, 0.62, 0.78)
			w_tint = Color(0.85, 0.78, 0.68)
		elif car.name == "Dinning Cargo":
			v_tint = Color(0.95, 0.82, 0.80)

		var fmat := ShaderMaterial.new()
		fmat.shader = FURNITURE_SHADER
		fmat.set_shader_parameter("tex_velvet", tex_velvet)
		fmat.set_shader_parameter("tex_wood", tex_crate if is_storage and tex_crate != null else tex_mahogany)
		fmat.set_shader_parameter("velvet_tint", v_tint)
		fmat.set_shader_parameter("wood_tint", w_tint)
		fmat.set_shader_parameter("is_crate_mode", is_storage)

		for piece in car.get_children():
			if piece is MeshInstance3D:
				(piece as MeshInstance3D).material_override = fmat


func _apply_retro_character_materials() -> void:
	# Upgrades Player & all 7 NPC palette-atlas models with cohesive pixel-art vintage
	# cloth grain, stepped 3-band retro shading, and comic-ink silhouette rims!
	var grain_tex := _load_pixel_tex("res://Assets/Textures/Retro/char_cloth_grain.png")
	if grain_tex == null:
		return

	var targets: Array[Node] = []
	var player := world.get_node_or_null("Player")
	if player != null:
		targets.append(player)
	var npcs_root := world.get_node_or_null("NPCs")
	if npcs_root != null:
		for npc in npcs_root.get_children():
			targets.append(npc)

	for root_node in targets:
		for node in _get_all_descendants(root_node):
			if not (node is MeshInstance3D):
				continue
			# Skip helper/active-region marker meshes
			if node.name == "ActiveRegionMarker":
				continue
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s)
				if not (src_mat is BaseMaterial3D):
					continue
				var bm := src_mat as BaseMaterial3D
				# Preserve intentionally invisible helper sub-surfaces on rigged detective
				if bm.resource_name.to_lower() == "invisible" or bm.albedo_color.a < 0.05:
					continue
				var smat := ShaderMaterial.new()
				smat.shader = RETRO_CHAR_SHADER
				smat.set_shader_parameter("grain_tex", grain_tex)
				smat.set_shader_parameter("base_color", bm.albedo_color)
				if bm.albedo_texture != null:
					smat.set_shader_parameter("has_albedo_tex", true)
					smat.set_shader_parameter("albedo_tex", bm.albedo_texture)
				else:
					smat.set_shader_parameter("has_albedo_tex", false)
				mi.set_surface_override_material(s, smat)


func _build_train_undercarriage() -> void:
	# Spawns chunky Victorian dark-iron wheel bogies, spinning spoked steel wheels,
	# axles, and a dark-burgundy underframe skirt beam underneath EVERY carriage
	# in WORLD space (matching TrainBackdrop 1:1 regardless of Train's 0.75 scale!).
	var train_root := world.get_node_or_null("Train") as Node3D
	var train_inner := world.get_node_or_null("Train/Train") as Node3D
	if train_root == null or train_inner == null:
		return
	var walls_node := train_inner.get_node_or_null("Walls")
	if walls_node == null:
		return

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.11, 0.14)
	iron_mat.metallic = 0.55
	iron_mat.roughness = 0.55

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.30, 0.32, 0.38)
	steel_mat.metallic = 0.72
	steel_mat.roughness = 0.38

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.56, 0.24)
	brass_mat.metallic = 0.70
	brass_mat.roughness = 0.35

	var skirt_mat := StandardMaterial3D.new()
	skirt_mat.albedo_color = Color(0.18, 0.06, 0.08)
	skirt_mat.roughness = 0.72

	var under_root := Node3D.new()
	under_root.name = "TrainUndercarriage"
	world.add_child(under_root)

	# World-space geometry matching TrainBackdrop rails at Z_FRONT = +3.35, Z_BACK = -2.25, RAIL_TOP_Y = -3.42
	const Z_FRONT_RAIL := 3.35
	const Z_BACK_RAIL := -2.25
	const TRACK_GAUGE := Z_FRONT_RAIL - Z_BACK_RAIL  # 5.60 world units
	const WHEEL_RADIUS := 0.46
	const WHEEL_CENTER_Y := -2.96  # bottom = -2.96 - 0.46 = -3.42 (exact rail-top contact!)

	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = WHEEL_RADIUS
	wheel_mesh.bottom_radius = WHEEL_RADIUS
	wheel_mesh.height = 0.20
	wheel_mesh.radial_segments = 16

	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = WHEEL_RADIUS + 0.06
	rim_mesh.bottom_radius = WHEEL_RADIUS + 0.06
	rim_mesh.height = 0.07
	rim_mesh.radial_segments = 16

	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.78, 0.09, 0.24)

	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.14
	hub_mesh.bottom_radius = 0.14
	hub_mesh.height = 0.36
	hub_mesh.radial_segments = 10

	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(3.35, 0.24, 0.22)

	var spring_mesh := BoxMesh.new()
	spring_mesh.size = Vector3(0.86, 0.42, 0.28)

	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.075
	axle_mesh.bottom_radius = 0.075
	axle_mesh.height = TRACK_GAUGE
	axle_mesh.radial_segments = 8

	var base_xf: Transform3D = train_root.transform * train_inner.transform

	for car in walls_node.get_children():
		if not (car is MeshInstance3D):
			continue
		var mi := car as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf: Transform3D = base_xf * mi.transform
		var aabb := mi.get_aabb()
		var lo_x := 1e9
		var hi_x := -1e9
		for corner_idx in range(8):
			var wp: Vector3 = xf * aabb.get_endpoint(corner_idx)
			lo_x = minf(lo_x, wp.x)
			hi_x = maxf(hi_x, wp.x)
		var car_len := hi_x - lo_x
		if car_len < 4.0:
			continue
		var mid_x := (lo_x + hi_x) * 0.5

		# Dark burgundy-iron underframe chassis skirt flush along the front cutaway floor lip (Y=-2.23, Z=+4.14)
		var skirt := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(car_len - 0.12, 0.18, 0.36)
		skirt.mesh = sm
		skirt.material_override = skirt_mat
		skirt.position = Vector3(mid_x, -2.31, 3.96)
		under_root.add_child(skirt)

		# Two 4-wheel Victorian bogie trucks tucked neatly UNDER the carriage:
		# Front wheelset rides squarely on the visible front rail (Z = +3.35),
		# Back wheelset rides on the inner rear rail (Z = -2.25), linked by steel axles!
		for bogie_x in [lo_x + 3.25, hi_x - 3.25]:
			var bogie := Node3D.new()
			bogie.position = Vector3(bogie_x, WHEEL_CENTER_Y, Z_FRONT_RAIL)
			under_root.add_child(bogie)

			var frame := MeshInstance3D.new()
			frame.mesh = frame_mesh
			frame.material_override = iron_mat
			frame.position = Vector3(0.0, 0.18, 0.12)
			bogie.add_child(frame)

			var spring := MeshInstance3D.new()
			spring.mesh = spring_mesh
			spring.material_override = iron_mat
			spring.position = Vector3(0.0, 0.08, 0.16)
			bogie.add_child(spring)

			for wx in [-1.05, 1.05]:
				var axle := MeshInstance3D.new()
				axle.mesh = axle_mesh
				axle.material_override = iron_mat
				axle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				axle.position = Vector3(wx, 0.0, -TRACK_GAUGE * 0.5)
				bogie.add_child(axle)

				for wz in [0.0, -TRACK_GAUGE]:
					var w_pivot := Node3D.new()
					w_pivot.position = Vector3(wx, 0.0, wz)
					bogie.add_child(w_pivot)

					var disc := MeshInstance3D.new()
					disc.mesh = wheel_mesh
					disc.material_override = iron_mat
					disc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					w_pivot.add_child(disc)

					var flange := MeshInstance3D.new()
					flange.mesh = rim_mesh
					flange.material_override = steel_mat
					flange.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					flange.position = Vector3(0.0, 0.0, -0.09 if wz == 0.0 else 0.09)
					w_pivot.add_child(flange)

					for sp_ang in [0.0, 90.0]:
						var spoke := MeshInstance3D.new()
						spoke.mesh = spoke_mesh
						spoke.material_override = steel_mat
						spoke.rotation_degrees = Vector3(0.0, 0.0, sp_ang)
						w_pivot.add_child(spoke)

					var hub := MeshInstance3D.new()
					hub.mesh = hub_mesh
					hub.material_override = brass_mat
					hub.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					w_pivot.add_child(hub)

					train_wheels.append(w_pivot)


func _setup_rail_audio() -> void:
	rail_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 16000.0
	gen.buffer_length = 0.25
	rail_player.stream = gen
	rail_player.volume_db = -18.0
	add_child(rail_player)
	rail_player.play()


func _pump_rail_audio() -> void:
	if rail_player == null or not train_audio_enabled:
		return
	var pb := rail_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var mix_rate := 16000.0
	var avail := pb.get_frames_available()
	if avail <= 0:
		return
	var cycle_len := 1.15
	for _i in range(avail):
		rail_clack_clock = fmod(rail_clack_clock + (1.0 / mix_rate), cycle_len)
		rail_phase += 1.0 / mix_rate
		var rumble := sin(rail_phase * TAU * 46.0) * 0.08 + sin(rail_phase * TAU * 73.0) * 0.05
		var clack := 0.0
		for beat_t: float in [0.05, 0.21, 0.50, 0.66]:
			var dt: float = rail_clack_clock - beat_t
			if dt >= 0.0 and dt < 0.045:
				var env := exp(-dt * 75.0)
				clack += (sin(dt * TAU * 155.0) * 0.45 + randf_range(-0.35, 0.35)) * env
		var s := clampf((rumble + clack * 0.65) * 0.55, -0.8, 0.8)
		pb.push_frame(Vector2(s, s))


func _get_all_descendants(root_node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in root_node.get_children():
		out.append(c)
		out.append_array(_get_all_descendants(c))
	return out


func _on_time_changed(day: int, period: String, caption: String) -> void:
	var apply_fn := func() -> void:
		active_period = period
		_apply_lighting_mood(1.65)
		_update_menu_status()

	if SceneInstances.noir_director != null and SceneInstances.noir_director.has_method("run_time_transition"):
		SceneInstances.noir_director.run_time_transition(apply_fn, day, period, caption, false)
	else:
		apply_fn.call()


func _apply_pixel_settings() -> void:
	var shrink := pixel_scales[pixel_scale_idx]
	viewport_container.stretch_shrink = shrink
	var mat := viewport_container.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("enable_dither", dither_enabled)
		match active_period:
			"Evening":
				mat.set_shader_parameter("color_steps", 22.0)
				mat.set_shader_parameter("warm_tint", 0.14)
				mat.set_shader_parameter("vignette_strength", 0.42)
			"Afternoon":
				mat.set_shader_parameter("color_steps", 26.0)
				mat.set_shader_parameter("warm_tint", 0.28)
				mat.set_shader_parameter("vignette_strength", 0.34)
			_:
				mat.set_shader_parameter("color_steps", 28.0)
				mat.set_shader_parameter("warm_tint", 0.20)
				mat.set_shader_parameter("vignette_strength", 0.26)


func _apply_camera_framing() -> void:
	if cam == null:
		return
	# Hide old black letterbox Sprite3D bars in Cutaway mode so the bright sky & clouds
	# show cleanly above the dark charcoal train roof (just like the reference image!)
	var overlays := world.get_node_or_null("Camera Overlays")
	if overlays != null:
		overlays.visible = not cutaway_camera

	if cutaway_camera:
		cam.fov = 38.0
		cam.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
		var cutaway_offset := Vector3(orig_cam_default_pos.x, 1.05, 14.8)
		cam.position.y = cutaway_offset.y
		cam.position.z = cutaway_offset.z
		if "default_position" in cam:
			cam.default_position = cutaway_offset
	else:
		cam.fov = orig_cam_fov
		cam.rotation_degrees = orig_cam_rot
		cam.position.y = orig_cam_pos.y
		cam.position.z = orig_cam_pos.z
		if "default_position" in cam:
			cam.default_position = orig_cam_default_pos

	if cam.has_method("get_compute_camera_half_width") and "half_camera_width" in cam:
		cam.half_camera_width = cam.get_compute_camera_half_width()


func _apply_lighting_mood(duration: float = 0.0) -> void:
	var sky_top: Color
	var sky_hor: Color
	var grd_bot: Color
	var grd_hor: Color
	var amb_col: Color
	var amb_e: float
	var exp_val: float
	var sun_rot: Vector3
	var sun_col: Color
	var sun_e: float

	match active_period:
		"Evening":
			sky_top = Color(0.04, 0.06, 0.14)
			sky_hor = Color(0.11, 0.15, 0.26)
			grd_bot = Color(0.03, 0.04, 0.08)
			grd_hor = Color(0.08, 0.10, 0.18)
			amb_col = Color(0.24, 0.30, 0.48)
			amb_e = 0.40
			exp_val = 1.02
			sun_rot = Vector3(-34.0, 165.0, 0.0)
			sun_col = Color(0.52, 0.68, 1.0)
			sun_e = 0.38
		"Afternoon":
			sky_top = Color(0.28, 0.32, 0.50)
			sky_hor = Color(0.92, 0.62, 0.38)
			grd_bot = Color(0.24, 0.18, 0.12)
			grd_hor = Color(0.68, 0.46, 0.32)
			amb_col = Color(0.86, 0.58, 0.38)
			amb_e = 0.38
			exp_val = 0.90
			sun_rot = Vector3(-16.0, 148.0, 0.0)
			sun_col = Color(1.0, 0.72, 0.44)
			sun_e = 0.68
		_:
			sky_top = Color(0.48, 0.70, 0.95)
			sky_hor = Color(0.86, 0.92, 0.98)
			grd_bot = Color(0.46, 0.58, 0.36)
			grd_hor = Color(0.76, 0.84, 0.78)
			amb_col = Color(0.84, 0.76, 0.64)
			amb_e = 0.42
			exp_val = 0.90
			sun_rot = Vector3(-28.0, 165.0, 0.0)
			sun_col = Color(0.95, 0.96, 1.0)
			sun_e = 0.58

	if env_node != null and env_node.environment != null:
		if sky_mat_live == null:
			var env := env_node.environment.duplicate() as Environment
			env.volumetric_fog_enabled = false
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			sky_mat_live = ProceduralSkyMaterial.new()
			var sky := Sky.new()
			sky.sky_material = sky_mat_live
			env.sky = sky
			env_node.environment = env

		var env_cur := env_node.environment
		if duration <= 0.01:
			sky_mat_live.sky_top_color = sky_top
			sky_mat_live.sky_horizon_color = sky_hor
			sky_mat_live.ground_bottom_color = grd_bot
			sky_mat_live.ground_horizon_color = grd_hor
			env_cur.ambient_light_color = amb_col
			env_cur.ambient_light_energy = amb_e
			env_cur.tonemap_exposure = exp_val
		else:
			var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(sky_mat_live, "sky_top_color", sky_top, duration)
			tw.tween_property(sky_mat_live, "sky_horizon_color", sky_hor, duration)
			tw.tween_property(sky_mat_live, "ground_bottom_color", grd_bot, duration)
			tw.tween_property(sky_mat_live, "ground_horizon_color", grd_hor, duration)
			tw.tween_property(env_cur, "ambient_light_color", amb_col, duration)
			tw.tween_property(env_cur, "ambient_light_energy", amb_e, duration)
			tw.tween_property(env_cur, "tonemap_exposure", exp_val, duration)

	if outdoor_sun != null:
		if duration <= 0.01:
			outdoor_sun.rotation_degrees = sun_rot
			outdoor_sun.light_color = sun_col
			outdoor_sun.light_energy = sun_e
		else:
			var stw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			stw.tween_property(outdoor_sun, "rotation_degrees", sun_rot, duration)
			stw.tween_property(outdoor_sun, "light_color", sun_col, duration)
			stw.tween_property(outdoor_sun, "light_energy", sun_e, duration)

	var sconce_e := _base_sconce_energy()
	for sconce in sconce_lights:
		sconce.light_energy = sconce_e

	if backdrop != null and backdrop.has_method("set_time_of_day"):
		backdrop.set_time_of_day(active_period, duration)
	if notebook_ui != null and notebook_ui.has_method("set_dial_period"):
		notebook_ui.set_dial_period(active_period)

	_apply_pixel_settings()


func _base_sconce_energy() -> float:
	match active_period:
		"Evening":
			return 2.05
		"Afternoon":
			return 1.50
		_:
			return 1.15


func _update_menu_status() -> void:
	if notebook_ui == null or not notebook_ui.has_method("update_menu_labels"):
		return
	var shrink := pixel_scales[pixel_scale_idx]
	var scale_str := "OFF" if shrink == 1 else "%dx" % shrink
	var mood_str := active_period
	var cam_str := "Cutaway" if cutaway_camera else "Original"
	var dither_str := "ON" if dither_enabled else "OFF"
	var audio_str := "ON" if train_audio_enabled else "MUTE"
	notebook_ui.update_menu_labels(scale_str, mood_str, cam_str, dither_str, audio_str)


func _on_visual_action(action_name: String) -> void:
	match action_name:
		"pixel":
			pixel_scale_idx = (pixel_scale_idx + 1) % pixel_scales.size()
			_apply_pixel_settings()
		"mood":
			# Cycle Morning -> Afternoon -> Evening manually for preview
			match active_period:
				"Morning":
					active_period = "Afternoon"
				"Afternoon":
					active_period = "Evening"
				_:
					active_period = "Morning"
			_apply_lighting_mood(1.25)
		"cam":
			cutaway_camera = not cutaway_camera
			_apply_camera_framing()
		"dither":
			dither_enabled = not dither_enabled
			_apply_pixel_settings()
		"audio":
			train_audio_enabled = not train_audio_enabled
	_update_menu_status()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	match ke.keycode:
		KEY_P:
			_on_visual_action("pixel")
		KEY_L:
			_on_visual_action("mood")
		KEY_V:
			_on_visual_action("cam")
		KEY_F:
			_on_visual_action("dither")
		KEY_M:
			_on_visual_action("audio")


func _process(delta: float) -> void:
	sway_clock += delta
	_pump_rail_audio()

	if cam != null and cutaway_camera:
		var base_y := 1.05
		var shake_y := 0.0
		if scream_shake_time > 0.0:
			scream_shake_time = maxf(0.0, scream_shake_time - delta)
			shake_y = randf_range(-scream_shake_strength, scream_shake_strength) * minf(1.0, scream_shake_time / 0.3)
		cam.position.y = base_y + sin(sway_clock * 6.5) * 0.012 + sin(sway_clock * 14.0) * 0.004 + shake_y

	var base_e := _base_sconce_energy()
	for i in range(sconce_lights.size()):
		var flicker := sin(sway_clock * 5.2 + float(i) * 1.7) * 0.08
		sconce_lights[i].light_energy = base_e + flicker

	# Spin all vintage train wheels smoothly in sync with the scrolling tracks!
	var spin_step := -delta * 10.5
	for w in train_wheels:
		w.rotate_z(spin_step)

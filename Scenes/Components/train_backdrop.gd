extends Node3D
class_name TrainBackdrop

## Procedural parallax countryside, telegraph poles, railway ballast/rails,
## clouds, night signal lanterns, AND live 3D rising/setting Sun & Moon orbs!

var scroll_speed: float = 18.0
var is_night: bool = false

var span_width: float = 220.0
var half_span: float = 110.0

var pole_nodes: Array[Node3D] = []
var near_hills: Array[Node3D] = []
var far_hills: Array[Node3D] = []
var cloud_nodes: Array[Node3D] = []
var tie_nodes: Array[Node3D] = []
var night_lamps: Array[OmniLight3D] = []

# Live 3D Celestial Bodies (arc smoothly across the sky on Time-of-Day shifts!)
var celestial_root: Node3D
var sun_orb: MeshInstance3D
var sun_halo: MeshInstance3D
var moon_orb: MeshInstance3D
var mat_sun: StandardMaterial3D
var mat_sun_halo: StandardMaterial3D
var mat_moon: StandardMaterial3D

var mat_near_hill: StandardMaterial3D
var mat_far_hill: StandardMaterial3D
var mat_tree: StandardMaterial3D
var mat_pole: StandardMaterial3D
var mat_cloud: StandardMaterial3D
var mat_tie: StandardMaterial3D
var mat_rail: StandardMaterial3D
var mat_ballast: StandardMaterial3D
var mat_ground: StandardMaterial3D
var mat_lamp_bulb: StandardMaterial3D


func _ready() -> void:
	_build_materials()
	_build_ground_and_rails()
	_build_hills()
	_build_poles_and_trees()
	_build_clouds()
	_build_celestials()
	set_time_of_day("Morning", 0.0)


func _make_mat(col: Color, rough: float = 0.95, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _build_materials() -> void:
	mat_ground = _make_mat(Color(0.56, 0.68, 0.42), 1.0, true)
	mat_ballast = _make_mat(Color(0.24, 0.22, 0.20), 1.0, true)
	mat_near_hill = _make_mat(Color(0.46, 0.64, 0.44), 1.0, true)
	mat_far_hill = _make_mat(Color(0.66, 0.78, 0.84), 1.0, true)
	mat_tree = _make_mat(Color(0.26, 0.46, 0.28), 1.0, true)
	mat_pole = _make_mat(Color(0.32, 0.23, 0.16), 1.0, true)
	mat_cloud = _make_mat(Color(0.98, 0.99, 1.0), 1.0, true)
	mat_tie = _make_mat(Color(0.26, 0.18, 0.12))
	mat_rail = _make_mat(Color(0.60, 0.62, 0.68), 0.38)
	mat_rail.metallic = 0.35
	mat_lamp_bulb = _make_mat(Color(1.0, 0.80, 0.40), 0.2, true)
	mat_lamp_bulb.emission_enabled = true
	mat_lamp_bulb.emission = Color(1.0, 0.72, 0.30)
	mat_lamp_bulb.emission_energy_multiplier = 2.5

	mat_sun = _make_mat(Color(1.0, 0.95, 0.72), 1.0, true)
	mat_sun_halo = _make_mat(Color(1.0, 0.82, 0.42, 0.32), 1.0, true)
	mat_sun_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_moon = _make_mat(Color(0.95, 0.94, 0.84), 1.0, true)


func _build_ground_and_rails() -> void:
	# Countryside meadow stretching behind & under the train (world Y = -3.90)
	var ground := MeshInstance3D.new()
	var gmesh := PlaneMesh.new()
	gmesh.size = Vector2(280.0, 100.0)
	ground.mesh = gmesh
	ground.material_override = mat_ground
	ground.position = Vector3(0.0, -3.90, -20.0)
	add_child(ground)

	# Dark gravel railway ballast bed tucked directly underneath the train (centered at Z = +0.55)
	var ballast := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(240.0, 0.20, 7.6)
	ballast.mesh = bmesh
	ballast.material_override = mat_ballast
	ballast.position = Vector3(0.0, -3.78, 0.55)
	add_child(ballast)

	# Steel rails aligned 1:1 in world space under front wheels (Z = +3.35) & inner back wheels (Z = -2.25)
	# Rail center Y = -3.49, height = 0.14 -> rail top surface at Y = -3.42 (exact wheel contact!)
	for rz in [-2.25, 3.35]:
		var rail := MeshInstance3D.new()
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(240.0, 0.14, 0.16)
		rail.mesh = rmesh
		rail.material_override = mat_rail
		rail.position = Vector3(0.0, -3.49, rz)
		add_child(rail)

	# Scrolling wooden railway ties flush beneath both steel rails (top Y = -3.56)
	var tie_mesh := BoxMesh.new()
	tie_mesh.size = Vector3(0.36, 0.12, 6.6)
	for i in range(64):
		var tie := MeshInstance3D.new()
		tie.mesh = tie_mesh
		tie.material_override = mat_tie
		tie.position = Vector3(-half_span + float(i) * (span_width / 64.0), -3.62, 0.55)
		add_child(tie)
		tie_nodes.append(tie)


func _build_hills() -> void:
	for i in range(14):
		var h := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radial_segments = 10
		m.rings = 5
		m.radius = 10.0 + float((i * 7) % 6)
		m.height = 9.0 + float((i * 5) % 5)
		h.mesh = m
		h.material_override = mat_near_hill
		h.scale = Vector3(1.6, 0.55, 0.45)
		h.position = Vector3(-half_span + float(i) * (span_width / 14.0), -4.1, -19.5 - float(i % 2) * 2.5)
		add_child(h)
		near_hills.append(h)

	for i in range(10):
		var h := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radial_segments = 10
		m.rings = 5
		m.radius = 18.0 + float((i * 11) % 8)
		m.height = 14.0 + float((i * 3) % 7)
		h.mesh = m
		h.material_override = mat_far_hill
		h.scale = Vector3(1.8, 0.6, 0.4)
		h.position = Vector3(-half_span + float(i) * (span_width / 10.0), -3.5, -34.0)
		add_child(h)
		far_hills.append(h)


func _build_poles_and_trees() -> void:
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.22, 8.5, 0.22)
	var cross_mesh := BoxMesh.new()
	cross_mesh.size = Vector3(0.18, 0.16, 1.5)
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.24
	bulb_mesh.height = 0.48
	var tree_mesh := CylinderMesh.new()
	tree_mesh.top_radius = 0.1
	tree_mesh.bottom_radius = 1.6
	tree_mesh.height = 5.2
	tree_mesh.radial_segments = 6

	for i in range(14):
		var holder := Node3D.new()
		holder.position = Vector3(-half_span + float(i) * (span_width / 14.0), -3.9, -10.5)

		if i % 2 == 0:
			var pole := MeshInstance3D.new()
			pole.mesh = pole_mesh
			pole.material_override = mat_pole
			pole.position = Vector3(0.0, 4.2, 0.0)
			holder.add_child(pole)

			var cross := MeshInstance3D.new()
			cross.mesh = cross_mesh
			cross.material_override = mat_pole
			cross.position = Vector3(0.0, 7.6, 0.0)
			holder.add_child(cross)

			if i % 4 == 0:
				var bulb := MeshInstance3D.new()
				bulb.name = "SignalBulb"
				bulb.mesh = bulb_mesh
				bulb.material_override = mat_lamp_bulb
				bulb.position = Vector3(0.0, 6.2, 0.5)
				holder.add_child(bulb)

				var lamp := OmniLight3D.new()
				lamp.light_color = Color(1.0, 0.72, 0.32)
				lamp.light_energy = 0.0
				lamp.omni_range = 14.0
				lamp.position = Vector3(0.0, 6.0, 1.2)
				holder.add_child(lamp)
				night_lamps.append(lamp)
		else:
			var tree := MeshInstance3D.new()
			tree.mesh = tree_mesh
			tree.material_override = mat_tree
			tree.position = Vector3(0.0, 2.8, -1.8)
			var sc := 0.85 + float((i * 3) % 5) * 0.14
			tree.scale = Vector3(sc, sc, sc)
			holder.add_child(tree)

		add_child(holder)
		pole_nodes.append(holder)


func _build_clouds() -> void:
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(9.0, 1.6, 2.2)
	for i in range(10):
		var c := MeshInstance3D.new()
		c.mesh = cmesh
		c.material_override = mat_cloud
		c.position = Vector3(
			-half_span + float(i) * (span_width / 10.0),
			6.5 + float((i * 5) % 4) * 1.4,
			-28.0 - float(i % 3) * 3.0
		)
		var sx := 0.8 + float((i * 3) % 4) * 0.45
		c.scale = Vector3(sx, 0.9, 1.0)
		add_child(c)
		cloud_nodes.append(c)


func _build_celestials() -> void:
	# Tracks camera X so the rising/setting Sun & Moon always glide visibly through the sky!
	celestial_root = Node3D.new()
	celestial_root.position = Vector3(0.0, 0.0, -37.0)
	add_child(celestial_root)

	sun_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6
	sm.height = 5.2
	sm.radial_segments = 16
	sm.rings = 8
	sun_orb.mesh = sm
	sun_orb.material_override = mat_sun
	celestial_root.add_child(sun_orb)

	sun_halo = MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 4.2
	hm.height = 8.4
	hm.radial_segments = 16
	hm.rings = 8
	sun_halo.mesh = hm
	sun_halo.material_override = mat_sun_halo
	sun_orb.add_child(sun_halo)

	moon_orb = MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 2.1
	mm.height = 4.2
	mm.radial_segments = 16
	mm.rings = 8
	moon_orb.mesh = mm
	moon_orb.material_override = mat_moon
	celestial_root.add_child(moon_orb)


func set_time_of_day(period: String, duration: float = 0.0) -> void:
	is_night = (period == "Evening")
	var c_ground: Color
	var c_ballast: Color
	var c_near: Color
	var c_far: Color
	var c_tree: Color
	var c_pole: Color
	var c_cloud: Color
	var lamp_e: float
	var sun_pos: Vector3
	var sun_col: Color
	var halo_col: Color
	var moon_pos: Vector3

	match period:
		"Evening":
			c_ground = Color(0.05, 0.07, 0.12)
			c_ballast = Color(0.07, 0.07, 0.10)
			c_near = Color(0.07, 0.10, 0.18)
			c_far = Color(0.10, 0.14, 0.26)
			c_tree = Color(0.04, 0.06, 0.11)
			c_pole = Color(0.09, 0.08, 0.12)
			c_cloud = Color(0.15, 0.20, 0.32)
			lamp_e = 4.5
			sun_pos = Vector3(11.0, -9.5, 0.0)      # Sun sets below the horizon
			sun_col = Color(0.95, 0.35, 0.18)
			halo_col = Color(0.95, 0.35, 0.18, 0.0)
			moon_pos = Vector3(3.5, 7.2, 0.0)       # Silver Moon rises high!
		"Afternoon":
			c_ground = Color(0.62, 0.48, 0.28)
			c_ballast = Color(0.26, 0.20, 0.16)
			c_near = Color(0.56, 0.46, 0.30)
			c_far = Color(0.84, 0.62, 0.48)
			c_tree = Color(0.32, 0.30, 0.18)
			c_pole = Color(0.28, 0.18, 0.12)
			c_cloud = Color(1.0, 0.84, 0.62)
			lamp_e = 0.8
			sun_pos = Vector3(7.5, 1.4, 0.0)        # Low fiery Sunset orb right above hills!
			sun_col = Color(1.0, 0.64, 0.28)
			halo_col = Color(1.0, 0.52, 0.22, 0.38)
			moon_pos = Vector3(-11.0, -9.0, 0.0)
		_:
			c_ground = Color(0.58, 0.70, 0.44)
			c_ballast = Color(0.24, 0.22, 0.20)
			c_near = Color(0.46, 0.66, 0.46)
			c_far = Color(0.68, 0.80, 0.86)
			c_tree = Color(0.26, 0.48, 0.29)
			c_pole = Color(0.34, 0.24, 0.16)
			c_cloud = Color(0.98, 0.99, 1.0)
			lamp_e = 0.0
			sun_pos = Vector3(-6.0, 7.8, 0.0)       # Crisp Morning Sun high in the sky!
			sun_col = Color(1.0, 0.96, 0.78)
			halo_col = Color(1.0, 0.92, 0.64, 0.28)
			moon_pos = Vector3(11.0, -9.5, 0.0)

	if duration <= 0.01:
		mat_ground.albedo_color = c_ground
		mat_ballast.albedo_color = c_ballast
		mat_near_hill.albedo_color = c_near
		mat_far_hill.albedo_color = c_far
		mat_tree.albedo_color = c_tree
		mat_pole.albedo_color = c_pole
		mat_cloud.albedo_color = c_cloud
		mat_sun.albedo_color = sun_col
		mat_sun_halo.albedo_color = halo_col
		sun_orb.position = sun_pos
		moon_orb.position = moon_pos
		for lamp in night_lamps:
			lamp.light_energy = lamp_e
		return

	# Smooth cartoon/cinematic twilight timelapse!
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(mat_ground, "albedo_color", c_ground, duration)
	tw.tween_property(mat_ballast, "albedo_color", c_ballast, duration)
	tw.tween_property(mat_near_hill, "albedo_color", c_near, duration)
	tw.tween_property(mat_far_hill, "albedo_color", c_far, duration)
	tw.tween_property(mat_tree, "albedo_color", c_tree, duration)
	tw.tween_property(mat_pole, "albedo_color", c_pole, duration)
	tw.tween_property(mat_cloud, "albedo_color", c_cloud, duration)
	tw.tween_property(mat_sun, "albedo_color", sun_col, duration)
	tw.tween_property(mat_sun_halo, "albedo_color", halo_col, duration)
	tw.tween_property(sun_orb, "position", sun_pos, duration)
	tw.tween_property(moon_orb, "position", moon_pos, duration)
	for lamp in night_lamps:
		tw.tween_property(lamp, "light_energy", lamp_e, duration)


func set_night_mode(night: bool) -> void:
	set_time_of_day("Evening" if night else "Morning", 0.0)


func _scroll_group(nodes: Array[Node3D], speed: float, delta: float) -> void:
	for n in nodes:
		n.position.x -= speed * delta
		if n.position.x < -half_span:
			n.position.x += span_width


func _process(delta: float) -> void:
	_scroll_group(tie_nodes, scroll_speed * 1.4, delta)
	_scroll_group(pole_nodes, scroll_speed, delta)
	_scroll_group(near_hills, scroll_speed * 0.26, delta)
	_scroll_group(far_hills, scroll_speed * 0.10, delta)
	_scroll_group(cloud_nodes, scroll_speed * 0.04, delta)

	# Keep celestial Sun/Moon gently aligned with the camera's X so they stay framed through the windows
	if celestial_root != null and SceneInstances.main_camera != null:
		celestial_root.position.x = SceneInstances.main_camera.global_position.x

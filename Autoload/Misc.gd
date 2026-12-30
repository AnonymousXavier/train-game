extends Node
class_name Misc

static func move_npc_scream_scene(id: Enums.NPCS):
	var target_marker = SceneInstances.npc_target_positions_for_scream_scene[id]
	var npc = SceneInstances.npc_scenes[id]
	if npc.has_method("snap_to"):
		npc.snap_to(target_marker.global_position, SceneInstances.player.global_position)
	else:
		move_npc(id, target_marker.global_position, SceneInstances.player.global_position)


static func noir_stage_npcs(ids: Array, target_type: String = "scream", caption: String = "", sfx: String = "footsteps"):
	var stage_fn := func() -> void:
		var look_pos: Vector3 = SceneInstances.player.global_position if SceneInstances.player != null else Vector3.ZERO
		for raw_id in ids:
			var id: int = int(raw_id)
			if not SceneInstances.npc_scenes.has(id):
				continue
			var npc = SceneInstances.npc_scenes[id]
			var marker: Node3D = null
			if target_type == "storage" and SceneInstances.npc_target_positions_for_caught_player_in_storage_room_scene.has(id):
				marker = SceneInstances.npc_target_positions_for_caught_player_in_storage_room_scene[id]
			elif SceneInstances.npc_target_positions_for_scream_scene.has(id):
				marker = SceneInstances.npc_target_positions_for_scream_scene[id]
			if marker != null and npc.has_method("snap_to"):
				npc.snap_to(marker.global_position, look_pos)

	if SceneInstances.noir_director != null and SceneInstances.noir_director.has_method("run_cut"):
		await SceneInstances.noir_director.run_cut(stage_fn, caption, sfx)
	else:
		stage_fn.call()


static func noir_disperse_npcs(ids: Array, caption: String = ""):
	var disperse_fn := func() -> void:
		for raw_id in ids:
			var id: int = int(raw_id)
			if not SceneInstances.npc_scenes.has(id):
				continue
			var npc = SceneInstances.npc_scenes[id]
			if npc.has_method("snap_to"):
				npc.snap_to(npc.default_position, Vector3.INF)

	if SceneInstances.noir_director != null and SceneInstances.noir_director.has_method("run_cut"):
		await SceneInstances.noir_director.run_cut(disperse_fn, caption, "disperse")
	else:
		disperse_fn.call()


static func noir_gunshot():
	if SceneInstances.noir_director != null and SceneInstances.noir_director.has_method("play_gunshot_flash"):
		await SceneInstances.noir_director.play_gunshot_flash()

static func move_npc(id: Enums.NPCS, target_pos: Vector3, look_at_pos: Vector3):
	var npc = SceneInstances.npc_scenes[id]
	npc.move_to(target_pos)
	npc.target_to_focus_on = look_at_pos
	
static func return_npc_to_default_position(id: Enums.NPCS):
	var npc = SceneInstances.npc_scenes[id]
	move_npc(id, npc.default_position, npc.default_position)

static func tween_look_at_target(node: Node3D, target_position: Vector3, delta: float, axis: Vector3 = Vector3.UP, rotation_speed: float = 7):
	var direction = target_position - node.global_position
	tween_look_at(node, direction, delta, axis, rotation_speed)
	
static func tween_look_at(node: Node3D, direction: Vector3, delta: float,axis: Vector3 = Vector3.UP, rotation_speed: float = 12.0):
	direction.y = 0
	direction = direction.normalized()
	if direction == Vector3.ZERO: return

	var facing_direction = node.global_transform.basis.z.normalized()
	var angle_diff = facing_direction.signed_angle_to(direction, axis)
	var rotation_step = rotation_speed * delta
	angle_diff = clamp(angle_diff, -rotation_step, rotation_step)
	node.rotate(axis, angle_diff)

static func move_caught_player_in_storage_room_scene(id: Enums.NPCS):
	var target_marker = SceneInstances.npc_target_positions_for_caught_player_in_storage_room_scene[id]
	move_npc(id, target_marker.global_position, SceneInstances.player.global_position)
	
static func bark(message: String, npc_id=null):
	var npc
	if npc_id != null:
		npc = SceneInstances.npc_scenes[npc_id]
	else:
		npc = SceneInstances.player
		
	var bark_component: Bark_Component = Cache.bark_system_component_scene.instantiate()

	SceneInstances.bark_components_container.add_child(bark_component)
	bark_component.hint_label.text = message
	bark_component.set_position_above(get_top_of_models_head(npc.model, npc.global_position))
	bark_component.show_bark()
	
	await bark_component.bark_complete
	
static func get_top_of_models_head(model: Node3D, position: Vector3):
	var mesh: MeshInstance3D = model.get_child(0) # All models have a single mesh
	var mesh_height: float = mesh.get_aabb().size.y * model.scale.y * 1.45
	
	return Vector3(0, mesh_height, 0) + position
	
static func reset_npcs_to_default_positions():
	for npc_id in Enums.NPCS.values():
		var npc = SceneInstances.npc_scenes[npc_id] as NPC
		npc.global_position = npc.default_position
	
static func reset_scene_to_last_checkpoint():
	SceneInstances.player.global_position = SceneInstances.player_default_position_marker.global_position
	reset_npcs_to_default_positions()
		
static func close_active_dialogues() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for node in tree.get_nodes_in_group("active_dialogue_balloons"):
		if is_instance_valid(node):
			node.queue_free()
	SceneInstances.current_dialogue_actionable = null


static func kill_player():
	close_active_dialogues()
	GameStates.scene_on_going = true
	if SceneInstances.you_died_control_scene != null:
		SceneInstances.you_died_control_scene.show()

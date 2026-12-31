extends Node

const Story := preload("res://dev/debug_menu/story_state.gd")
const Menu := preload("res://dev/debug_menu/debug_menu.gd")
const Places := preload("res://dev/debug_menu/places.gd")
const BirdView := preload("res://dev/debug_menu/bird_view.gd")
const GAME := "res://game.tscn"
const FAST := 3.0
const FADE := 0.4
const TURN := 14.0
const Rig := preload("res://characters/player/camera_rig.gd")
const Hair := preload("res://characters/player/leaf_hair.gd")
const NOON := 0.125
const CHEST := Vector3.UP * 0.6
const NEAR: Array[float] = [2.2, 3.0, 4.0, 5.5]
const FAR: Array[float] = [9.0, 11.0, 13.0]
const DIRECTIONS := 16
const ON_SCREEN: Dictionary[StringName, String] = {
	&"fly": "Flying (Space up, Ctrl down, Shift fast)", &"no_death": "Can't die", &"stamina": "Endless stamina", &"no_enemies": "No enemies",
	&"clock": "Clock stopped",
}

var cheats: Dictionary[StringName, bool] = {
	&"fly": false, &"no_death": false, &"stamina": false, &"no_enemies": false, &"clock": false, &"info": true, &"bird": false, &"bird_real": false,
}
var fly_speed := 15.0
var game_speed := 1.0
var keep_bag := false
var ready_to_play := true
var game: Node
var player: Player
var menu: Menu
var _scene: PackedScene
var _cover := TextureRect.new()
var _title := Label.new()
var _status := Label.new()
var _status_box := PanelContainer.new()
var _camera: Camera3D
var _bird := BirdView.new()
var _fade: Tween
var _day_part := 180.0
var _boss: Boss
var _wanted_phase := 0
var _shaded := {}


func _ready() -> void:
	var theme: Theme = load("res://menu/menu_theme.tres")
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	_status_box.theme = theme
	_status_box.theme_type_variation = &"MenuPrompt"
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_status_box)
	_status.add_theme_font_size_override(&"font_size", 13)
	_status_box.add_child(_status)
	add_child(_bird)
	menu = Menu.new()
	menu.debug = self
	add_child(menu)
	var top := CanvasLayer.new()
	top.layer = 120
	add_child(top)
	_cover.texture = load("res://ui/travel/island.png")
	_cover.theme = theme
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.add_child(_cover)
	var box := PanelContainer.new()
	box.theme_type_variation = &"MenuPrompt"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_cover.add_child(box)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	start.call_deferred(&"where_am_i", 0)


func start(mission: StringName, step: int, phase := 1) -> void:
	if not ready_to_play:
		return
	ready_to_play = false
	menu.close()
	stop_looking()
	_title.text = "After the story" if mission == &"" else "%s\n%s" % [Missions.get_mission(mission).title, Missions.step_text(mission, step)]
	await _freeze_picture()
	var kept := {}
	if keep_bag and is_instance_valid(player):
		kept = {"inventory": Inventory.save_state(), "equipped": player.save_state()["equipped"]}
	_leave()
	if _scene == null:
		ResourceLoader.load_threaded_request(GAME)
		while ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		_scene = ResourceLoader.load_threaded_get(GAME)
	game = _scene.instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	var story := Story.new(game, mission, step)
	var spot: Array = Places.SPOTS.get("%s/%d" % [mission, step], [])
	var at: Variant = spot[0] if not spot.is_empty() else null
	Save._apply_systems(story.build(kept, at))
	add_child(game)
	move_child(game, 0)
	player = get_tree().get_first_node_in_group(&"player")
	Save._apply_systems(story.build(kept, at))
	(game.get_node(^"PauseMenu/Screen/Main/Buttons/QuitToTitle") as Control).hide()
	player.stats.damaged.connect(_on_player_damaged)
	_day_part = _sky().timer.wait_time
	for i in 5:
		await get_tree().physics_frame
	if story.talk_after != &"":
		Missions.talked_to(story.talk_after)
		await get_tree().physics_frame
	if not spot.is_empty():
		await _stand(spot[0])
		_face(spot[1])
	elif mission != &"where_am_i":
		await _stand_near(_target(mission, story.talk_after))
	player.set_checkpoint(player.global_position)
	var info := Places.BOSSES.filter(func(row: Array) -> bool: return row[2] == mission and row[3] == step)
	if phase > 1 and not info.is_empty():
		_weaken(find_boss(info[0][1]), phase)
	else:
		_wanted_phase = 0
	for cheat in cheats:
		_apply(cheat)
	Engine.time_scale = game_speed
	for i in 5:
		await get_tree().process_frame
	ready_to_play = true
	_fade = create_tween().set_ignore_time_scale()
	_fade.tween_property(_cover, ^"modulate:a", 0.0, FADE)
	_fade.tween_callback(_cover.hide)


func _freeze_picture() -> void:
	if _fade != null:
		_fade.kill()
		_cover.hide()
		_status_box.hide()
		await get_tree().process_frame
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			_cover.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	_cover.modulate.a = 1.0
	_cover.show()
	await get_tree().process_frame
	await get_tree().process_frame


func _leave() -> void:
	player = null
	Engine.time_scale = 1.0
	if is_instance_valid(game):
		game.free()
	for link in Dialogue.choice_made.get_connections():
		Dialogue.choice_made.disconnect(link["callable"])
	Dialogue.hide_dialogue()
	Dialogue.hide_prompt()
	Dialogue.show()
	get_tree().root.disable_3d = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _target(mission: StringName, escorted: StringName) -> Node3D:
	var waypoint := game.get_node(^"Waypoint")
	if escorted != &"":
		return waypoint._npc(escorted)
	return waypoint.find_target(Missions.current_step(mission))


func _stand(at: Vector3) -> void:
	for i in 60:
		player.velocity = Vector3.ZERO
		player.global_position = at + Vector3.UP * 2.0
		await get_tree().physics_frame
		var ground := _ray(at + Vector3.UP * 2.5, at + Vector3.DOWN * 5.0, [player.get_rid()])
		if i > 2 and not ground.is_empty():
			player.global_position = ground["position"] + Vector3.UP * 0.05
			player.settle_camera()
			return
	push_error("Debug menu: no ground at %s" % at)


func _stand_near(target: Node3D) -> void:
	if target == null:
		push_error("Debug menu: nothing to stand near")
		return
	await _stand(target.global_position)
	var middle := target.global_position
	for reach in FAR if target is Enemy else NEAR:
		for i in DIRECTIONS:
			var way := (target.global_basis.z.rotated(Vector3.UP, TAU * i / DIRECTIONS) * Vector3(1, 0, 1)).normalized()
			var at := middle + way * reach
			var ground := _ray(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.5, [player.get_rid()])
			if not ground.is_empty() and ground["normal"].y > 0.8 and _has_room(ground["position"], target) and _has_room(ground["position"] + way + Vector3.UP * 0.3, target):
				player.global_position = ground["position"] + Vector3.UP * 0.05
				player.velocity = Vector3.ZERO
				_face(middle)
				return
	push_error("Debug menu: no free spot near %s" % target.name)


func _has_room(at: Vector3, target: Node3D) -> bool:
	var body := player.find_children("*", "CollisionShape3D", false)[0] as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.transform = Transform3D(body.global_basis, at + Vector3.UP * 0.15 + body.global_position - player.global_position)
	query.exclude = [player.get_rid()]
	query.collision_mask = player.collision_mask
	if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	var skipped: Array[RID] = [player.get_rid()]
	if target is CollisionObject3D:
		skipped.append(target.get_rid())
	return _ray(at + CHEST, target.global_position + CHEST, skipped).is_empty()


func _ray(from: Vector3, to: Vector3, skipped: Array[RID]) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, player.collision_mask, skipped))


func _face(look: Vector3) -> void:
	player.armature.rotation.y = player.yaw_toward(look)
	player.spring_arm_pivot.rotation.y = player.armature.rotation.y
	player.settle_camera()


func busy_reason() -> String:
	if not player.is_alive():
		return "You are dead. Wake up first, or start a mission in Story."
	if menu.paused_before or player.is_talking:
		return "Finish the talk or close the other screen first, or start a mission in Story."
	return ""


func travel(at: Vector3, look: Vector3) -> void:
	ready_to_play = false
	menu.close()
	player.lock_on.release()
	await _stand(at)
	_face(look)
	ready_to_play = true


func set_cheat(cheat: StringName, on: bool) -> void:
	cheats[cheat] = on
	_apply(cheat)


func _apply(cheat: StringName) -> void:
	var on := cheats[cheat]
	match cheat:
		&"fly":
			_fly(on)
		&"no_death":
			if on and player.is_alive():
				player.stats.heal(player.stats.get_stat(StatNames.MAX_HEALTH))
		&"no_enemies":
			var enemies: Node3D = game.get_node(^"Map/Enemies")
			enemies.visible = not on
			enemies.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		&"clock":
			_sky().timer.paused = on
		&"bird":
			_bird.switch(on, game.get_node(^"Map"))
		&"bird_real":
			_bird.real = on


func _fly(on: bool) -> void:
	var machine := player.state_machine
	if on == (machine.process_mode == Node.PROCESS_MODE_DISABLED):
		return
	player.velocity = Vector3.ZERO
	player._camera_query.collision_mask = 0 if on else player.spring_arm.collision_mask
	player._camera_rig._veil_query.collision_mask = 0 if on else Rig.VEIL_LAYER
	if on:
		player.lock_on.release()
		machine.change_state(&"Idle")
	var still := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for part: Node in [machine, player.armature, player.get_node(^"AnimationTree"), player.get_node(^"Moves")]:
		part.process_mode = still
	_still_cloth(on)
	_shade_himself(not on)
	if not on:
		player._rise_from_ground()


func _on_player_damaged(_amount: float) -> void:
	if cheats[&"no_death"] or cheats[&"fly"]:
		player.stats.current_health = player.stats.get_stat(StatNames.MAX_HEALTH)


func _physics_process(_delta: float) -> void:
	if not ready_to_play or get_tree().paused:
		return
	if _wanted_phase > 0:
		_push_phase()
	if cheats[&"stamina"] and player.is_alive():
		player.stats.restore_stamina(player.stats.get_stat(StatNames.MAX_STAMINA))
	if cheats[&"fly"]:
		player.hurtbox.spare(0.2)
		player.velocity = Vector3.ZERO


func _glide(delta: float) -> void:
	var way := _way(player.camera)
	if way.is_zero_approx():
		return
	var floor_y: float = (game.get_node(^"Map/Sea") as Node3D).global_position.y
	var from := player.global_position
	var time := delta / maxf(Engine.time_scale, 0.01)
	var at := from + way * fly_speed * time
	player.global_position = Vector3(at.x, maxf(at.y, floor_y), at.z)
	player.armature.rotation.y = lerp_angle(player.armature.rotation.y, player.spring_arm_pivot.rotation.y, 1.0 - exp(-TURN * time))
	player.reset_physics_interpolation()
	player._camera_rig._was = player.global_position
	player._camera_rig._height += player.global_position.y - from.y


func _shade_himself(on: bool) -> void:
	for part: Variant in _shaded:
		if is_instance_valid(part):
			part.cast_shadow = _shaded[part] as GeometryInstance3D.ShadowCastingSetting
	_shaded.clear()
	if on:
		return
	for part: GeometryInstance3D in player.armature.find_children("*", "GeometryInstance3D", true, false):
		if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_shaded[part] = part.cast_shadow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _still_cloth(on: bool) -> void:
	for part in player.armature.get_node(^"Skeleton3D").get_children():
		if part is Scarf or part is Hair:
			part.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_ALWAYS
		if part is Scarf:
			part._show(Scarf.REST, 0.0)
			part._fresh = true
			for tail in part._tails:
				(tail.material_override as ShaderMaterial).set_shader_parameter(&"loose", 0.0 if on else 1.0 - part._flat)
		elif part is Hair:
			part._eyes.set_shader_parameter(&"gourd_swing", Vector3.ZERO)
			part._eyes.set_shader_parameter(&"blink", 0.0)
			(part._leaves.material_override as ShaderMaterial).set_shader_parameter(&"drag", Vector3.ZERO)
			(part._leaves.material_override as ShaderMaterial).set_shader_parameter(&"still", 1.0 if on else 0.0)


func _way(camera: Camera3D) -> Vector3:
	var push := Input.get_vector(&"left", &"right", &"forward", &"back")
	var lift := Input.get_axis(&"dodge", &"jump")
	var way := camera.global_basis * Vector3(push.x, 0, push.y) + Vector3.UP * lift
	return way.limit_length() * (FAST if Input.is_action_pressed(&"run") else 1.0)


func _process(delta: float) -> void:
	if _camera != null:
		_camera.global_position += _way(_camera) * fly_speed * delta / maxf(Engine.time_scale, 0.01)
	if not ready_to_play:
		return
	if Engine.time_scale == 1.0 and game_speed != 1.0:
		Engine.time_scale = game_speed
	if cheats[&"fly"] and not get_tree().paused and not player.is_talking:
		_glide(delta)
	_write_status()


func _write_status() -> void:
	_status_box.visible = not Dialogue.active and not menu.is_open()
	if not _status_box.visible:
		return
	var lines: Array[String] = ["F1 or Escape: back to the menu" if _camera != null else "F1: test menu"]
	for cheat in ON_SCREEN:
		if cheats[cheat]:
			lines.append(ON_SCREEN[cheat])
	if game_speed != 1.0:
		lines.append("Game speed %d%%" % roundi(game_speed * 100.0))
	if cheats[&"info"]:
		var at := player.global_position
		lines.append("%d FPS   %.1f, %.1f, %.1f" % [Engine.get_frames_per_second(), at.x, at.y, at.z])
		var id := Missions.tracked()
		if id != &"":
			var mission := Missions.get_mission(id)
			lines.append("%s, step %d of %d" % [mission.title, Missions.step_number(id) + 1, mission.steps.size()])
		var foe := _nearest_enemy()
		if foe != null:
			var phase := ", phase %d" % foe.get(&"phase") if &"phase" in foe else ""
			lines.append("%s: %s, %d of %d health%s" % [foe.name, foe.state_machine.current_state.name, ceili(foe.stats.current_health), roundi(foe.stats.get_stat(StatNames.MAX_HEALTH)), phase])
	_status.text = "\n".join(lines)
	_status_box.reset_size()
	_status_box.position = Vector2(16.0, _status_box.get_viewport_rect().size.y - _status_box.size.y - 16.0)


func _nearest_enemy() -> Enemy:
	var best: Enemy = null
	var nearest := 30.0
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_visible_in_tree() or not enemy.is_alive() or enemy.state_machine.current_state == null:
			continue
		var away := enemy.global_position.distance_to(player.global_position)
		if away < nearest:
			nearest = away
			best = enemy
	return best


func find_boss(id: StringName) -> Boss:
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var boss := node as Boss
		if boss != null and boss.enemy_id == id and boss.is_alive() and not boss.is_queued_for_deletion():
			return boss
	return null


func is_in_fight(id: StringName) -> bool:
	var boss := find_boss(id)
	return boss != null and boss.is_fighting() and boss.holds_player()


func set_phase(row: Array, phase: int) -> void:
	if is_in_fight(row[1]) and find_boss(row[1]).get(&"phase") < phase:
		_weaken(find_boss(row[1]), phase)
		menu.close()
	else:
		start(row[2], row[3], phase)


func _weaken(boss: Boss, phase: int) -> void:
	_boss = boss
	_wanted_phase = phase


func _push_phase() -> void:
	if not is_instance_valid(_boss) or not _boss.is_alive() or _boss.get(&"phase") >= _wanted_phase:
		_wanted_phase = 0
		return
	var border: float = _boss.get(&"phase_two_health" if _boss.get(&"phase") == 1 else &"phase_three_health")
	if _boss.stats.current_health >= border and not _boss.is_changing() and not _boss.is_blown():
		_boss.stats.set_current(border - 1.0, _boss.stats.current_stamina)


func beat_boss(id: StringName) -> void:
	menu.close()
	find_boss(id).hurtbox.take_hit(99999.0, player.global_position, true)


func hour() -> float:
	return fposmod(12.0 + (_sky().clock() - NOON) * 24.0, 24.0)


func set_hour(value: float) -> void:
	var sky := _sky()
	var clock := fposmod(NOON + (value - 12.0) / 24.0, 1.0) * 4.0
	sky._set_phase(int(clock))
	sky.timer.start(_day_part * (1.0 - fmod(clock, 1.0)))
	sky.timer.wait_time = _day_part
	sky.snap_light()


func set_speed(value: float) -> void:
	game_speed = value
	Engine.time_scale = value


func _sky() -> Node:
	return game.get_node(^"Map/DayNight")


func look_around() -> void:
	var from := player.camera.global_transform
	menu.close()
	get_tree().paused = true
	_camera = Camera3D.new()
	_camera.fov = player.camera.fov
	_camera.far = player.camera.far
	add_child(_camera)
	_camera.global_transform = from
	_camera.make_current()
	game.get_node(^"Map/Terrain3D").call(&"set_camera", _camera)


func stop_looking() -> void:
	if _camera == null:
		return
	_camera.queue_free()
	_camera = null
	player.camera.make_current()
	game.get_node(^"Map/Terrain3D").call(&"set_camera", player.camera)
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not ready_to_play:
		return
	var key := event as InputEventKey
	var pressed := key.keycode if key != null and key.pressed and not key.echo else KEY_NONE
	if _camera != null:
		if event is InputEventMouseMotion:
			var turn := _camera.rotation - Vector3(event.screen_relative.y, event.screen_relative.x, 0.0) * Player.MOUSE_SENSITIVITY
			_camera.rotation = Vector3(clampf(turn.x, -1.5, 1.5), turn.y, 0.0)
		elif pressed in [KEY_F1, KEY_ESCAPE]:
			stop_looking()
			menu.open()
		get_viewport().set_input_as_handled()
	elif pressed == KEY_F1:
		if menu.is_open():
			menu.close()
		else:
			menu.open()
		get_viewport().set_input_as_handled()
	elif pressed == KEY_ESCAPE and menu.is_open():
		menu.close()
		get_viewport().set_input_as_handled()

extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const NPC_SCENE := preload("res://characters/npcs/npc.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const TalkScene := preload("res://systems/talk/talk_scene.gd")

var _player: Player


func before_each() -> void:
	_floor()
	_player = add_child_autofree(PLAYER_SCENE.instantiate())


func after_each() -> void:
	get_tree().paused = false
	Dialogue.hide_dialogue()
	await wait_process_frames(3)
	assert_false(Dialogue.holds_foes())


func _floor() -> void:
	_block(Vector3(0, -0.5, 0), Vector3(40, 1, 40))


func _block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)


func _villager(title: String, at: Vector3) -> NPC:
	var npc: NPC = NPC_SCENE.instantiate()
	npc.display_name = title
	npc.conversation.assign(["Hello.", "Bye."])
	npc.position = at
	return add_child_autofree(npc)


func _talk(npc: NPC) -> void:
	npc.start_dialogue(_player)
	await wait_physics_frames(16)


func _leave() -> void:
	while Dialogue.active:
		Dialogue._choose(0)
	await wait_process_frames(3)


func test_a_talk_stills_only_the_enemies() -> void:
	var foe: Enemy = add_child_autofree(GAKI.instantiate())
	foe.global_position = Vector3(6, 0, 0)
	var npc := _villager("Hana", Vector3(0, 0, -1.4))
	await wait_physics_frames(5)
	await _talk(npc)
	assert_true(Dialogue.active)
	assert_false(get_tree().paused, "the village goes on")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED)
	var health := _player.stats.current_health
	_player.hurtbox.take_hit(20.0, Vector3.ZERO, true)
	assert_eq(_player.stats.current_health, health, "nothing hurts him in a talk")
	await _leave()
	assert_false(_player.is_talking)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_INHERIT)
	await wait_physics_frames(15)
	_player.hurtbox.take_hit(20.0, Vector3.ZERO, true)
	assert_lt(_player.stats.current_health, health)


func test_a_notice_still_pauses() -> void:
	Dialogue.show_dialogue("Something", ["OK"], "", true)
	assert_true(get_tree().paused)
	assert_false(Dialogue.holds_foes())
	Dialogue.hide_dialogue()
	assert_false(get_tree().paused)


func test_both_faces_show_past_a_post_from_every_side() -> void:
	var npc := _villager("Hana", Vector3.ZERO)
	for turn in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, turn * PI / 2.0 + PI / 4.0)
		_block(way * 1.3 + Vector3.UP, Vector3(0.3, 2.0, 0.3))
	for turn in 4:
		_player.global_position = Vector3.BACK.rotated(Vector3.UP, turn * PI / 2.0) * 1.4 + Vector3.UP * 0.02
		_player.velocity = Vector3.ZERO
		await wait_physics_frames(6)
		await _talk(npc)
		assert_true(is_instance_valid(npc._scene))
		var view: RefCounted = npc._scene.view
		assert_eq(view.hidden, 0, "side %d" % turn)
		await wait_seconds(0.8)
		assert_almost_eq(npc.dialogue_camera.global_position, view.eye.origin, Vector3.ONE * 0.01)
		assert_lt(_player.global_position.distance_to(view.stand), 0.2)
		await _leave()
		await wait_seconds(0.6)
		assert_true(_player.camera.current, "his own camera is back")


func test_he_steps_back_from_someone_too_close() -> void:
	var npc := _villager("Hana", Vector3.ZERO)
	_player.global_position = Vector3(0, 0.02, 0.95)
	await wait_physics_frames(5)
	await _talk(npc)
	await wait_seconds(1.4)
	assert_between(_player.global_position.distance_to(npc.global_position), 1.0, 1.8)
	await _leave()


func _in_sight() -> int:
	var gear := _player.equipment
	var seen := 0
	for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip, gear.waist_left]:
		for mesh: MeshInstance3D in grip.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree() and not mesh.is_queued_for_deletion():
				seen += 1
	return seen


func test_all_he_holds_is_gone_in_a_talk_and_back_after() -> void:
	var npc := _villager("Hana", Vector3(0, 0, -1.4))
	for gear: Array in [[&"sword"], [&"twin_sickles"], [&"katana"], [&"naginata"], [&"sword", &"shield"], [&"rice_ball"], [&"torch", &"tanto"], []]:
		_player.unequip()
		for id: StringName in gear:
			_player.equip(id)
		await wait_physics_frames(5)
		var shown := _in_sight()
		assert_eq(shown > 0, not gear.is_empty(), str(gear))
		var saved := _player.save_state()
		var attack := _player.stats.get_stat(StatNames.ATTACK_POWER)
		await _talk(npc)
		assert_eq(_in_sight(), 0, "%s gone" % [gear])
		assert_eq(_player.save_state()["equipped"], saved["equipped"], "%s still his" % [gear])
		assert_eq(_player.stats.get_stat(StatNames.ATTACK_POWER), attack)
		HandAct.quick(_player, &"give", _player.global_position, 0.0, true)
		await wait_physics_frames(3)
		_player.get_children().filter(func(child: Node) -> bool: return child is HandAct)[0].stop()
		assert_eq(_in_sight(), 0, "an act in the talk does not bring it back")
		await _leave()
		assert_eq(_in_sight(), shown, "%s back" % [gear])
		await wait_seconds(0.7)


func test_he_has_his_weapon_back_when_a_talk_breaks_off() -> void:
	_player.equip(&"sword")
	for way in 4:
		var npc := _villager("Hana", Vector3(0, 0, -1.4))
		_player.global_position = Vector3(0, 0.02, 0)
		await wait_physics_frames(5)
		var shown := _in_sight()
		await _talk(npc)
		assert_eq(_in_sight(), 0)
		match way:
			0:
				Dialogue.hide_dialogue()
				npc.free()
				_player.exit_dialogue()
			1:
				npc._scene.drop()
				_player.exit_dialogue()
			2:
				npc._place_camera()
				await wait_physics_frames(3)
				assert_eq(_in_sight(), 0, "a second view keeps it away")
				await _leave()
			3:
				_player.stats.take_damage(9999.0)
				_player.is_talking = false
		for link in Dialogue.choice_made.get_connections():
			Dialogue.choice_made.disconnect(link["callable"])
		Dialogue.hide_dialogue()
		await wait_physics_frames(3)
		assert_eq(_in_sight(), shown, "way %d" % way)
		if is_instance_valid(npc):
			npc.free()


func test_the_prompt_names_the_one_he_looks_at() -> void:
	var left := _villager("Tetsu", Vector3(-0.6, 0, -1.0))
	var right := _villager("Joen", Vector3(0.6, 0, -1.0))
	var area := _player.get_node(^"InteractionArea")
	await wait_physics_frames(5)
	for one: NPC in [left, right, left]:
		var yaw := _player.yaw_toward(one.global_position)
		_player.spring_arm_pivot.rotation.y = yaw
		_player.armature.rotation.y = yaw
		await wait_process_frames(4)
		assert_eq(area._closest_interactable(), one)
		assert_eq(Dialogue.prompt_label.text, "Press E to talk to %s" % one.display_name)


func test_a_passer_by_turns_only_the_head() -> void:
	var npc := _villager("Hana", Vector3.ZERO)
	npc.notice_player_range = 4.0
	_player.global_position = Vector3(0, 0.02, 2.0)
	await wait_physics_frames(5)
	npc.rotation.y = 0.0
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 60:
		_player.velocity = Vector3(1.5, 0, 0)
		_player.global_position = Vector3(0, 0.02, 2.0).rotated(Vector3.UP, i / 60.0 * PI * 0.6)
		await wait_physics_frames(1)
	assert_almost_eq(npc.rotation.y, 0.0, 0.01)
	_player.velocity = Vector3.ZERO
	await wait_seconds(2.4)
	assert_lt(absf(angle_difference(npc.rotation.y, npc.yaw_to(_player.global_position))), deg_to_rad(52.0), "he stays, so the body turns")


func test_an_old_binding_on_e_keeps_talk_on_t() -> void:
	var before := Settings._config
	Settings._config = ConfigFile.new()
	Settings._config.set_value("bindings", "jump/keys", {"key": KEY_E})
	Settings._apply_bindings()
	assert_eq(ControlsMenu.key_name(&"jump"), "E")
	assert_eq(ControlsMenu.key_name(&"interact"), "T")
	Settings.reset_bindings()
	assert_eq(ControlsMenu.key_name(&"interact"), "E")
	Settings._config = before


func test_no_autosave_in_the_middle_of_a_talk() -> void:
	var autosave: Node = add_child_autofree((load("res://ui/autosave/autosave.tscn") as PackedScene).instantiate())
	await wait_physics_frames(5)
	assert_true(autosave._on_ground())
	_player.is_talking = true
	assert_false(autosave._on_ground())
	_player.is_talking = false


func test_someone_tall_and_the_hero_share_the_picture(start: Vector3 = use_parameters([Vector3(0, 0.05, 3.4), Vector3(3.2, 0.05, 1.0), Vector3(-1.0, 0.05, -3.2)])) -> void:
	var tall := StaticBody3D.new()
	add_child_autofree(tall)
	_block(Vector3(0, 0.9, 1.4), Vector3(3.0, 1.8, 1.0))
	_player.global_position = start
	await wait_physics_frames(20)
	var face := Vector3(0, 4.2, 0.6)
	var view := TalkScene.View.find_big(_player, tall, TalkScene.HERO_HEAD, face, Vector3.BACK, [] as Array[MeshInstance3D])
	assert_eq(view.hidden, 0)
	for head: Vector3 in [face, view.stand + TalkScene.HERO_HEAD]:
		var at: Vector2 = view.place_in(view.eye, view.fov, head)
		assert_between(at.x, 0.12, 0.88)
		assert_between(at.y, 0.44, 0.9, "below the words")
	assert_gt(view.stand.z, 0.5, "before him, not behind")


func test_a_second_press_never_opens_a_second_talk() -> void:
	var first := _villager("Hana", Vector3(-0.6, 0, -1.2))
	var second := _villager("Kenji", Vector3(0.6, 0, -1.2))
	await wait_physics_frames(5)
	var area := _player.get_node(^"InteractionArea")
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	area._unhandled_input(press)
	await wait_physics_frames(3)
	assert_false(Dialogue.active, "between the press and the talk")
	area._unhandled_input(press)
	assert_eq(int(first.is_talking()) + int(second.is_talking()), 1)
	var talks := first if first.is_talking() else second
	var other := second if first.is_talking() else first
	await wait_physics_frames(16)
	assert_eq(Dialogue.speaker_label.text, talks.display_name)
	await _leave()
	assert_false(_player.is_talking)
	assert_false(talks.is_talking())
	await _talk(other)
	assert_eq(Dialogue.speaker_label.text, other.display_name)
	await _leave()
	assert_false(_player.is_talking)


func test_a_talk_cut_short_before_it_starts_frees_the_hero() -> void:
	var npc := _villager("Hana", Vector3(0, 0, -1.2))
	await wait_physics_frames(5)
	npc.start_dialogue(_player)
	assert_true(_player.is_talking)
	npc.state_machine.change_state(&"Idle")
	assert_false(_player.is_talking)
	await _talk(npc)
	assert_true(Dialogue.active, "she can be talked to again")
	await _leave()
	assert_false(_player.is_talking)


func test_the_shop_picture_outlives_the_talk() -> void:
	var npc := _villager("Hana", Vector3(0, 0, -1.4))
	await wait_physics_frames(5)
	await _talk(npc)
	await wait_seconds(0.8)
	var scene: Node = npc._scene
	while Dialogue.active:
		Dialogue._choose(0)
	assert_eq(scene._part, TalkScene.Part.BACK)
	scene.show_speaker()
	npc.dialogue_camera.current = true
	var picture := npc.dialogue_camera.global_transform
	scene._process(0.016)
	assert_eq(npc.dialogue_camera.global_transform, picture)

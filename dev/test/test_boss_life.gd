extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")

var _player: Player


func _fight(scene: PackedScene) -> ArenaBoss:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 2.4)
	_root.add_child(_player)
	var boss: ArenaBoss = await _spawn(scene, Vector3.ZERO)
	boss.rotation.y = PI
	boss.state_machine.change_state(&"Chase")
	return boss


func _keep_up() -> void:
	_player.stats.set_current(_player.stats.get_stat(StatNames.MAX_HEALTH), 100.0)


func test_nobody_stands_frozen_after_a_blow(scene: PackedScene = use_parameters([GOZU, MEZU])) -> void:
	var boss := await _fight(scene)
	var frozen := 0
	var most := 0
	var blows := 0
	var before := &""
	for i in 700:
		await wait_physics_frames(1)
		_keep_up()
		var now := _state(boss)
		blows += 1 if now == &"Attack" and before != &"Attack" else 0
		before = now
		frozen = frozen + 1 if now == &"Attack" and not boss.anim_player.is_playing() else 0
		most = maxi(most, frozen)
	assert_gt(blows, 0, "he attacks")
	assert_lt(most, 4, "never frozen for long")


func test_a_blow_shakes_him_and_his_feet_stay() -> void:
	var boss := await _fight(MEZU)
	var life: SkeletonModifier3D = boss.life
	var skeleton := life.get_skeleton()
	boss.state_machine.change_state(&"Idle")
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	boss.play_anim(&"idle")
	await wait_seconds(1.0)
	var foot := skeleton.find_bone(&"mixamorig_LeftFoot")
	var raw := {}
	var apart := [0.0]
	life.modification_processed.connect(func() -> void: apart[0] = maxf(apart[0], (skeleton.get_bone_global_pose(foot).origin - raw.get(&"at", skeleton.get_bone_global_pose(foot).origin)).length()))
	life._share = 1.0
	for i in 200:
		life._share = 1.0
		raw[&"at"] = skeleton.get_bone_global_pose(foot).origin
		await wait_process_frames(1)
	assert_lt(apart[0], 0.12, "his feet stay where the clip puts them")
	boss.hurtbox.last_hit_from = boss.global_position + Vector3.BACK
	boss.stats.take_damage(20.0)
	var most := 0.0
	for i in 40:
		await wait_process_frames(1)
		most = maxf(most, absf(life._lean.x))
	assert_gt(most, 0.02, "sways back")
	await wait_seconds(2.0)
	assert_lt(absf(life._lean.x), 0.02, "and stands again")


func test_a_single_push_does_not_start_his_legs() -> void:
	var mezu: MezuBoss = await _fight(MEZU)
	mezu.set_physics_process(false)
	mezu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	mezu.play_anim(&"run")
	for i in 12:
		mezu._match_feet(1.0 / 60.0)
	assert_eq(mezu.anim_player.current_animation, &"idle", "stands")
	mezu.global_position.x += 0.03
	mezu._match_feet(1.0 / 60.0)
	assert_eq(mezu.anim_player.current_animation, &"idle", "one push is not a step")
	for i in 12:
		mezu.global_position.x += 0.03
		mezu._match_feet(1.0 / 60.0)
	assert_eq(mezu.anim_player.current_animation, &"run", "now he goes")

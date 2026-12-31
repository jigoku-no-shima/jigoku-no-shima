extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const Puddle := preload("res://characters/enemies/akaname/akaname_puddle.gd")
const GONE := 5.0
const DRY := 8.0

var _root: Node3D
var _nest: EnemyRespawner
var _player: Player
var _balance: int


func before_all() -> void:
	_balance = Money.balance


func after_all() -> void:
	Money.set_balance(_balance)
	Missions.load_state({"active": []})
	Inventory.load_state({})


func before_each() -> void:
	Inventory.load_state({})
	_root = Node3D.new()
	add_child_autofree(_root)
	_box(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	_player = PLAYER.instantiate()
	_player.position.y = 0.05
	_root.add_child(_player)
	_nest = EnemyRespawner.new()


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	_root.add_child(body)


func _nest_of(spots: Array[Vector3]) -> Array[Enemy]:
	var foes: Array[Enemy] = []
	for spot in spots:
		var foe: Enemy = AKANAME.instantiate()
		foe.position = spot + Vector3.UP * 0.02
		foe.aggro_range = 0.0
		_nest.add_child(foe)
		foes.append(foe)
	_root.add_child(_nest)
	await wait_physics_frames(5)
	return foes


func _kill(foe: Enemy) -> void:
	foe.stats.take_damage(9999.0)


func _puddles() -> Array[Node]:
	return _nest.get_children().filter(func(node: Node) -> bool: return node is Puddle)


func test_five_at_once_count_and_pay_in_the_same_moment() -> void:
	Missions.load_state({"active": ["shore_pests"], "steps": {"shore_pests": 0}})
	var foes := await _nest_of([Vector3(0, 0, 3), Vector3(2, 0, 3), Vector3(-2, 0, 3), Vector3(3, 0, 5), Vector3(-3, 0, 5)])
	var coins := Money.balance
	for i in foes.size():
		assert_eq(Missions.progress(&"shore_pests"), i, "counted at once")
		_kill(foes[i])
	assert_eq(Money.balance, coins + 5 * foes[0].coin_reward)
	assert_false(foes.any(func(foe: Enemy) -> bool: return foe.is_alive() or foe.can_be_locked_on() or foe.is_in_group(LockOnComponent.GROUP)))
	assert_eq(int(Missions.save_state()["steps"]["shore_pests"]), 1, "all five counted at once")
	await wait_physics_frames(2)
	assert_true(foes.all(func(foe: Enemy) -> bool: return foe.collision_layer == 0), "nobody stands in the way")
	await wait_seconds(1.9)
	assert_eq(_puddles().size(), 5)
	await wait_seconds(GONE - 1.9)
	assert_false(foes.any(func(foe: Variant) -> bool: return is_instance_valid(foe)), "bodies gone")
	await wait_seconds(DRY - GONE)
	assert_eq(_puddles().size(), 0, "nothing left behind")


func test_he_comes_back_while_another_melts() -> void:
	_nest.respawn_delay = 1.6
	_nest.min_player_distance = 1.0
	var foes := await _nest_of([Vector3(0, 0, 6)])
	_kill(foes[0])
	await wait_seconds(2.0)
	var alive := _nest.get_children().filter(func(node: Node) -> bool: return node is Enemy and (node as Enemy).is_alive())
	assert_eq(alive.size(), 1)
	assert_almost_eq((alive[0] as Enemy).global_position, Vector3(0, 0, 6), Vector3.ONE * 0.1)
	await wait_seconds(3.0)
	assert_true(is_instance_valid(alive[0]), "the old one takes only himself")


func test_killed_in_the_air_he_lands_first() -> void:
	var foes := await _nest_of([Vector3(0, 0, 4)])
	foes[0].global_position.y = 3.0
	await wait_physics_frames(3)
	_kill(foes[0])
	await wait_physics_frames(3)
	assert_eq(foes[0].anim_player.current_animation, &"moves/flail")
	assert_eq(_puddles().size(), 0)
	assert_true(await wait_until(func() -> bool: return not _puddles().is_empty(), 3.0))
	assert_almost_eq((_puddles()[0] as Node3D).global_position.y, 0.0, 0.05)


func test_he_falls_where_there_is_room(behind: bool = use_parameters([true, false])) -> void:
	_box(Vector3(6, 4, 0.5), Vector3(0, 2, 4.9))
	var foes := await _nest_of([Vector3(0, 0, 4)])
	if not behind:
		foes[0].rotation.y = PI
		_player.global_position = Vector3(0, 0.05, 1)
	_kill(foes[0])
	assert_eq(foes[0].anim_player.current_animation, &"moves/fall_front" if behind else &"moves/fall_back")


func test_the_pool_lies_on_the_water() -> void:
	var water := Node3D.new()
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc level_at(_at: Vector3) -> float:\n\treturn 0.3\nfunc is_foul(_at: Vector3) -> bool:\n\treturn true\nfunc step_in(_at: Vector3, _size: float) -> bool:\n\treturn true\nfunc is_wet(_at: Vector3) -> bool:\n\treturn true\n"
	script.reload()
	water.set_script(script)
	water.add_to_group(&"fresh_water")
	_root.add_child(water)
	var foes := await _nest_of([Vector3(0, 0, 4)])
	_kill(foes[0])
	assert_true(await wait_until(func() -> bool: return not _puddles().is_empty(), 3.0))
	assert_almost_eq((_puddles()[0] as Node3D).global_position.y, 0.3 + Puddle.AFLOAT, 0.01)


func test_blocked_he_crouches_instead_of_walking_on_the_spot() -> void:
	var foes := await _nest_of([Vector3(0, 0, 4)])
	var foe := foes[0]
	foe.set_physics_process(false)
	foe.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	foe.play_anim(&"prowl_l", 0.15, 0.05)
	assert_eq(foe.anim_player.current_animation, &"moves/crouch")
	foe.play_anim(&"prowl_l", 0.15, 1.0)
	assert_eq(foe.anim_player.current_animation, &"prowl_l")
	foe.play_anim(&"alert")
	assert_eq(foe.anim_player.current_animation, &"moves/notice")


func test_leaving_while_he_melts_leaves_nothing_behind() -> void:
	var foes := await _nest_of([Vector3(0, 0, 4)])
	_kill(foes[0])
	await wait_seconds(1.8)
	assert_eq(_puddles().size(), 1)
	_nest.free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(foes[0]))


func test_a_talk_does_not_hold_him_half_melted() -> void:
	var foes := await _nest_of([Vector3(0, 0, 4)])
	_kill(foes[0])
	await wait_seconds(0.5)
	Dialogue._hold_foes(_player)
	await wait_seconds(GONE)
	Dialogue._free_foes()
	assert_false(is_instance_valid(foes[0]))

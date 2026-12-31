extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const DESK := preload("res://assets/summit/enma_desk.tscn")
const SEAT := preload("res://assets/summit/enma_seat.tscn")
const Paper := preload("res://characters/enemies/enma/enma_paper.gd")
const FIGHT := {"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}}

var _player: Player
var _enma: EnmaBoss
var _hits := 0


func before_each() -> void:
	super.before_each()
	Inventory.load_state({})
	_hits = 0
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 12.6
	cylinder.height = 12.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, -1)
	_root.add_child(_player)
	assert_true(await wait_until(_player.is_on_floor, 2.0), "landed")
	_player.hurtbox.hit_received.connect(func(_damage: float) -> void: _hits += 1)
	_enma = ENMA.instantiate()
	_enma.arena = arena
	_enma.position = Vector3(0, 0, -6.5)
	_enma.rotation.y = PI
	_enma.desk = DESK.instantiate()
	_enma.seat = SEAT.instantiate()
	for wood: Node3D in [_enma.desk, _enma.seat]:
		wood.position = _enma.position
		_root.add_child(wood)
	_root.add_child(_enma)
	Missions.load_state(FIGHT)
	_enma._rest = 99.0
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _enma.is_met() and _state(_enma) == &"Chase", 4.0), "fights")


func after_each() -> void:
	for action: StringName in [&"forward", &"run", &"block"]:
		Input.action_release(action)
	if is_instance_valid(_root):
		_root.free()
	Engine.time_scale = 1.0
	Missions.load_state({"active": []})


func _throw() -> void:
	_enma._rest = 99.0
	_enma.move = &"scroll"
	_enma.state_machine.change_state(&"Move")


func _elapsed() -> float:
	return _enma.state_machine.current_state._elapsed if _state(_enma) == &"Move" else INF


func _until(seconds: float) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _elapsed() >= seconds, seconds + 2.0))


func test_the_mark_the_paper_and_the_hit_are_one_width() -> void:
	_throw()
	await _until(0.75)
	var strike: EnmaStrike = _enma.moves._strikes[0]
	assert_almost_eq(strike.size.x, Paper.WIDE, 0.001)
	assert_almost_eq((strike.marker.get_child(0) as DangerMarker)._base.size.x, Paper.WIDE, 0.001)
	assert_gt((_enma.desk.to_local(strike.place.origin)).z, 2.25, "starts past the desk")


func test_it_burns_whoever_stands_on_it_and_nobody_beside_it(case: Array = use_parameters([[0.0, 1], [0.83, 1], [0.87, 0], [-0.87, 0]])) -> void:
	_throw()
	await _until(0.75)
	var strike: EnmaStrike = _enma.moves._strikes[0]
	_player.global_position = strike.place * Vector3(case[0], 0.05, -2.0)
	await _until(1.95)
	assert_eq(_hits, 0, "the roll itself does not hurt")
	await wait_physics_frames(12)
	assert_eq(_hits, case[1])


func test_the_mark_is_gone_where_paper_lies_and_whole_for_everyone_else() -> void:
	_throw()
	await _until(1.3)
	var mark: DangerMarker = _enma.moves._strikes[0].marker.get_child(0)
	await _until(1.75)
	assert_gt(mark._look.get_shader_parameter(&"covered"), 5.0)
	var other := DangerMarker.new()
	add_child_autofree(other)
	other.show_strip(2.0, 0.0, 6.0, 1.0, 1.0)
	assert_eq(other._look.get_shader_parameter(&"covered"), 0.0)


func test_the_roll_lifts_him_and_he_lands_on_the_paper() -> void:
	_player.global_position = Vector3(0, 0.05, -1.5)
	_throw()
	assert_true(await Fixtures.wait_for(get_tree(), _player.bump.is_bumped, 3.0), "the roll reached him")
	assert_lt(_elapsed(), 1.6)
	assert_eq(_player.state_machine.current_state.name, &"Idle", "he keeps control")
	var spot := _player.global_position
	await _until(1.75)
	assert_almost_eq(_player.global_position.distance_to(spot), 0.0, 0.01, "nothing pushes him")
	var feet: PlayerFeet = _player.get_node(^"Armature/Skeleton3D/Feet")
	for side: String in ["l", "r"]:
		assert_gt(feet._under[side], spot.y + Paper.LIFT * 0.7, "stands on the paper")


func test_a_dodge_or_a_jump_is_left_alone(state: StringName = use_parameters([&"Dodge", &"Jump"])) -> void:
	_player.state_machine.change_state(state)
	_player.bump.roll_under(Vector3.BACK, 0.25)
	assert_false(_player.bump.is_bumped())


func test_a_broken_off_throw_leaves_nothing(at: float = use_parameters([0.9, 1.25, 1.6])) -> void:
	_throw()
	await _until(at)
	_enma.state_machine.change_state(&"Chase")
	await wait_seconds(1.2)
	assert_eq(get_tree().get_nodes_in_group(Paper.GROUP).size(), 0, "the paper burns away")
	assert_eq(_hits, 0)
	assert_almost_eq(_enma.look._pen.twist, 0.0, 0.001, "he sits straight again")
	assert_true(_enma.look._scroll_paper.is_visible_in_tree(), "the roll is back in his hand")


func test_he_only_throws_where_his_arm_can_reach() -> void:
	for spot: Vector3 in [Vector3(0, 0, -1), Vector3(-3, 0, -2), Vector3(3, 0, -1)]:
		assert_true(_enma.moves.can_throw_at(spot), str(spot))
	assert_false(_enma.moves.can_throw_at(Vector3(6, 0, -7)))
	assert_false(_enma.moves.can_throw_at(Vector3(-6, 0, -7)))


func test_it_falls_past_a_hero_at_the_desk_and_leaves_him_unhurt(x: float = use_parameters([-1.2, 0.0, 0.7, 1.4])) -> void:
	_player.global_position = _enma.desk.global_transform * Vector3(x, 0.05, 2.7)
	_throw()
	await _until(1.45)
	var paper: Paper = _enma.moves._paper
	var at := paper.global_transform.affine_inverse() * _player.global_position
	assert_gt(paper._hangs_at(0.6) + at.z, 0.3, "room between him and the paper")
	await _until(1.95)
	await wait_physics_frames(12)
	assert_eq(_hits, 0)


func test_he_walks_out_through_the_hanging_paper() -> void:
	_player.global_position = _enma.desk.global_transform * Vector3(0.7, 0.05, 2.7)
	_throw()
	await _until(1.45)
	var paper: Paper = _enma.moves._paper
	assert_eq(paper._side, 1.0, "it hangs before him")
	_player.spring_arm_pivot.rotation.y = 0.0
	Input.action_press(&"back")
	await _until(1.95)
	Input.action_release(&"back")
	assert_gt(_enma.desk.to_local(_player.global_position).z, 3.7, "nothing holds him")
	await _until(2.1)
	assert_eq(paper._side, -1.0, "it hangs behind him")


func test_the_fire_and_the_paper_burn_by_the_same_rule() -> void:
	var paper := FileAccess.get_file_as_string("res://characters/enemies/enma/enma_sheet_shape.gdshaderinc")
	var fire := FileAccess.get_file_as_string("res://assets/vfx/live_fire/live_fire_passes.glslinc").replace("now.cell.y", "burnt").replace("now.grid.w", "hangs")
	var rule := paper.substr(paper.find("\tfloat n = noise2(sheet"))
	assert_gt(rule.length(), 200)
	assert_true(fire.contains(rule.strip_edges()), "else the flames stand beside the burning edge")


func test_a_scroll_that_burns_leaves_nothing() -> void:
	_throw()
	await _until(2.05)
	var paper: Paper = _enma.moves._paper
	assert_true(paper._burns)
	var left: WeakRef = weakref(paper)
	paper = null
	_enma.reset_fight()
	assert_true(await wait_until(func() -> bool: return left.get_ref() == null, 3.0), "gone")
	assert_eq(Paper.ScrollFire.LiveFire.others, 0)

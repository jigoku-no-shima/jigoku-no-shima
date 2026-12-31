extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const DESK := preload("res://assets/summit/enma_desk.tscn")
const SEAT := preload("res://assets/summit/enma_seat.tscn")
const FIRE_BARRIER := preload("res://systems/combat/fire_barrier.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const Page := preload("res://characters/enemies/enma/enma_page.gd")
const Pen := preload("res://characters/enemies/enma/enma_pen.gd")
const Written := preload("res://characters/enemies/enma/enma_script.gd")
const PLACE := Vector3(0, 0, -6.5)
const AIR := 0.08
const BLOCK := AABB(Vector3(-0.196, -0.196, -0.46), Vector3(0.392, 0.392, 0.32))
const HANDLE: Array[Vector2] = [Vector2(0.23, 0.05), Vector2(0.19, 0.094), Vector2(0.12, 0.08), Vector2(0.04, 0.05), Vector2(-0.05, 0.05), Vector2(-0.12, 0.074)]
const BRUSH: Array[Vector2] = [Vector2(-0.39, 0.005), Vector2(-0.345, 0.029), Vector2(-0.3, 0.046), Vector2(-0.26, 0.05), Vector2(-0.2, 0.046), Vector2(-0.1, 0.042), Vector2(0.0, 0.044), Vector2(0.1, 0.042), Vector2(0.2, 0.04), Vector2(0.3, 0.037), Vector2(0.4, 0.034), Vector2(0.5, 0.03), Vector2(0.6, 0.026)]

var _player: Player
var _enma: EnmaBoss
var _film: Cutscene
var _hand := PackedVector4Array()


func before_each() -> void:
	super.before_each()
	Inventory.load_state({})
	Missions.load_state({"active": []})


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	get_tree().paused = false
	Dialogue.hide_dialogue()
	Missions.load_state({"active": []})


func _start(with_intro := false) -> void:
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 12.6
	cylinder.height = 12.0
	shape.shape = cylinder
	arena.add_child(shape)
	_root.add_child(arena)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(1.5, 0.05, -1.0)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	_enma = ENMA.instantiate()
	_enma.arena = arena
	_enma.position = PLACE
	_enma.rotation.y = PI
	_enma.desk = DESK.instantiate()
	_enma.seat = SEAT.instantiate()
	for wood: Node3D in [_enma.desk, _enma.seat]:
		wood.position = PLACE
		_root.add_child(wood)
	_root.add_child(_enma)
	if with_intro:
		var barrier: ArenaBarrier = FIRE_BARRIER.instantiate()
		barrier.boss = _enma
		barrier.radius = 13.0
		var shot := Marker3D.new()
		shot.name = "Shot"
		shot.position = Vector3(3, 2, 9)
		barrier.add_child(shot)
		arena.add_child(barrier)
		_enma.barrier = barrier
		_film = CUTSCENE.instantiate()
		_root.add_child(_film)
	await wait_physics_frames(5)


func _page() -> Page:
	return _enma.look._page


func _tip() -> Vector3:
	return _enma.desk.global_transform.affine_inverse() * (_enma.look._brush.global_transform * Pen.TIP)


func _until(what: Callable, seconds: float, why: String) -> void:
	assert_true(await Fixtures.wait_for(get_tree(), what, seconds), why)


func _assert_writes_afresh() -> void:
	assert_eq(_enma.anim_player.current_animation, "write")
	assert_true(_enma.look._brush.visible)
	assert_false(_enma.look._stamp.visible)
	assert_true(_enma.look._desk_stamp.visible)
	assert_true(_enma.look._pot.visible)
	assert_false(_enma.look._laid_brush.visible)
	assert_true(_page().visible)
	assert_true(_page().feed_roll().visible)
	assert_eq(_page()._look.get_shader_parameter(&"named"), -1.0, "no name on the page yet")
	assert_eq(_page()._look.get_shader_parameter(&"held"), 1.0, "the paper hangs from his hand")
	assert_true(_page().holds_roll(), "the open roll is in his hand")
	assert_false(_enma.look._scroll.visible, "and not a second one")
	assert_almost_eq(_enma.desk.position.y, 0.0, 0.001)


func test_the_brush_is_on_every_stroke_while_it_is_drawn() -> void:
	await _start()
	var column := _page().column
	for stroke: Dictionary in Written.strokes(column):
		_enma.anim_player.seek(lerpf(stroke["from"], stroke["to"], 0.4), true)
		for i in 3:
			await get_tree().process_frame
		var wanted: Vector3 = _page().brush_target()["at"]
		var off := _tip() - wanted
		assert_almost_eq(Vector2(off.x, off.z).length(), 0.0, 0.03, "at %.2f s" % stroke["from"])
		assert_between(off.y, -0.06, -0.01, "pressed into the paper")
		assert_lt(_enma.look._pen.miss, 0.02, "his arm reaches it")
	assert_eq(_page().column, column)
	_enma.anim_player.seek(14.95, true)
	await wait_seconds(0.4)
	assert_eq(_page().column, column + 1, "the paper moved on one column")


func test_the_paper_leaves_the_roll_in_his_hand_without_a_gap() -> void:
	await _start()
	for at: float in [2.0, 7.0, 11.4, 13.0]:
		_enma.anim_player.seek(at, true)
		for i in 3:
			await get_tree().process_frame
		var page := _page()
		var roll := _enma.desk.global_transform.affine_inverse() * _enma.look._scroll.global_position
		assert_almost_eq(page._held_paper.position.distance_to(roll), 0.0, 0.01, "at %.1f s" % at)
		assert_almost_eq((page._look.get_shader_parameter(&"roll") as Vector3).distance_to(roll), 0.0, 0.01, "at %.1f s" % at)


func test_the_writing_stays_inside_the_border() -> void:
	for column in Written.COLUMNS:
		for stroke: Dictionary in Written.strokes(column):
			for spot: Vector3 in stroke["line"]:
				var down := Written.TOP + Written.MARGIN - spot.y
				assert_between(down, 0.026 + spot.z / 2.0, Written.DEEP - 0.026 - spot.z / 2.0, "column %d" % column)
				assert_lt(absf(spot.x) + spot.z / 2.0, Written.PITCH / 2.0, "column %d" % column)


func _balls(thing: Node3D, spots: Array[Vector2]) -> PackedVector4Array:
	var balls := PackedVector4Array()
	var size := thing.global_basis.get_scale().x
	for spot in spots:
		var at := thing.global_transform * Vector3(0.0, 0.0, spot.x)
		balls.append(Vector4(at.x, at.y, at.z, spot.y * size))
	return balls


func _note_hand() -> void:
	_hand.clear()
	var skeleton := _enma.look._skeleton
	for bone in skeleton.get_bone_count():
		var part := skeleton.get_bone_name(bone)
		if part.begins_with("mixamorig_RightHand"):
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			_hand.append(Vector4(at.x, at.y, at.z, 0.11 if part.ends_with("Hand") else 0.06))


func _roll_balls() -> PackedVector4Array:
	var spots: Array[Vector2] = []
	for i in 29:
		spots.append(Vector2(-0.26 + 0.0186 * i, Page.FEED_ROLL.x / Page.FEED_ROD.x))
	return _balls(_page().feed_roll(), spots)


func _pot_balls() -> PackedVector4Array:
	var balls := PackedVector4Array()
	for i in 24:
		for height: float in [0.02, 0.05, 0.088]:
			var at := _enma.look._pot.global_transform * Vector3(sin(TAU * i / 24.0) * 0.078, height, cos(TAU * i / 24.0) * 0.078)
			balls.append(Vector4(at.x, at.y, at.z, 0.0))
	return balls


func _apart(some: PackedVector4Array, others: PackedVector4Array) -> float:
	var least := INF
	for a in some:
		for b in others:
			least = minf(least, Vector3(a.x, a.y, a.z).distance_to(Vector3(b.x, b.y, b.z)) - a.w - b.w)
	return least


func _from_block(stamp: Node3D, others: PackedVector4Array) -> float:
	var least := INF
	var size := stamp.global_basis.get_scale().x
	for ball in others:
		var at := stamp.global_transform.affine_inverse() * Vector3(ball.x, ball.y, ball.z)
		least = minf(least, at.distance_to(at.clamp(BLOCK.position, BLOCK.end)) * size - ball.w)
	return least


func _measure(clip: StringName, until: float) -> Dictionary:
	var look := _enma.look
	var least := {"stamp to pot": INF, "stamp to roll": INF, "pot to roll": INF, "stamp to brush": INF, "roll to brush": INF, "stamp to desk end": INF, "held roll to stamp": INF, "hand to stamp": INF}
	var when := {}
	for i in int(until / 0.05):
		var at := i * 0.05
		if clip == &"entrance":
			await _until(func() -> bool: return _enma.anim_player.current_animation_position >= at, 3.0, "on")
		else:
			_enma.anim_player.seek(at, true)
			await get_tree().process_frame
			await get_tree().process_frame
		var stamp: Node3D = look._stamp if look._stamp.visible else look._desk_stamp
		var brush: Node3D = look._brush if look._brush.visible else look._laid_brush
		var pot := _pot_balls()
		var roll := _roll_balls()
		var bristles := _balls(brush, BRUSH)
		var handle := _balls(stamp, HANDLE)
		var side := INF
		for x: float in [BLOCK.position.x, BLOCK.end.x]:
			for y: float in [BLOCK.position.y, BLOCK.end.y]:
				var corner := _enma.desk.global_transform.affine_inverse() * (stamp.global_transform * Vector3(x, y, BLOCK.position.z))
				side = minf(side, minf(corner.x + 1.66, minf(corner.z - 1.2, 2.22 - corner.z)) if corner.y < 2.0 else INF)
		var now := {"stamp to pot": minf(_from_block(stamp, pot), _apart(handle, pot)), "stamp to roll": _from_block(stamp, roll), "pot to roll": _apart(pot, roll), "stamp to brush": minf(_from_block(stamp, bristles), _apart(handle, bristles)), "roll to brush": _apart(roll, bristles), "stamp to desk end": side, "held roll to stamp": _from_block(stamp, _balls(look._scroll, [Vector2(-0.25, 0.06), Vector2(0.0, 0.06), Vector2(0.25, 0.06)])), "hand to stamp": _from_block(stamp, _hand) if look._brush.visible else INF}
		for pair: String in now:
			if now[pair] < least[pair]:
				least[pair] = now[pair]
				when[pair] = snappedf(_enma.anim_player.current_animation_position, 0.01)
	for pair: String in least:
		gut.p("APART %s %s %.3f at %s" % [clip, pair, least[pair], when.get(pair, "-")])
	return least


func _assert_apart(least: Dictionary) -> void:
	for pair: String in ["stamp to pot", "stamp to roll", "pot to roll"]:
		assert_gte(least[pair], AIR - 0.002, pair)
	for pair: String in ["stamp to brush", "roll to brush", "held roll to stamp", "hand to stamp"]:
		assert_gt(least[pair], 0.0, pair)
	assert_gte(least["stamp to desk end"], 0.0, "the stamp stands on the desk")


func test_nothing_on_the_desk_touches_anything_else() -> void:
	await _start(true)
	_enma.look._skeleton.skeleton_updated.connect(_note_hand)
	_assert_apart(await _measure(&"write", 15.0))
	_enma._talking = true
	_enma.play_anim(&"talk", 0.0)
	_assert_apart(await _measure(&"talk", 6.0))
	_enma._talking = false
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})
	await _until(func() -> bool: return _enma.anim_player.current_animation == "entrance", 8.0, "the opening plays")
	_assert_apart(await _measure(&"entrance", EnmaBoss.STAMP_AT - 0.02))
	await _until(func() -> bool: return _enma.anim_player.current_animation_position > 6.9, 3.0, "on")
	var jump := 0.0
	var last := _enma.look._stamp.global_position
	var end := Time.get_ticks_msec() + 2200
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var now := _enma.look._stamp.global_position
		jump = maxf(jump, now.distance_to(last) / maxf(get_process_delta_time(), 1.0 / 60.0) / 60.0)
		last = now
	gut.p("LAID DOWN %.3f m in one frame at most, stands at %.3f" % [jump, last.y])
	assert_lt(jump, 0.06, "he lays the stamp down without a jump")
	assert_almost_eq(last.y, _enma.desk_height() + 0.92, 0.03, "and it stands on the desk")
	await _until(func() -> bool: return _enma.is_met(), 12.0, "it ends")
	await _until(func() -> bool: return not _enma.look._pot.visible, 5.0, "pot, brush and roll are gone before he fights")
	assert_false(_page().feed_roll().visible)
	assert_false(_enma.look._laid_brush.visible)


func test_his_hand_goes_round_the_handle_of_the_stamp() -> void:
	await _start(true)
	_enma.look._skeleton.skeleton_updated.connect(_note_hand)
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})
	await _until(func() -> bool: return _enma.anim_player.current_animation == "entrance" and _enma.anim_player.current_animation_position > EnmaBoss.LAY_AT - 0.1, 14.0, "he lays the brush down")
	var least := INF
	var hop := 0.0
	var last := _hand[0]
	while _enma.anim_player.current_animation_position < EnmaBoss.TAKE_AT + 0.4:
		await get_tree().process_frame
		var at := _enma.anim_player.current_animation_position
		var stamp: Node3D = _enma.look._stamp if _enma.look._stamp.visible else _enma.look._desk_stamp
		for ball in _balls(stamp, HANDLE):
			for joint in _hand:
				least = minf(least, Vector3(joint.x, joint.y, joint.z).distance_to(Vector3(ball.x, ball.y, ball.z)) - ball.w)
		if at < EnmaBoss.LAY_AT + 0.04:
			hop = maxf(hop, Vector3(_hand[0].x, _hand[0].y, _hand[0].z).distance_to(Vector3(last.x, last.y, last.z)))
		last = _hand[0]
	gut.p("HAND %.3f from the handle, %.3f m in one frame" % [least, hop])
	assert_gt(least, -0.1, "no joint goes through the handle")
	assert_lt(hop, 0.08, "and the hand does not hop when it leaves the brush")


func test_his_hand_does_not_hop_when_he_stops_in_the_middle_of_a_stroke(clip: StringName = use_parameters([&"talk", &"entrance"])) -> void:
	await _start()
	_enma.look._skeleton.skeleton_updated.connect(_note_hand)
	_enma.anim_player.seek(2.0, true)
	await wait_seconds(0.2)
	_enma._in_scene = true
	_enma.anim_player.play(clip, 0.3)
	var hop := 0.0
	var last := _hand[0]
	for i in 40:
		await get_tree().process_frame
		hop = maxf(hop, Vector3(_hand[0].x, _hand[0].y, _hand[0].z).distance_to(Vector3(last.x, last.y, last.z)) / maxf(get_process_delta_time() * 60.0, 1.0))
		last = _hand[0]
	gut.p("HOP %s %.3f m in one frame" % [clip, hop])
	assert_lt(hop, 0.08)


func test_he_speaks_while_the_game_waits() -> void:
	await _start()
	await wait_seconds(0.3)
	_enma.start_dialogue(_player)
	assert_eq(_enma.anim_player.current_animation, "talk")
	assert_true(Dialogue.holds_foes(), "only the enemies wait")
	var before := _enma.anim_player.current_animation_position
	await _until(func() -> bool: return _enma.anim_player.current_animation_position > before + 0.2, 2.0, "he moves in the talk")
	assert_true(_enma.look._brush.visible)


func test_the_name_is_stamped_then_he_fights_and_writes_afresh_after_a_reset() -> void:
	await _start(true)
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})
	await _until(func() -> bool: return _enma.anim_player.current_animation == "entrance", 8.0, "the opening plays")
	await _until(func() -> bool: return _enma.anim_player.current_animation_position > 2.0, 5.0, "it runs while the game waits")
	var wanted: Vector3 = _page().brush_target()["at"]
	var off := _tip() - wanted
	assert_lt(Vector2(off.x, off.z).length(), 0.05, "he writes the name")
	await _until(func() -> bool: return _enma.anim_player.current_animation_position > 4.1, 5.0, "on")
	assert_true(_enma.look._laid_brush.visible, "the brush stands in the ink")
	assert_false(_enma.look._brush.visible)
	await _until(func() -> bool: return _enma.anim_player.current_animation_position > EnmaBoss.STAMP_AT + 0.15, 5.0, "on")
	assert_almost_eq(_enma.look._stamp.global_position.y, _enma.desk_height() + 0.92, 0.06, "the stamp is down on the desk")
	await _until(func() -> bool: return not _film.is_playing() and _enma.is_met(), 12.0, "it ends")
	assert_false(get_tree().paused)
	assert_true(_enma.look._stamp.visible)
	assert_true(_enma.look._scroll.visible, "the roll stays in his hand for the fight")
	assert_true(_enma.look._scroll_paper.is_visible_in_tree(), "and it is still the open one")
	assert_false(_page().holds_roll())
	await _until(func() -> bool: return not _enma.look._pot.visible and not _enma.look._laid_brush.visible, 5.0, "pot and brush are gone")
	assert_almost_eq(_enma.desk.position.y, 0.0, 0.001, "the desk stands where it stood")
	_enma.reset_fight()
	await wait_physics_frames(3)
	_assert_writes_afresh()
	await _until(func() -> bool: return _enma.is_met(), 6.0, "the second time he fights at once")
	assert_false(_film.is_playing())
	assert_false(_enma.look._pot.visible)
	assert_false(_page().feed_roll().visible)
	await wait_seconds(0.4)
	assert_almost_eq(_page()._look.get_shader_parameter(&"held"), 0.0, 0.01, "the paper does not hang from his hand in the fight")
	assert_true(_enma.look._stamp.visible)


func test_the_opening_ends_when_he_is_gone_in_the_middle_of_it(mark: float = use_parameters([2.0, 5.9])) -> void:
	await _start(true)
	Missions.load_state({"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}})
	await _until(func() -> bool: return _enma.anim_player.current_animation == "entrance" and _enma.anim_player.current_animation_position > mark, 14.0, "the opening plays")
	var things: Array[Node] = [_enma.desk, _enma.seat, _enma]
	for gone in things:
		gone.free()
	await _until(func() -> bool: return not _film.is_playing(), 12.0, "the player gets the camera back")
	assert_false(get_tree().paused)


func test_he_goes_on_when_his_desk_is_gone() -> void:
	await _start()
	_enma.desk.queue_free()
	await wait_physics_frames(10)
	assert_null(_enma.look._page)
	_enma.look._fire.show()
	_enma.look._process(0.01)
	assert_false(_enma.look._fire.visible, "the rest of his things still follow him")


func test_his_hand_stays_close_while_he_writes() -> void:
	await _start()
	_enma.look._skeleton.skeleton_updated.connect(_note_hand)
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 40:
		_enma.anim_player.seek(1.6 + i * 0.05, true)
		await get_tree().process_frame
		await get_tree().process_frame
		var at := Vector3(_hand[0].x, _hand[0].y, _hand[0].z)
		low = low.min(at)
		high = high.max(at)
	assert_lt((high - low).length(), 0.35, "one sign takes a small movement")
	for at: float in [8.8, 11.5, 13.0]:
		_enma.anim_player.seek(at, true)
		for i in 3:
			await get_tree().process_frame
		assert_between(_tip().y - Page.HEIGHT, 0.03, 0.16, "the brush waits just over the paper at %.1f s" % at)
		assert_lt(_enma.look._pen.miss, 0.05, "with a bent arm")

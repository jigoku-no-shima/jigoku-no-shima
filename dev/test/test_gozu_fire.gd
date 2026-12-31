extends GutTest

const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")

var _root: Node3D
var _gozu: GozuBoss


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_gozu = GOZU.instantiate()
	_root.add_child(_gozu)
	_gozu.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_physics_frames(2)


func _burn() -> GozuBoss.Burn:
	var burn: GozuBoss.Burn = GozuBoss.Burn.trail(_gozu, Vector3.ZERO, Vector3.FORWARD)
	_gozu._burns.append(burn)
	_gozu._burnt.append(burn.lane)
	burn.follow(Vector3(0, 0, -6))
	burn.stop_growing()
	return burn


func test_the_mark_grows_with_the_fire_and_lies_on_its_line() -> void:
	var burn := _burn()
	assert_almost_eq(burn.lane.front, burn._length, 0.001)
	for spot: Vector3 in burn.lane.centers:
		assert_almost_eq(absf(burn.to_local(spot).x), 0.0, 0.01)
	burn.follow(Vector3(0, 0, -8))
	assert_almost_eq(burn.lane.front, 7.25, 0.001)


func test_his_fire_dies_down_with_him_and_hurts_no_more() -> void:
	var burn := _burn()
	await wait_seconds(0.3)
	assert_true(burn.holds(Vector3(0, 0, -2)))
	burn.go_out()
	assert_false(burn.holds(Vector3(0, 0, -2)))
	var left: WeakRef = weakref(burn)
	burn = null
	_gozu._burns.clear()
	await wait_seconds(0.3)
	assert_not_null(left.get_ref(), "still dying down")
	assert_true(await wait_until(func() -> bool: return left.get_ref() == null, 3.0), "gone")


func test_a_new_try_starts_on_clean_ground() -> void:
	var burn := _burn()
	var lane: WeakRef = weakref(burn.lane)
	burn = null
	_gozu.look.set_horns_alight()
	_gozu.reset_fight()
	await wait_process_frames(3)
	assert_null(lane.get_ref())
	assert_false(_gozu.look.burning)
	assert_eq(LiveFire.others, 0)


func test_his_horns_go_out_without_a_jump() -> void:
	_gozu.look.set_horns_alight()
	await wait_seconds(1.2)
	_gozu.look.put_out(1.5)
	var last: float = _gozu.look._heat
	var most := 0.0
	var dark := 0.0
	while _gozu.look.burning:
		await get_tree().process_frame
		most = maxf(most, absf(last - _gozu.look._heat) / maxf(get_process_delta_time(), 0.016))
		last = _gozu.look._heat
		dark += get_process_delta_time() if last < 0.001 else 0.0
	assert_lt(most, 5.0, "no jump")
	assert_eq(last, 0.0)
	assert_gt(dark, 0.2, "the last gas burns off before it is put away")

## The hero steps up to a thing, crouches, takes it with both hands and stands up with it, or sets it down the same way
extends HandAct

const CarryPose := preload("res://characters/player/carry_pose.gd")
const DOWN := 0.44
const GRAB := 0.54
const HEFT := 0.08
const RISE := 0.62
const LOWER := 0.52
const STAND := 0.34
const FREE_AT := 1.08
const WALK := 2.6
const SPEED_UP := 14.0
const THERE := 0.04
const LONGEST_WAY := 1.6
const LONGEST_FALL := 2.5
const STALLED := 0.16
const STALL_PACE := 0.25
const STANDS: Array[float] = [0.33, 0.38, 0.45, 0.54]
const SIDES := 16
const TURN_COST := 0.35
const CORNER_COST := 0.25
const BLOCKED_COST := 1.5
const DEEP_COST := 4.0
const HEADROOM := 0.14
const FLOOR_UP := 0.45
const FLOOR_DOWN := 0.5
const OUT_OF_REACH := 0.07
const MOVED := 0.12
const LOWEST_STEP := 0.05
const HIGHEST_STEP := 0.4
const STEP_AHEAD := 0.36
const OVER_STEP := 0.1
const STEPS := 3
const NUDGE := 1.6
const HOP := 2.2
const AHEAD := 0.46
const BEFORE_HIM := 0.98
const BESIDE_HIM: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0]
const DUST := 0.16

enum Doing { FETCH, PUT }

var item: CarryItem
var _doing := Doing.FETCH
var _carrying: CarryPose
var _going := true
var _has_spot := false
var _target := Vector3.ZERO
var _item_was := Vector3.ZERO
var _speed := Vector3.ZERO
var _way := 0.0
var _stalled := 0.0
var _steps := 0
var _fall := 0.0
var _taken := false
var _receiver: NPC


static func fetch(who: Player, thing: CarryItem) -> HandAct:
	var act := _make(who, thing, GRAB + HEFT + RISE + 0.1)
	act._speed = who.velocity * Vector3(1.0, 0.0, 1.0)
	act._lock = FREE_AT
	act._carrying = CarryPose.on(who, thing)
	act._carrying.led = true
	act._carrying.open = CarryPose.OPEN
	who.free_look = true
	who.add_child(act)
	act._set_out()
	return act


## Sets it down in front of him. Null where there is no room or no ground for it
static func put_down(who: Player) -> HandAct:
	if _ground_ahead(who, who.held_item) == Vector3.INF:
		return null
	var act := _put(who)
	act._going = false
	who.add_child(act)
	act._set_out()
	act._lower()
	return act


## Steps up to someone and sets it down at his feet. Null where he cannot stand there
static func put_before(who: Player, npc: NPC) -> HandAct:
	var gap := (who.global_position - npc.global_position) * Vector3(1.0, 0.0, 1.0)
	var way := gap.normalized() if gap.length() > 0.05 else npc.global_basis.z.normalized()
	for turn in BESIDE_HIM:
		var step := npc.global_position + way.rotated(Vector3.UP, deg_to_rad(turn)) * BEFORE_HIM - who.global_position
		step.y = 0.0
		if who.test_move(Transform3D(who.global_basis, who.global_position + Vector3.UP * HEADROOM), step):
			continue
		var act := _put(who)
		act._receiver = npc
		act._has_spot = true
		act._target = who.global_position + step
		act._yaw = who.yaw_toward(npc.global_position)
		who.add_child(act)
		act._set_out()
		return act
	return null


static func _put(who: Player) -> HandAct:
	var act := _make(who, who.held_item, LOWER + STAND)
	act._doing = Doing.PUT
	act._carrying = who.carry_pose
	act._lock = LOWER + STAND * 0.6
	act._carrying.led = true
	act._carrying.share = 1.0
	who.free_look = true
	return act


func _lower() -> void:
	var spot := _ground_ahead(player, item)
	if spot == Vector3.INF:
		stop()
		if _receiver != null:
			player.give_held_item_to(_receiver)
		return
	var turn: Basis = _carrying.place().basis
	_carrying.ground = player.armature.global_transform.affine_inverse() * Transform3D(player.armature.global_basis.orthonormalized() * turn, spot)


static func _make(who: Player, thing: CarryItem, length: float) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act.item = thing
	act._clip = Animation.new()
	act._clip.length = length
	act.clip_name = &"lift"
	act._yaw = who.armature.rotation.y
	return act


static func _ground_ahead(who: Player, thing: CarryItem) -> Vector3:
	if not who.is_on_floor():
		return Vector3.INF
	var half: float = who.carry_pose._size.y * 0.5
	var at := who.global_position - who.armature.global_basis.z.normalized() * AHEAD
	var space := who.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * FLOOR_UP, at + Vector3.DOWN * FLOOR_DOWN * 0.5, who.collision_mask, [who.get_rid(), thing.get_rid()])
	var ground := space.intersect_ray(ray)
	if ground.is_empty():
		return Vector3.INF
	var spot := (ground["position"] as Vector3) + Vector3.UP * (half + 0.01)
	var box := BoxShape3D.new()
	box.size = Vector3(who.carry_pose._size.x, half, who.carry_pose._size.z) * 0.95
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = box
	room.transform = Transform3D(who.armature.global_basis.orthonormalized(), spot + Vector3.UP * half * 0.5)
	room.collision_mask = who.collision_mask
	room.exclude = [who.get_rid(), thing.get_rid()]
	return spot if space.intersect_shape(room, 1).is_empty() else Vector3.INF


func _set_out() -> void:
	super()
	_pose.free()
	_pose = null


func _physics_process(delta: float) -> void:
	if _part != Part.PLAY:
		return
	if not is_instance_valid(item) or not player.is_alive():
		stop()
		return
	if not _going and not _locked:
		return
	player.armature.rotation.y = rotate_toward(player.armature.rotation.y, _yaw, delta * TURN_SPEED)
	if not _going:
		_push(Vector3.ZERO)
		return
	if not player.is_on_floor():
		_fall += delta
		_push(_speed)
		if _fall > LONGEST_FALL:
			stop()
		return
	if _doing == Doing.FETCH and (not _has_spot or _item_was.distance_to(item.global_position) > MOVED):
		_choose_spot()
	var gap := (_target - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_way += delta
	var turned := absf(angle_difference(player.armature.rotation.y, _yaw)) < 0.12
	_stalled = _stalled + delta if player.get_real_velocity().length() < STALL_PACE and _way > 0.1 else 0.0
	if _stalled > STALLED and gap.length() > THERE and _step_up(gap.normalized()):
		return
	if gap.length() <= THERE and turned or _way > LONGEST_WAY or _stalled > STALLED:
		_going = false
		_push(Vector3.ZERO)
		if _doing == Doing.PUT:
			_lower()
		return
	_speed = _speed.move_toward(gap.normalized() * minf(WALK, gap.length() / delta * 0.35), SPEED_UP * delta)
	_push(_speed.limit_length(gap.length() / delta) if gap.length() < 0.1 else _speed)
	_yaw = _yaw_to_item(_target) if _doing == Doing.FETCH else player.yaw_toward(_receiver.global_position)


## A ledge he would have to jump, like the rings of a mushroom cap
func _step_up(way: Vector3) -> bool:
	var rise := _floor_at(player.global_position + way * STEP_AHEAD) - player.global_position.y
	if _steps >= STEPS or rise < LOWEST_STEP or rise > HIGHEST_STEP:
		return false
	_steps += 1
	_stalled = 0.0
	_way = 0.1
	player.velocity.y = sqrt(2.0 * player.get_gravity().length() * (rise + OVER_STEP))
	_speed = way * WALK
	_push(_speed)
	return true


func _choose_spot() -> void:
	_has_spot = true
	_item_was = item.global_position
	var half := maxf(_carrying._size.x, _carrying._size.z) * 0.5
	var from := (player.global_position - item.global_position) * Vector3(1.0, 0.0, 1.0)
	var toward := from.normalized() if from.length() > 0.03 else player.armature.global_basis.z.normalized()
	var least := INF
	_target = player.global_position
	for away in STANDS:
		for i in SIDES:
			var way := toward.rotated(Vector3.UP, TAU * i / SIDES)
			var spot := item.global_position + way * (away + half)
			var cost := away + _off_corner(way) * CORNER_COST + absf(angle_difference(0.0, TAU * i / SIDES)) * TURN_COST
			if cost >= least:
				continue
			spot.y = _floor_at(spot)
			if is_inf(spot.y):
				continue
			cost += maxf(spot.y - item.global_position.y + _carrying._size.y * 0.5, 0.0) * DEEP_COST
			var stand := Transform3D(player.global_basis, spot + Vector3.UP * HEADROOM)
			if player.test_move(stand, Vector3.ZERO):
				continue
			if player.test_move(Transform3D(player.global_basis, player.global_position + Vector3.UP * HEADROOM), spot - player.global_position):
				cost += BLOCKED_COST
			if cost < least:
				least = cost
				_target = spot
	_yaw = _yaw_to_item(_target)


## 0 straight before one of its faces, 1 before a corner
func _off_corner(way: Vector3) -> float:
	var local := item.global_basis.orthonormalized().inverse() * way
	return 1.0 - (maxf(absf(local.x), maxf(absf(local.y), absf(local.z))) - 0.707) / 0.293


func _floor_at(spot: Vector3) -> float:
	var from := Vector3(spot.x, player.global_position.y + FLOOR_UP, spot.z)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (FLOOR_UP + FLOOR_DOWN), player.collision_mask, [player.get_rid(), item.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else (hit["position"] as Vector3).y


func _yaw_to_item(spot: Vector3) -> float:
	var gap := (item.global_position - spot) * Vector3(1.0, 0.0, 1.0)
	return player.yaw_toward(player.global_position + gap) if gap.length() > 0.05 else _yaw


func _process(delta: float) -> void:
	if _part != Part.PLAY or _going:
		return
	time += delta
	if _doing == Doing.FETCH:
		_take_it()
	else:
		_put_it()
	if _part != Part.PLAY:
		return
	if _locked and time >= _lock:
		_unlock()
	if time >= _clip.length:
		_finish(true)


func _take_it() -> void:
	if not _taken:
		_carrying.share = smoothstep(0.0, DOWN, time)
		_carrying.open = CarryPose.OPEN * (1.0 - smoothstep(DOWN - 0.12, GRAB, time))
		if time < GRAB:
			return
		if _carrying.missed > OUT_OF_REACH:
			_nudge()
			stop()
			return
		_taken = true
		_carrying.open = 0.0
		player.take_in_arms(item, _carrying)
		_dust()
	_carrying.lifted = clampf((time - GRAB - HEFT) / RISE, 0.0, 1.0)


func _put_it() -> void:
	if not _taken:
		_carrying.lifted = 1.0 - clampf(time / LOWER, 0.0, 1.0)
		if time < LOWER:
			return
		_taken = true
		item.stays = _receiver != null
		player.let_go_of_item()
		_dust()
	_carrying.open = CarryPose.OPEN * smoothstep(LOWER, LOWER + 0.12, time)
	_carrying.share = 1.0 - smoothstep(LOWER + 0.06, LOWER + STAND, time)


## It fell where he cannot get to it, so he pokes it out. One still in its first place stays there
func _nudge() -> void:
	if item.freeze:
		return
	var way := (player.global_position - item.global_position) * Vector3(1.0, 0.0, 1.0)
	item.linear_velocity = way.normalized() * NUDGE + Vector3.UP * HOP


func _dust() -> void:
	(player.get_node(^"FootDust") as FootDust).puff(item.global_position + Vector3.DOWN * _carrying._size.y * 0.5, 5, DUST, 0.3, Vector3.ZERO, _carrying._size.x * 0.5)


func _unlock() -> void:
	player.free_look = false
	super()


func _finish(whole: bool) -> void:
	if is_instance_valid(_carrying):
		_carrying.led = false
		if not player.is_holding():
			_carrying.let_go()
	if not whole and _receiver != null and is_instance_valid(item):
		item.stays = false
	_part = Part.OVER
	player.stats.damaged.disconnect(_on_hurt)
	_show_held(true)
	_unlock()
	ended.emit(whole)
	queue_free()
	if whole and is_instance_valid(_receiver) and is_instance_valid(item):
		player.give_lying_item(item, _receiver)

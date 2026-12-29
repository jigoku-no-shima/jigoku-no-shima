## He gallops off into the fog, comes round and charges out of it, fog_charges times in a row.
## The hoofbeats run with him, his eyes light up, and the whole lane is on the ground before he starts.
## The lane locks before he runs, so stepping out of it is always enough
extends State

enum Step { RIDE, BRACE, RUN, SKID }

const RIDE_SPEED := 9.0
const RIDE_SHORTEST := 0.7
const RIDE_LONGEST := 2.6
const RIDE_IN := 0.86
const AHEAD := 0.55
const CLOSEST := 6.5
const VIEW_LEAST := 0.25
const VIEW_MOST := 0.7
const LOCK_BEFORE := 0.3
const PAST := 4.0
const SHORTEST_PAST := 0.5
const SKID := 0.5
const LAST_SKID := 1.1
const LEAD := 0.45
const LANE_TURN := 22.0
const TURN_IN := 260.0

var _running: bool = false
var _elapsed: float = 0.0
var _step: Step = Step.RIDE
var _left: int = 0
var _goal: float = 0.0
var _way: Vector3 = Vector3.FORWARD
var _length: float = 0.0
var _shown: float = 0.0
var _from: Vector3
var _locked: bool = false
var _yaw: float = 0.0

func enter(_previous_state: State) -> void:
	_left = actor.fog_charges
	actor.rest_special(&"Fog")
	actor.start_charge_cooldown()
	actor.fog.eye_of_calm(actor.get_player().global_position, 3.6)
	actor.fog.roll(0.85, 0.5)
	_ride()

func _begin(step: Step) -> void:
	_step = step
	_elapsed = 0.0

func _ride() -> void:
	_begin(Step.RIDE)
	_locked = false
	_goal = _pick_goal()
	actor.look.glow = 0.35
	actor.play_anim(&"run", 0.15, RIDE_SPEED / actor.run_feet_speed)

func _pick_goal() -> float:
	var center: Vector3 = actor.arena_center()
	var player: Vector3 = actor.get_player().global_position
	var camera: Camera3D = actor.get_viewport().get_camera_3d()
	var sees := -camera.global_basis.z if camera != null else player - actor.global_position
	var here := _angle(actor.global_position - center)
	var best := here
	var shortest := INF
	for side: float in [-1.0, 1.0]:
		var toward := sees.rotated(Vector3.UP, side * randf_range(VIEW_LEAST, VIEW_MOST)) * Vector3(1.0, 0.0, 1.0)
		var spot := _on_ring(player - center, toward.normalized())
		var turn := absf(angle_difference(here, _angle(spot)))
		if (spot - (player - center)).length() >= CLOSEST and turn < shortest:
			shortest = turn
			best = _angle(spot)
	if is_inf(shortest):
		best = _angle(center - player)
	return best

func _on_ring(from: Vector3, way: Vector3) -> Vector3:
	var flat := from * Vector3(1.0, 0.0, 1.0)
	var along := flat.dot(way)
	return flat + way * (sqrt(maxf(along * along - flat.length_squared() + _ring() * _ring(), 0.0)) - along)

func _ring() -> float:
	return actor.arena_reach() * RIDE_IN

func _angle(out: Vector3) -> float:
	return atan2(out.x, out.z)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	actor.fog.eye_of_calm(player.global_position, 3.6)
	match _step:
		Step.RIDE:
			_ride_on(player, delta)
		Step.BRACE:
			_aim(player, delta)
		Step.RUN:
			_run()
		Step.SKID:
			actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	if _step == Step.SKID and _elapsed >= (SKID if _left > 0 else LAST_SKID):
		if _left > 0 and not actor.wants_shift():
			_ride()
		else:
			state_machine.change_state(&"Chase")

func _ride_on(player: Node3D, delta: float) -> void:
	var center: Vector3 = actor.arena_center()
	var here := _angle(actor.global_position - center)
	var left := angle_difference(here, _goal)
	var next := here + clampf(left, -AHEAD, AHEAD)
	var spot := center + Vector3(sin(next), 0.0, cos(next)) * _ring()
	var toward: Vector3 = ((spot - actor.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	actor.turn_toward(spot, 540.0, delta)
	var there: bool = actor.horizontal_distance_to(center + Vector3(sin(_goal), 0.0, cos(_goal)) * _ring()) < 1.0
	if not there and actor.can_step_toward(toward):
		actor.velocity.x = lerpf(actor.velocity.x, toward.x * RIDE_SPEED, 0.2)
		actor.velocity.z = lerpf(actor.velocity.z, toward.z * RIDE_SPEED, 0.2)
		actor.gallop()
	else:
		actor.stop_moving()
	var far: bool = actor.horizontal_distance_to(player.global_position) >= CLOSEST - 0.5
	var ready := there and far and _elapsed >= RIDE_SHORTEST
	if not ready and _elapsed < RIDE_LONGEST:
		return
	if _lane_reaches(player):
		_brace()
	elif _elapsed >= RIDE_LONGEST:
		_left -= 1
		if _left > 0:
			_ride()
		else:
			actor.look.glow = 0.0
			state_machine.change_state(&"Chase")

func _lane_reaches(player: Node3D) -> bool:
	var toward: Vector3 = (player.global_position - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	return actor.clear_way(toward.normalized(), toward.length() + PAST) + actor.fog_charge.near_edge + actor.fog_charge.length >= toward.length() + SHORTEST_PAST

func _brace() -> void:
	_begin(Step.BRACE)
	_left -= 1
	actor.look.glow = 1.0
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.restart_anim(&"attackRun", 0.0, 0.2)
	actor.use_attack(actor.fog_charge)
	_yaw = _yaw_to(_heading(actor.get_player()))
	_measure()
	_shown = _length
	actor.marker.show_strip(actor.fog_charge.width, 0.0, _length, actor.fog_brace, actor.fog_brace + _length / actor.fog_run_speed, true, true)
	actor.marker.pin()
	actor.marker.global_rotation.y = _yaw
	actor.hoof()

func _heading(player: Node3D) -> Vector3:
	return player.global_position + actor._player_drift * LEAD

func _yaw_to(spot: Vector3) -> float:
	var toward: Vector3 = spot - actor.global_position
	return atan2(-toward.x, -toward.z)

func _measure() -> void:
	_way = Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	_length = actor.clear_way(_way, actor.horizontal_distance_to(actor.get_player().global_position) + PAST) + actor.fog_charge.near_edge + actor.fog_charge.length

func _aim(player: Node3D, delta: float) -> void:
	actor.stop_moving()
	if not _locked and _elapsed >= actor.fog_brace - LOCK_BEFORE:
		_locked = true
	elif not _locked:
		_yaw = rotate_toward(_yaw, _yaw_to(_heading(player)), deg_to_rad(LANE_TURN) * delta)
		actor.marker.global_rotation.y = _yaw
		_measure()
		actor.marker.set_step(_length - _shown)
	actor.turn_toward(actor.global_position + _way, TURN_IN, delta)
	if _elapsed >= actor.fog_brace:
		actor.rotation.y = _yaw
		_begin(Step.RUN)
		_from = actor.global_position
		_running = true
		actor.restart_anim(&"attackRun", actor.fog_run_speed / actor.charge_speed)
		actor.hitbox.activate()
		actor.play_strike()

func _run() -> void:
	var gone: float = actor.horizontal_distance_to(_from)
	if gone >= _length - actor.fog_charge.near_edge - actor.fog_charge.length or not actor.can_step_toward(_way) or (_elapsed > 0.2 and actor.is_on_wall()):
		_end_run()
		return
	actor.velocity.x = _way.x * actor.fog_run_speed
	actor.velocity.z = _way.z * actor.fog_run_speed

func _end_run() -> void:
	_running = false
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.look.glow = 0.0
	actor.velocity.x *= 0.4
	actor.velocity.z *= 0.4
	actor.play_anim(&"skid", 0.08)
	_begin(Step.SKID)

func threatens(point: Vector3, slack: float) -> bool:
	if _step not in [Step.BRACE, Step.RUN]:
		return false
	var origin: Vector3 = _from if _step == Step.RUN else actor.global_position
	var off := (point - origin) * Vector3(1.0, 0.0, 1.0)
	var along := off.dot(_way)
	var passed: float = actor.horizontal_distance_to(origin) - 0.8 if _step == Step.RUN else 0.0
	return along > passed and along < _length + slack and absf(off.cross(_way).y) < actor.fog_charge.width / 2.0 + slack

func can_break_off() -> bool:
	return _step != Step.RUN

func exit() -> void:
	_running = false
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.look.glow = 0.0

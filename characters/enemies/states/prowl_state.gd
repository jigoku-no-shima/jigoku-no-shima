extends State

const RETARGET_EVERY := 0.4
const DASH_LIMIT := 1.6
const CLOSE_WAIT := 0.2
const ARRIVED := 0.6
const HURRY := 1.5
const TURNED_AWAY := 1.0
const FLANK_REACH := 0.85
const DASH_REACH := 0.5
const LOOK_EVERY := 0.2

var _retarget_wait: float = 0.0
var _wait: float = 0.0
var _open_left: float = 0.0
var _dash_left: float = 0.0
var _turned_left: float = 0.0
var _look_wait: float = 0.0
var _cut_off: bool = false
var _side: float = 1.0
var _plan: EnemyAttack
var _spot: Vector3

func enter(previous_state: State) -> void:
	_retarget_wait = RETARGET_EVERY
	_dash_left = 0.0
	_look_wait = 0.0
	_plan = actor.choose_attack()
	_side = 1.0 if randf() < 0.5 else -1.0
	var time: Vector2 = actor.hurt_wait if previous_state != null and previous_state.name == &"Hurt" else actor.prowl_time
	_wait = randf_range(time.x, time.y)
	_open_left = actor.open_time if previous_state != null and previous_state.name in [&"Attack", &"Feed"] else 0.0
	actor.busy = false

func exit() -> void:
	actor.busy = false

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	_retarget_wait -= delta
	if _retarget_wait <= 0.0:
		_retarget_wait = RETARGET_EVERY
		actor.update_target()

	var target: Node3D = actor.get_target()
	if target == null or actor.distance_to_target() > actor.aggro_range or actor.is_target_safe() or actor.is_far_from_home():
		actor.give_up_chase()
		return

	_wait -= delta
	_open_left -= delta
	_turned_left -= delta
	_look_wait -= delta
	var point := target.global_position
	var gap: float = actor.horizontal_distance_to(point)
	if _look_wait <= 0.0:
		_look_wait = LOOK_EVERY
		_cut_off = not actor.is_level(point) or gap > actor.close_range and not (actor._can_see(target) and actor.has_way(point))
	if _dash_left > 0.0:
		_dash(point, gap, delta)
	elif gap > actor.run_range or _cut_off:
		actor.walk_toward(_approach(point), actor.stats.get_stat(StatNames.MOVE_SPEED))
		_show(&"run", actor.run_anim_speed)
	else:
		_prowl(point, gap)
	actor.move_and_slide()

func _approach(point: Vector3) -> Vector3:
	var turn: float = actor.mate_turn(point)
	if turn == 0.0:
		return actor.spread_point(point)
	var out: Vector3 = (actor.global_position - point) * Vector3(1.0, 0.0, 1.0)
	return point + out.normalized().rotated(Vector3.UP, turn * PI / 3.0) * actor.prowl_range

func _prowl(point: Vector3, gap: float) -> void:
	var in_view: float = actor.view_turn(point)
	var turn: float = in_view if in_view != 0.0 else actor.mate_turn(point)
	if turn != 0.0 and _turned_left <= 0.0:
		_side = turn
	var speed: float = actor.open_speed if _open_left > 0.0 else actor.prowl_speed
	if in_view != 0.0:
		speed = actor.prowl_speed * HURRY
	if not actor.strafe(point, _side, speed):
		_side = -_side
		_turned_left = TURNED_AWAY
	_show(actor.prowl_right if _side > 0.0 else actor.prowl_left, Vector2(actor.velocity.x, actor.velocity.z).length() / actor.prowl_feet_speed)
	if gap <= actor.close_range:
		_wait = minf(_wait, CLOSE_WAIT)
	if _wait > 0.0 or _open_left > 0.0 or not actor.is_my_turn() or not actor.is_level(point):
		return
	if _plan.dash_side <= 0.0 and gap < _plan.min_distance or gap <= actor.close_range:
		_plan = actor.choose_attack(gap)
	if _plan == null:
		_plan = actor.choose_attack()
		return
	actor.busy = true
	if _plan.dash_side > 0.0 or gap > _plan.max_distance:
		_dash_left = DASH_LIMIT
		actor.play_sound(actor.dash_sound)
		_spot = (actor.global_position - point) * Vector3(1.0, 0.0, 1.0)
		_spot = _spot.normalized().rotated(Vector3.UP, _side * deg_to_rad(_plan.dash_side)) * _plan.max_distance * (FLANK_REACH if _plan.dash_side > 0.0 else DASH_REACH)
	else:
		_strike()

func _dash(point: Vector3, gap: float, delta: float) -> void:
	_dash_left -= delta
	var there: bool = gap <= _plan.max_distance and (_plan.dash_side <= 0.0 or actor.horizontal_distance_to(point + _spot) < ARRIVED)
	if there:
		actor.stop_moving()
		actor.face_toward(point)
	else:
		actor.walk_toward(point + _spot, actor.dash_speed)
	_show(actor.dash_anim, actor.dash_anim_speed)
	if there and actor.can_turn_to(_plan) and actor.is_level(point):
		_strike()
	elif _dash_left <= 0.0:
		_wait = CLOSE_WAIT
		_plan = actor.choose_attack()
		actor.busy = false

func _strike() -> void:
	actor.use_attack(_plan)
	state_machine.change_state(&"Attack")
	actor.busy = true

func _show(anim: StringName, speed: float) -> void:
	if actor.is_moving():
		actor.play_anim(anim, 0.15, speed)
	else:
		actor.play_anim(&"idle")

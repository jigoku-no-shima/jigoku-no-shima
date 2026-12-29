extends State

const COME_CLOSER := 0.9
const TOO_CLOSE := 0.95
const SLOWEST := 1.0
const EAGER := 1.1
const LEFT_BEHIND := 2.0
const ASIDE := 1.3
const UNSEEN := 0.4
const CALL := 1.7
const LEAVES := 1.0
const CALL_AGAIN := Vector2(7.0, 11.0)

var _standing := false
var _apart := 0.0
var _hidden := 0.0
var _calling := 0.0
var _call_in := 0.0

func enter(_previous_state: State) -> void:
	_standing = false
	_apart = 0.0
	_calling = 0.0

func physics_update(delta: float) -> void:
	if actor.update_hop(delta):
		return
	actor.apply_gravity(delta)

	if not actor.following:
		state_machine.change_state(&"Return")
		return
	var player: Player = actor.get_player()
	if player == null:
		actor.stop_moving()
		actor.move_and_slide()
		return

	if actor.stagger_left > 0.0:
		actor.stagger_left -= delta
		var keep := exp(-actor.knockback_friction * delta)
		actor.velocity.x *= keep
		actor.velocity.z *= keep
		actor.move_and_slide()
		return

	if actor.sees_home():
		var still: float = actor.way_to(actor.rescued_spot.global_position)
		if still < EscortNPC.HOME_IN_SIGHT * 1.6:
			actor.go_along(actor.homecoming_speed, delta)
			actor.move_and_slide()
			return

	var goal: Vector3 = actor.shelter_from_foes(player.global_position)
	var left: float = actor.way_to(goal)
	var flat: float = actor.horizontal_distance_to(goal)
	var reachable: bool = actor.way_arrives(goal)
	var near: bool = flat <= actor.follow_distance and absf(player.global_position.y - actor.global_position.y) < 1.6
	if near or (not reachable and left < 0.4):
		if not _standing:
			actor.look_up()
		_standing = true
	elif flat > actor.follow_distance + COME_CLOSER or left > actor.follow_distance + 3.0:
		_standing = false

	var pushed := (actor.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	var going := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if _calls(left, going, delta):
		actor.slow_down(delta)
		actor.look_up()
		actor.turn_to(actor.yaw_to(player.global_position), 0.0, 0.0)
	elif pushed.length() < ASIDE and going.length() > 0.5 and going.dot(pushed) > 0.0 or pushed.length() < TOO_CLOSE * 0.6:
		_make_room(player, pushed, going, delta)
	elif _standing:
		actor.slow_down(delta)
		actor.watch_the_way(delta)
	else:
		var hero := going.length()
		var speed: float = clampf(maxf(hero, SLOWEST) + (left - actor.follow_distance - COME_CLOSER) * EAGER, SLOWEST, actor.catch_up_speed)
		actor.go_along(minf(speed, sqrt(2.0 * EscortNPC.BRAKE * maxf(left - actor.follow_distance * 0.8, 0.05)) + 0.3), delta)
	actor.move_and_slide()

	_apart = _apart + delta if (not reachable and flat > 4.0) or left > actor.warp_distance or flat > actor.warp_distance else 0.0
	_hidden = _hidden + delta if _apart > LEFT_BEHIND and not actor.is_seen(actor.global_position) else 0.0
	if _hidden > UNSEEN and actor.catch_up_unseen():
		_apart = 0.0
		_hidden = 0.0

## Falls behind a player who keeps going, so calls after him. True while standing for it
func _calls(left: float, going: Vector3, delta: float) -> bool:
	_calling = maxf(_calling - delta, 0.0)
	_call_in = maxf(_call_in - delta, 0.0)
	var way: Vector3 = (actor.get_player().global_position - actor.global_position) * Vector3(1.0, 0.0, 1.0)
	if _call_in <= 0.0 and maxf(left, way.length()) > actor.call_distance and going.dot(way.normalized()) > LEAVES:
		_call_in = randf_range(CALL_AGAIN.x, CALL_AGAIN.y)
		actor.call_after_him()
		if actor.stops_to_call and actor.foe_near(actor.global_position) == null:
			_calling = CALL
	return _calling > 0.0

func _make_room(player: Player, pushed: Vector3, going: Vector3, delta: float) -> void:
	var way := going if going.length() > 0.5 else pushed
	var side := way.normalized().cross(Vector3.UP)
	if side.dot(pushed) < 0.0:
		side = -side
	actor.step_aside(side, delta)
	actor.turn_to(actor.yaw_to(player.global_position), 0.0, 0.0)

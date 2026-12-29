## Chases the player around the boss's area, rushing when they are far, and resets to its spawn once
## they have been out of it for the boss's leave_grace. Attacks when close or when an attack that
## reaches from the chase fits the distance, and charges from mid range when the charge is ready.
## A boss with space_time first backs off after each attack and stands facing the player, and
## turns on the spot instead of running into a player already in reach.
## Steps round to cut off a player who circles it at a sprint
extends State

## Smallest change in run clip speed worth applying
const ANIM_SPEED_STEP := 0.1
const TURN_RATE := 360.0
const BACK_SPEED := 0.6
const SHORTEST_STAND := 0.3
const CUT_OFF_SPEED := 0.4
const FASTEST_WALK := 1.5
const TURNS_FROM := 50.0
const TURNED := 12.0
const SPOT_TURN := 240.0

var _anim_speed: float = 0.0
var _walking: bool = false
var _wait: float = 0.0
var _backing: bool = false
var _turns: bool = false

func enter(previous_state: State) -> void:
	_anim_speed = 0.0
	_turns = false
	_wait = actor.space_wait() if previous_state != null and previous_state.name in [&"Attack", &"Charge"] else 0.0
	_backing = _wait > 0.0
	if not _backing:
		_update_run_anim(actor.stats.get_stat(StatNames.MOVE_SPEED))

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	var distance: float = actor.distance_to_player()
	if _wait > 0.0:
		_wait -= delta
		_give_room(player, distance, delta)
		return
	if actor.wants_cut_off():
		_cut_off(delta)
		return
	if actor.space_time > 0.0 and distance <= actor.attack_range:
		_stand(player, delta)
	elif _turns_first(player):
		_stand(player, delta, SPOT_TURN)
	else:
		var speed: float = actor.chase_speed(distance)
		actor.move_toward_point(player.global_position, speed)
		actor.move_and_slide()
		_update_run_anim(speed)
		if actor.touches_player():
			actor.turn_toward(player.global_position, actor.touch_turn_rate, delta)

	if actor.attack_reaches(distance):
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	elif actor.wants_charge(distance):
		state_machine.change_state(actor.gap_closer())

## Far out of his way he turns round first and walks then. Beside a player he cannot walk into he turns on the spot too
func _turns_first(player: Node3D) -> bool:
	_turns = actor._angle_to(player.global_position) > (TURNED if _turns else TURNS_FROM)
	return _turns or (actor.touch_turn_rate > 0.0 and actor.touches_player())

func _give_room(player: Node3D, distance: float, delta: float) -> void:
	var back: Vector3 = actor.global_basis.z
	var blocked: bool = actor.is_on_wall() and actor.get_wall_normal().dot(back) < -0.5
	var far_enough: bool = distance >= actor.space_distance and _wait > SHORTEST_STAND
	if far_enough or blocked or not actor.can_step_toward(back):
		_backing = false
	if not _backing:
		_stand(player, delta)
		return
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED) * BACK_SPEED
	actor.turn_toward(player.global_position, TURN_RATE, delta)
	actor.velocity.x = lerpf(actor.velocity.x, back.x * speed, actor.LERP_VAL)
	actor.velocity.z = lerpf(actor.velocity.z, back.z * speed, actor.LERP_VAL)
	actor.move_and_slide()
	_update_run_anim(-speed)

func _cut_off(delta: float) -> void:
	var point: Vector3 = actor.cut_off_point()
	var ahead: Vector3 = -actor.global_basis.z
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED) * CUT_OFF_SPEED if actor.can_step_toward(ahead) else 0.0
	actor.turn_toward(point, TURN_RATE, delta)
	actor.velocity.x = lerpf(actor.velocity.x, ahead.x * speed, actor.LERP_VAL)
	actor.velocity.z = lerpf(actor.velocity.z, ahead.z * speed, actor.LERP_VAL)
	actor.move_and_slide()
	_update_run_anim(speed)
	if actor.is_aimed_at(point):
		state_machine.change_state(actor.start_cut_off())

func _stand(player: Node3D, delta: float, rate: float = TURN_RATE) -> void:
	actor.turn_toward(player.global_position, rate, delta)
	actor.stop_moving()
	actor.move_and_slide()
	_anim_speed = 0.0
	actor.play_anim(&"idle")

## Keeps the feet matched to the ground speed
func _update_run_anim(speed: float) -> void:
	var walking: bool = actor.walk_feet_speed > 0.0 and absf(speed) <= actor.walk_feet_speed * FASTEST_WALK
	var wanted: float = speed / maxf(actor.walk_feet_speed if walking else actor.run_feet_speed, 0.1)
	if walking != _walking or absf(wanted - _anim_speed) >= ANIM_SPEED_STEP:
		_walking = walking
		_anim_speed = wanted
		actor.play_anim(&"walk" if walking else &"run", 0.15, wanted)

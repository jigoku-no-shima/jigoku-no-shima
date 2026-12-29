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

var _anim_speed: float = 0.0
var _wait: float = 0.0
var _backing: bool = false

func enter(previous_state: State) -> void:
	_anim_speed = 0.0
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
	else:
		var speed: float = actor.chase_speed(distance)
		actor.move_toward_point(player.global_position, speed)
		actor.move_and_slide()
		_update_run_anim(speed)

	if actor.attack_reaches(distance):
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	elif actor.wants_charge(distance):
		state_machine.change_state(actor.gap_closer())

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

func _stand(player: Node3D, delta: float) -> void:
	actor.turn_toward(player.global_position, TURN_RATE, delta)
	actor.stop_moving()
	actor.move_and_slide()
	_anim_speed = 0.0
	actor.play_anim(&"idle")

## Keeps the feet matched to the ground speed
func _update_run_anim(speed: float) -> void:
	var wanted: float = speed / maxf(actor.run_feet_speed, 0.1)
	if absf(wanted - _anim_speed) >= ANIM_SPEED_STEP:
		_anim_speed = wanted
		actor.play_anim(&"run", 0.15, wanted)

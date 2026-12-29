extends "res://characters/enemies/boss/arena_chase_state.gd"

const TURNS_AWAY := 0.6

var _side: float = 1.0
var _turned: float = 0.0

func enter(previous_state: State) -> void:
	super(previous_state)
	_side = 1.0 if randf() < 0.5 else -1.0
	_turned = 0.0
	if previous_state != null and previous_state.name in [&"Wall", &"Break", &"Lash", &"Pounce", &"Stunned"]:
		_wait = actor.space_wait() / 2.0

func physics_update(delta: float) -> void:
	if actor.wants_break():
		state_machine.change_state(&"Break")
		return
	if actor.get_player() != null and not actor.player_gone():
		if actor.wants_flood() and actor.is_on_floor():
			state_machine.change_state(&"Wall" if actor.pick_wall() != null else &"Flood")
			return
		if _wait <= 0.0:
			for move: Array in [[actor.wants_wall, &"Wall"], [actor.wants_lash, &"Lash"], [actor.wants_pounce, &"Pounce"]]:
				if move[0].call():
					state_machine.change_state(move[1])
					return
	super(delta)

func _turns_first(_player: Node3D) -> bool:
	return false

func _give_room(player: Node3D, distance: float, delta: float) -> void:
	_prowl(player, distance, delta)

func _stand(player: Node3D, delta: float, _rate: float = TURN_RATE) -> void:
	_prowl(player, actor.space_distance, delta)

func _prowl(player: Node3D, distance: float, delta: float) -> void:
	actor.turn_toward(player.global_position, TURN_RATE, delta)
	var toward: Vector3 = ((player.global_position - actor.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	_turned -= delta
	var way: Vector3 = (toward.cross(Vector3.UP) * _side + toward * clampf(distance - actor.space_distance, -1.0, 1.0)).normalized()
	if _turned <= 0.0 and (actor.is_on_wall() or not actor.can_step_toward(way)):
		_side = -_side
		_turned = TURNS_AWAY
	var speed: float = actor.prowl_speed * actor.attack_rate()
	actor.velocity.x = lerpf(actor.velocity.x, way.x * speed, actor.LERP_VAL)
	actor.velocity.z = lerpf(actor.velocity.z, way.z * speed, actor.LERP_VAL)
	actor.move_and_slide()
	_anim_speed = 0.0
	if actor.is_moving():
		actor.play_anim(&"prowl_r" if _side > 0.0 else &"prowl_l", 0.2, speed / actor.prowl_feet_speed)
	else:
		actor.play_anim(&"idle", 0.2)

func _update_run_anim(speed: float) -> void:
	if actor.sits_in_tub() and actor.wants_lash():
		return
	var feet: float = actor.crawl_feet_speed if actor.broken else actor.run_feet_speed
	var wanted: float = speed / feet
	if absf(wanted - _anim_speed) >= ANIM_SPEED_STEP:
		_anim_speed = wanted
		actor.play_anim(&"crawl" if actor.broken else &"run", 0.15, wanted)

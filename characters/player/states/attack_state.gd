extends State

const TRAIL_LEAD := 0.015
const HIT_TAIL := 0.034

var _time_left: float = 0.0
var _queued: bool = false
var _hit_started: bool = false
var _struck: bool = false
var _hit_ended: bool = false
var _trail_started: bool = false
var _sounded: bool = false
var _step: Vector3 = Vector3.ZERO
var _drawn: bool = false
var _chain_until: int = 0

func enter(_previous_state: State) -> void:
	_start_swing(Engine.get_physics_frames() < _chain_until)
	_chain_until = 0

func handle_input(event: InputEvent) -> void:
	if actor.quick_combat:
		var pressed: StringName = actor.remember(event)
		if pressed != &"":
			_queued = pressed == &"attack"
	elif event.is_action_pressed("attack") and not actor.holds_food():
		_queued = true

func physics_update(delta: float) -> void:
	if actor.is_hit_stopped():
		return
	actor.apply_gravity(delta)
	var elapsed: float = actor.attack_duration - _time_left
	if _step != Vector3.ZERO and elapsed >= actor.attack_hit_start:
		_step = Vector3.ZERO
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	if _step != Vector3.ZERO:
		actor.velocity.x = _step.x
		actor.velocity.z = _step.z
	else:
		actor.apply_movement(Vector3.ZERO, actor.walk_speed())
	actor.move_and_slide()
	_time_left -= delta
	elapsed = actor.attack_duration - _time_left

	var draw_time: float = actor.attack_step.draw_time
	if not _drawn and draw_time > 0.0 and elapsed >= draw_time:
		_drawn = true
		actor.equipment.set_drawn(true)
	if not _sounded and elapsed >= actor.swing_sound_start():
		_sounded = true
		actor.slash_effect.play()
	if not _trail_started and elapsed >= actor.attack_hit_start - TRAIL_LEAD:
		_trail_started = true
		actor.start_trail()

	if not _hit_started and elapsed >= lerpf(actor.attack_hit_start, actor.attack_hit_end, actor.attack_step.contact):
		_hit_started = true
		actor.hitbox.activate()
		if actor.attack_step.thrust:
			actor.pierce_air()
	if not _struck and elapsed >= actor.attack_hit_end:
		_struck = true
		actor.slash_effect.end_trails()
		if actor.attack_step.slam:
			actor.slam_ground()
	if _struck and not _hit_ended and elapsed >= actor.attack_hit_end + HIT_TAIL:
		_hit_ended = true
		actor.hitbox.deactivate()

	if _hit_ended and elapsed >= actor.chain_time() and _queued and not actor.holds_food() and not actor.is_holding() and actor.stats.try_spend_stamina(actor.swing_stamina_cost()):
		_start_swing(true)
	elif _hit_ended and not _queued and actor.cancel_swing():
		return
	elif _time_left <= 0.0:
		if actor.keeps_chain():
			_chain_until = Engine.get_physics_frames() + int(actor.chain_grace * Engine.physics_ticks_per_second)
		state_machine.change_state(&"Idle")

func exit() -> void:
	actor.hitbox.deactivate()
	actor.slash_effect.end_trails()
	actor.stop_attack()
	actor.equipment.set_drawn(false)
	actor.settle_weapon()
	_step = Vector3.ZERO

func _start_swing(chained: bool) -> void:
	actor.settle_weapon()
	if actor.lock_on.is_locked():
		actor.armature.rotation.y = actor.yaw_toward(actor.lock_on.get_aim_point())
	elif actor.quick_combat and actor.get_move_direction() != Vector3.ZERO:
		actor.armature.rotation.y = actor.yaw_toward(actor.global_position + actor.get_move_direction())
	else:
		actor.armature.rotation.y = actor.spring_arm_pivot.rotation.y
	actor.play_attack(chained)
	_step = actor.lock_on.step_velocity(actor.attack_hit_start)
	_time_left = actor.attack_duration
	_queued = false
	actor.forget()
	_hit_started = false
	_struck = false
	_hit_ended = false
	_trail_started = false
	_sounded = false
	_drawn = actor.attack_step.draw_time <= 0.0
	if _drawn:
		actor.equipment.set_drawn(true)
	actor.hitbox.deactivate()

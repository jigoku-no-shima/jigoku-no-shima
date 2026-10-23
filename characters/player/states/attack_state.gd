extends State

var _time_left: float = 0.0
var _queued: bool = false
var _hit_started: bool = false
var _hit_ended: bool = false
var _lunge: Vector3 = Vector3.ZERO

func enter(_previous_state: State) -> void:
	_start_swing()

func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_queued = true

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var elapsed: float = actor.attack_duration - _time_left
	if _lunge != Vector3.ZERO and elapsed < actor.attack_hit_start:
		actor.velocity.x = _lunge.x
		actor.velocity.z = _lunge.z
	else:
		actor.apply_movement(Vector3.ZERO, actor.walk_speed)
	actor.update_run_blend()
	actor.move_and_slide()
	_time_left -= delta
	elapsed = actor.attack_duration - _time_left

	if not _hit_started and elapsed >= actor.attack_hit_start:
		_hit_started = true
		actor.hitbox.activate()
		if actor.is_armed():
			actor.slash_effect.play()
		# Locked on: the hit lands no matter what the hitbox is touching
		actor.lock_on.land_assured_hit(actor.hitbox)
	if _hit_started and not _hit_ended and elapsed >= actor.attack_hit_end:
		_hit_ended = true
		actor.hitbox.deactivate()

	if _time_left <= actor.combo_window and _queued and actor.stats.try_spend_stamina(actor.attack_stamina_cost):
		_start_swing()
	elif _time_left <= 0.0:
		state_machine.change_state(&"Idle")

func exit() -> void:
	actor.hitbox.deactivate()
	_lunge = Vector3.ZERO

func _start_swing() -> void:
	if actor.lock_on.is_locked():
		actor.armature.rotation.y = actor.yaw_toward(actor.lock_on.get_aim_point())
	else:
		actor.armature.rotation.y = actor.spring_arm_pivot.rotation.y
	_lunge = actor.lock_on.lunge_velocity(actor.attack_hit_start)
	actor.play_attack()
	_time_left = actor.attack_duration
	_queued = false
	_hit_started = false
	_hit_ended = false
	actor.hitbox.deactivate()

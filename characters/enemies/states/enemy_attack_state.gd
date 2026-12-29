extends State

var _elapsed: float = 0.0
var _hit_active: bool = false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_hit_active = false
	actor.play_anim(actor.attack_anim)
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	var target: Node3D = actor.get_target()
	if target != null and _elapsed >= actor.attack_hit_end:
		actor.face_toward(target.global_position)
	actor.move_and_slide()
	_elapsed += delta
	
	if not _hit_active and _elapsed >= actor.attack_hit_start and _elapsed < actor.attack_hit_end:
		_hit_active = true
		actor.hitbox.activate()
	elif _hit_active and _elapsed >= actor.attack_hit_end:
		_hit_active = false
		actor.hitbox.deactivate()		
	if _elapsed >= actor.attack_duration + actor.attack_cooldown:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.hitbox.deactivate()

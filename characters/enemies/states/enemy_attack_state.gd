extends State

var _time_left: float = 0.0
var _swinging: bool = false

func enter(_previous_state: State) -> void:
	_time_left = actor.attack_duration + actor.attack_cooldown
	_swinging = true
	actor.hitbox.activate()
	actor.play_anim(&"attack")
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_time_left -= delta
	
	if _swinging and _time_left <= actor.attack_cooldown:
		_swinging = false
		actor.hitbox.deactivate()
		
	if _time_left <= 0.0:
		state_machine.change_state(&"Chase")

func exit() -> void:
	actor.hitbox.deactivate()

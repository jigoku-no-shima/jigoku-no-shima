extends State

const MOST_CLIMB := 0.5
	
func enter(_previous_state: State) -> void:
	actor.velocity.y = actor.jump_velocity()
	_clear_slope()
	actor.play_jump_sound()
	
func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var air_speed : float = actor.run_speed() if actor.wants_run() and actor.stats.current_stamina > 0.0 else actor.walk_speed()
	actor.apply_movement(actor.get_move_direction(), air_speed)
	actor.move_and_slide()
	
	if actor.velocity.y <= 0.0 or actor.is_on_floor():
		state_machine.change_state(&"Fall")

## Uphill he would run into the slope before he is off the ground
func _clear_slope() -> void:
	if not actor.is_on_floor():
		return
	var slope: Vector3 = actor.get_floor_normal()
	var climb: float = -(actor.velocity.x * slope.x + actor.velocity.z * slope.z) / slope.y
	var most: float = actor.velocity.y * MOST_CLIMB
	if climb > most:
		actor.velocity.x *= most / climb
		actor.velocity.z *= most / climb

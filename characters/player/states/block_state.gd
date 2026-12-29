extends State
## Hold to block, slow walk, guard pose on upper body, guard_damage_share of damage gets through
## Drains stamina while held and per blocked hit; heavy attacks break through

var _tap_left: float = 0.0

func enter(_previous_state: State) -> void:
	_tap_left = 0.0 if Input.is_action_pressed("block") else actor.block_tap_time
	actor.set_blocking(true)
	
func exit() -> void:
	actor.set_blocking(false)
	
func handle_input(event: InputEvent) -> void:
	if actor.remember(event) == &"dodge":
		actor.act_early()

func physics_update(delta: float) -> void:
	actor.hurtbox.parry_active = actor.is_parry_open()
	actor.hurtbox.damage_multiplier = actor.guard_damage_share()
	actor.apply_gravity(delta)
	actor.apply_movement(actor.get_move_direction(), actor.block_speed())
	actor.move_and_slide()
	_tap_left -= delta
	
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	elif (not Input.is_action_pressed("block") and _tap_left <= 0.0) or actor.is_holding():
		state_machine.change_state(&"Idle")
	elif not actor.stats.try_spend_stamina(actor.block_stamina_per_second * delta):
		state_machine.change_state(&"Idle")

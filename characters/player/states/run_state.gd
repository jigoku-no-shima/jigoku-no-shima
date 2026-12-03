extends State

func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		state_machine.change_state(&"Jump")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var direction : Vector3 = actor.get_move_direction()
	actor.apply_movement(direction, actor.run_speed())
	actor.update_run_blend()
	actor.move_and_slide()
	
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	elif Input.is_action_pressed("block") and actor.can_block():
		state_machine.change_state(&"Block")
	elif Input.is_action_just_pressed("attack") and actor.holds_food():
		actor.eat_held()
	elif Input.is_action_just_pressed("attack") and not actor.is_holding() and actor.stats.try_spend_stamina(actor.swing_stamina_cost()):
		state_machine.change_state(&"Attack")
	elif direction == Vector3.ZERO:
		state_machine.change_state(&"Idle")
	elif not actor.wants_run():
		state_machine.change_state(&"Walk")
	elif not actor.stats.try_spend_stamina(actor.run_stamina_per_second * delta):
		actor.stop_running()
		state_machine.change_state(&"Walk")

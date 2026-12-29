extends State

func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and actor.is_on_floor():
		state_machine.change_state(&"Jump")
	elif actor.is_new_press(event, &"attack") and actor.holds_food():
		actor.eat_held()
	elif actor.quick_combat:
		if actor.remember(event):
			actor.act_early()
	elif actor.is_new_press(event, &"attack") and not actor.is_holding() and actor.stats.try_spend_stamina(actor.swing_stamina_cost()):
		state_machine.change_state(&"Attack")

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(Vector3.ZERO, actor.walk_speed())
	actor.move_and_slide()
	
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	elif actor.act_early():
		return
	elif Input.is_action_pressed("block") and actor.can_block():
		state_machine.change_state(&"Block")
	elif actor.get_move_direction() != Vector3.ZERO:
		state_machine.change_state(&"Walk")

## Chases the player around the boss's area, rushing when they are far, and walks home once
## they have been out of it for the boss's leave_grace. Attacks when close, and charges from
## mid range when the charge is ready
extends State

## Smallest change in run clip speed worth applying
const ANIM_SPEED_STEP := 0.1

var _anim_speed: float = 0.0

func enter(_previous_state: State) -> void:
	_anim_speed = 0.0
	_update_run_anim(actor.stats.get_stat(StatNames.MOVE_SPEED))

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	var distance: float = actor.distance_to_player()
	var speed: float = actor.chase_speed(distance)
	actor.move_toward_point(player.global_position, speed)
	actor.move_and_slide()
	_update_run_anim(speed)

	if distance <= actor.attack_range and actor.has_melee_attacks():
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	elif actor.wants_charge(distance):
		state_machine.change_state(actor.gap_closer())

## Keeps the feet matched to the ground speed
func _update_run_anim(speed: float) -> void:
	var wanted: float = speed / maxf(actor.run_feet_speed, 0.1)
	if absf(wanted - _anim_speed) >= ANIM_SPEED_STEP:
		_anim_speed = wanted
		actor.play_anim(&"run", 0.15, wanted)

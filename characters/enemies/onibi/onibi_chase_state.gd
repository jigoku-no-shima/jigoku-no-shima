extends State

const FLEE_SECONDS := 2.5
const TURN_BACK := 1.0
const PATIENCE := 2.5

var _flee_left: float = 0.0
var _side: float = 1.0
var _side_left: float = 0.0
var _waited: float = 0.0
var _fleeing: bool = false

func enter(_previous_state: State) -> void:
	_flee_left = FLEE_SECONDS
	_waited = 0.0
	_fleeing = false
	_side = 1.0 if randf() < 0.5 else -1.0
	_side_left = randf_range(actor.prowl_time.x, actor.prowl_time.y)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null:
		state_machine.change_state(&"Idle")
		return
	if actor.player_calms_enemies():
		actor.give_up_chase()
		return
	var distance: float = actor.distance_to_player()
	if distance > actor.aggro_range or actor.is_player_safe() or actor.is_far_from_home():
		actor.give_up_chase()
		return
	var point := player.global_position
	var speed: float = actor.stats.get_stat(StatNames.MOVE_SPEED)
	var sees: bool = actor.can_see_player()
	actor.try_dodge()
	var spent: bool = actor.reload_left > 0.0
	var fleeing: bool = sees and not spent and distance < actor.keep_min and _flee_left > 0.0 and actor.find_retreat(point)
	if fleeing and not _fleeing and not actor.is_dodging():
		actor.play_sound(actor.dash_sound)
	_fleeing = fleeing
	if actor.is_dodging():
		actor.dodge()
	elif fleeing:
		_flee_left -= delta
		actor.walk_toward(actor.retreat_spot, speed)
	elif distance > actor.keep_max or not sees:
		actor.walk_toward(point, speed)
	else:
		_circle(point, spent, delta)
	actor.move_and_slide()
	if not sees or fleeing or distance > actor.keep_max or actor.is_dodging() or spent:
		return
	_waited += delta
	if actor.is_my_turn() or _waited > PATIENCE:
		state_machine.change_state(&"Attack")

func _circle(point: Vector3, spent: bool, delta: float) -> void:
	_side_left -= delta
	var turn: float = actor.mate_turn(point)
	if _side_left <= 0.0:
		_side = turn if turn != 0.0 else -_side
		_side_left = randf_range(actor.prowl_time.x, actor.prowl_time.y)
	var gap: float = actor.horizontal_distance_to(point)
	if not actor.strafe(point, _side, actor.open_speed if spent else actor.prowl_speed, gap if spent else actor.prowl_range):
		_side = -_side
		_side_left = TURN_BACK

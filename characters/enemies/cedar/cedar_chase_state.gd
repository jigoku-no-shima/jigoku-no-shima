## Chases the player around the arena, walking slowly while he rests between attacks,
## strikes from afar when they stay away, and resets to its spawn once they have been out of the arena
## for the boss's leave_grace
extends State

const STALK_SPEED := 1.4
const STALK_GAP := 2.3
const WALK_FEET := 0.9
const SHIFT_SPEED := 2.8
const SHIFT_STEP := 3.5
const FACE_AGAIN := 0.3
const TURNS_FROM := 50.0
const TURNED := 12.0

var _clip: StringName
var _moves_off: bool = false
var _goal: Vector3
var _turns: bool = false

func enter(_previous_state: State) -> void:
	actor.meet_again()
	_clip = &""
	_turns = false
	_moves_off = actor.resting > 0.0 and actor.distance_to_player() < STALK_GAP + 0.9
	if _moves_off:
		_pick_goal()

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	if actor.wants_shift():
		state_machine.change_state(&"Shift")
		return
	var distance: float = actor.distance_to_player()
	var speed: float = actor.move_speeds[actor.phase - 1]
	if _moves_off and actor.resting > FACE_AGAIN:
		actor.move_toward_point(_goal, SHIFT_SPEED)
		_play(&"run", actor.run_anim_speed * SHIFT_SPEED / actor.move_speeds[0])
	elif _turns_first(player):
		actor.stop_moving()
		actor.turn_toward(player.global_position, actor.TURN_PACE * 1.4, delta)
		_play(&"idle", 1.0)
	elif actor.resting > 0.0 and distance <= actor.far_distance:
		if distance > STALK_GAP:
			actor.move_toward_point(player.global_position, STALK_SPEED)
			_play(&"walk", STALK_SPEED / WALK_FEET)
		else:
			actor.stop_moving()
			actor.turn_toward(player.global_position, actor.TURN_PACE, delta)
			_play(&"idle", 1.0)
	else:
		actor.move_toward_point(player.global_position, speed)
		_play(&"run", actor.run_anim_speed * speed / actor.move_speeds[0])
	actor.move_and_slide()

	if actor.resting <= 0.0 and distance <= actor.attack_range:
		if not actor.lined_up(delta):
			_play(&"idle", 1.0)
			return
		actor.choose_melee_attack()
		state_machine.change_state(&"Attack")
	elif actor.wants_far_attack(delta):
		if not actor.lined_up(delta):
			_play(&"idle", 1.0)
			return
		actor.choose_far_attack()
		state_machine.change_state(&"Attack")

func _turns_first(player: Node3D) -> bool:
	_turns = not actor._faces(player.global_position, TURNED if _turns else TURNS_FROM)
	return _turns

func _play(clip: StringName, speed: float) -> void:
	if clip != _clip:
		_clip = clip
		actor.play_anim(clip, 0.2, speed)

func _pick_goal() -> void:
	var toward: Vector3 = actor.get_player().global_position - actor.global_position
	var side := (toward * Vector3(1.0, 0.0, 1.0)).normalized().rotated(Vector3.UP, PI / 2.0) * SHIFT_STEP
	var center: Vector3 = actor.arena_center()
	var left: Vector3 = actor.global_position + side
	var right: Vector3 = actor.global_position - side
	var nearer := left.distance_to(center) < right.distance_to(center)
	_goal = left if nearer == (randf() < 0.8) else right

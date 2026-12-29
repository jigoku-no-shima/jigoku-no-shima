extends State

const STRIDE := 4.6
const LONGEST_WALK := 2.6
const SETS_OFF := 0.5
const BEFORE_CAGE := 1.31
const AIM := deg_to_rad(12.3)
const LOOK_UP := 0.6
const GRIP_AT := 0.84
const CREAK_AT: Array[float] = [1.2, 1.8]
const TEAR_AT := 1.98
const HOLD_AT := 2.3
const TAKE_AT := 2.94
const LIFT_AT := 3.12
const FLING_AT := 3.5
const WRECK_TIME := 4.25
const TURN_TILL := 1.35
const WHOOSH_AT: Array[float] = [1.2, 1.85, 2.6]
const KINDLE_AT := 3.95
const BURST_AT := 4.6
const SCRAPES: Array[float] = [5.62, 5.94]
const IGNITE_TIME := 6.5
const RAGES := [&"rages/rage", &"rages/rage_drag"]
const RAGE_TIME: Array[float] = [2.95, 2.4]
const BREATHS: Array[Array] = [[0.32, 1.12], [0.28, 0.8]]
const STAMPS: Array[Array] = [[1.7, 0.7], [2.24, 1.0]]
const TEARS_AT_CHAIN := 1.78

var _elapsed := 0.0
var _walked := 0.0
var _cage: Node3D
var _arrived := false
var _hold := 0.0
var _cues: Array[Array] = []
var _raging := false

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_walked = 0.0
	_hold = 0.0
	_arrived = true
	_cage = null
	actor.enter_phase(actor.phase + 1)
	actor.hurtbox.ignores_hits = true
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	_raging = true
	actor.open_scene()
	var number: int = actor.phase - 2
	actor.play_anim(RAGES[number], 0.25)
	_cues = []
	for at: float in BREATHS[number]:
		_cues.append([at, actor.snort])
	if number == 0:
		for blow in STAMPS:
			_cues.append([blow[0], actor.stamp.bind(blow[1])])
	else:
		_cues.append([TEARS_AT_CHAIN, actor.tear_at_chain])
	actor.clear_hero(actor.global_position)

func _set_out() -> void:
	_raging = false
	_elapsed = 0.0
	var filmed: bool = actor.in_scene()
	if actor.phase == 2:
		_cage = actor.nearest_cage()
		_arrived = _cage == null or filmed
		_cues = [[GRIP_AT, actor.grip_cage.bind(_cage)], [TEAR_AT, actor.tear_cage], [TEAR_AT, actor.loosen_cages], [TAKE_AT, actor.take_cage], [LIFT_AT, actor.lift_cage], [FLING_AT, actor.fling_cage]]
		for at in CREAK_AT:
			_cues.append([at, actor.creak])
		if filmed and _cage != null:
			var there: Vector3 = actor.place_at_cage(_cage, BEFORE_CAGE)
			var off: Vector3 = there - _cage.global_position
			actor.jump_to(there, atan2(off.x, off.z) - AIM)
			_hold = maxf(actor.watch_wreck(_cage) - (HOLD_AT - TEAR_AT), 0.0)
		_go(&"wreck")
	else:
		if filmed and not actor.has_round_room():
			actor.jump_to(actor.middle(), actor.rotation.y)
		_arrived = actor.has_round_room() or filmed
		_cues = [[0.0, actor.aim_smash], [0.0, actor.swing_cage], [GozuBoss.FURY_FROM, actor.watch_fury], [GozuBoss.SMASHES_AT - GozuBoss.SMASH_WARN, actor.warn_smash], [GozuBoss.SMASHES_AT, actor.smash_cage], [KINDLE_AT, actor.kindle], [BURST_AT, actor.ignite]]
		for at in WHOOSH_AT:
			_cues.append([at, actor.whoosh])
		for at in SCRAPES:
			_cues.append([at, actor.scrape])
		_go(&"ignite")
	if not filmed:
		actor.clear_hero(_place_ahead())

func _go(clip: StringName) -> void:
	if _arrived:
		actor.play_anim(clip, 0.2)
	else:
		actor.play_anim(&"run", 0.2, STRIDE / actor.run_feet_speed)

func _place_ahead() -> Vector3:
	if _arrived:
		return actor.global_position
	if _cage == null:
		return actor.middle()
	return _cage.global_position + ((actor.global_position - _cage.global_position) * Vector3(1.0, 0.0, 1.0)).normalized() * BEFORE_CAGE

func _arrive(clip: StringName) -> void:
	_arrived = true
	actor.clear_hero(actor.global_position)
	actor.play_anim(clip, 0.2)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	var player: Node3D = actor.get_player()
	if player == null or actor.player_gone():
		actor.give_up_chase()
		return
	if not actor.in_scene():
		actor.keep_hero_clear(delta)
	if not _arrived:
		_walk(delta)
		return
	actor.stop_moving()
	if _raging:
		pass
	elif is_instance_valid(_cage):
		if _elapsed < LOOK_UP:
			var off: Vector3 = actor.global_position - _cage.global_position
			actor.rotation.y = rotate_toward(actor.rotation.y, atan2(off.x, off.z) - AIM, deg_to_rad(300.0) * delta)
			_step_right(delta)
	elif actor.phase == 3 and _elapsed < GozuBoss.SMASHES_AT:
		if _elapsed < TURN_TILL:
			actor.turn_to_smash(delta)
	elif actor.phase == 2 or _elapsed > KINDLE_AT:
		actor.turn_toward(player.global_position, 90.0, delta)
	actor.move_and_slide()
	if _hold > 0.0 and _elapsed >= HOLD_AT:
		_hold -= delta
		actor.anim_player.speed_scale = 0.0 if _hold > 0.0 else 1.0
		return
	_elapsed += delta
	for cue in _cues.duplicate():
		if _elapsed >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	if _raging:
		if _elapsed >= RAGE_TIME[actor.phase - 2]:
			_set_out()
		return
	if _elapsed >= (WRECK_TIME if actor.phase == 2 else IGNITE_TIME):
		state_machine.change_state(&"Chase")

func _step_right(delta: float) -> void:
	var off: Vector3 = (actor.global_position - _cage.global_position) * Vector3(1.0, 0.0, 1.0)
	var wrong := BEFORE_CAGE - off.length()
	if off.length() > 0.1 and wrong > 0.03:
		var step := off.normalized() * minf(wrong / maxf(delta, 0.001), 2.4)
		actor.velocity.x = step.x
		actor.velocity.z = step.z

func _walk(delta: float) -> void:
	_walked += delta
	var stride := STRIDE * smoothstep(0.0, SETS_OFF, _walked)
	if actor.phase == 3:
		if actor.has_round_room() or _walked >= LONGEST_WALK:
			_arrive(&"ignite")
		else:
			actor.move_toward_point(actor.middle(), stride)
		actor.move_and_slide()
		return
	var gap: float = actor.horizontal_distance_to(_cage.global_position)
	if gap <= BEFORE_CAGE + 0.05 or _walked >= LONGEST_WALK:
		_arrive(&"wreck")
	else:
		actor.move_toward_point(_cage.global_position, stride)
	actor.move_and_slide()

func exit() -> void:
	_cues.clear()
	actor.anim_player.speed_scale = 1.0
	actor.hurtbox.ignores_hits = false

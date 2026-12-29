## The two changes. He stamps the fog out of the ground, or the spear breaks in his hands and his chains come loose.
## He can't be hurt meanwhile and hurts nobody. The spear breaks in a short scene of its own
extends State

const VEIL_TIME := 3.5
const LIFT_AT := 0.35
const STAMP_AT := 1.68
const WAVE_AFTER := 0.16
const STRAIN_TIME := 2.0
const CRACKS: Array[float] = [1.0, 1.52]
const LOOSE_AT := 2.16
const CATCH_AT := 3.85
const BREAK_TIME := 5.3
const TURN_FROM := 20.0
const TURN_TO := 6.0
const TURN_PACE := 190.0
const WAITS_MOST := 2.0
const CROSS := 0.35
const HOME := 0.45
const VIEWS: Array[float] = [35.0, -35.0, 60.0, -60.0, 90.0, -90.0, 130.0, -130.0]
const VIEW_FAR := 3.7
const VIEW_LENS := 48.0
const CALM := 9.0
const WHIRL_WAITS := 0.15
const LEAP_WAITS := 1.2
const CATCH := preload("res://assets/sfx/player/grab.wav")
const Stage := preload("res://characters/enemies/boss/stage_player.gd")

var _elapsed: float = 0.0
var _before: float = 0.0
var _veils: bool = false
var _turns: bool = false
var _waited: float = -1.0
var _scene: Cutscene
var _stage: Stage
var _side: Vector3

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_waited = -1.0
	_scene = null
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	actor.hurtbox.ignores_hits = true
	_veils = actor.phase == 1
	if _veils:
		actor.begin_phase(2)
	_turns = actor.get_player() != null and _turn_left() > TURN_FROM
	if _turns:
		actor.play_anim(&"idle", 0.15)
	else:
		_begin()

func _turn_left() -> float:
	var to: Vector3 = actor.get_player().global_position - actor.global_position
	return rad_to_deg(absf(angle_difference(actor.rotation.y, atan2(-to.x, -to.z))))

func _begin() -> void:
	_turns = false
	if _veils:
		actor.play_anim(&"veil", 0.2)
		return
	_scene = get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if _scene == null:
		actor.play_anim(&"strain", 0.15)
		return
	_waited = 0.0
	actor.play_anim(&"idle", 0.2)
	_run_while_paused(true)
	_scene.play_now(_film, Callable())

func _run_while_paused(on: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	actor.anim_player.process_mode = mode
	state_machine.process_mode = mode

func physics_update(delta: float) -> void:
	if not actor.in_scene:
		actor.apply_gravity(delta)
		actor.stop_moving()
		if actor.get_player() == null or actor.player_gone():
			actor.give_up_chase()
			return
	if _turns:
		actor.turn_toward(actor.get_player().global_position, TURN_PACE, delta)
		if _turn_left() < TURN_TO:
			_begin()
	if not get_tree().paused:
		actor.move_and_slide()
	if _turns:
		return
	if _waited >= 0.0:
		_wait(delta)
		return
	_before = _elapsed
	_elapsed += delta
	if _veils:
		_veil()
	else:
		_break()

## The scene waits while the player is busy. Not for long, then the spear breaks without it
func _wait(delta: float) -> void:
	if get_tree().paused:
		return
	_waited += delta
	if _waited >= WAITS_MOST:
		_waited = -1.0
		_scene.cancel(_film)
		_scene = null
		_run_while_paused(false)
		actor.play_anim(&"strain", 0.15)

func _film() -> float:
	_waited = -1.0
	actor.in_scene = true
	for burst in actor.get_parent().get_children():
		if burst is GroundBurst:
			burst.process_mode = Node.PROCESS_MODE_ALWAYS
	_stage = Stage.take(actor, actor.arena_center(), actor.arena_reach())
	actor.play_anim(&"strain", 0.25)
	actor.fog.roll(0.12, 0.4)
	actor.fog.eye_of_calm(actor.global_position, CALM)
	_side = _best_side()
	_scene.cross_to(_view(0.0), CROSS)
	actor._scene_tween().tween_method(func(t: float) -> void: _scene.aim(_view(t), VIEW_LENS), 0.0, BREAK_TIME - HOME, BREAK_TIME - HOME)
	actor._at(BREAK_TIME - HOME + 0.02, _go_home)
	_scene.finished.connect(_on_film_over, CONNECT_ONE_SHOT)
	return BREAK_TIME

## The melt hides that the player stands elsewhere now and that Mezu faces him there
func _go_home() -> void:
	if is_instance_valid(_stage):
		_stage.bring_back()
		var to: Vector3 = actor.get_player().global_position - actor.global_position
		actor.rotation.y = atan2(-to.x, -to.z)
		actor.reset_physics_interpolation()
	_scene.cross_home(HOME)

## Beside the way he faces, where nothing stands between
func _best_side() -> Vector3:
	var ahead: Vector3 = -actor.global_basis.z
	for turn in VIEWS:
		_side = ahead.rotated(Vector3.UP, deg_to_rad(turn))
		var eye := _view(BREAK_TIME).origin
		var from: Vector3 = actor.global_position + Vector3.UP * 1.5
		var query := PhysicsRayQueryParameters3D.create(from, eye + (eye - from).normalized() * 0.5, 1, actor._self_and_player())
		if actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return _side
	return ahead.rotated(Vector3.UP, deg_to_rad(VIEWS[0]))

## Close on his hands while the shaft gives way, then back so the chains fall into the picture
func _view(t: float) -> Transform3D:
	var near := smoothstep(0.0, STRAIN_TIME, t)
	var back := smoothstep(STRAIN_TIME - 0.05, STRAIN_TIME + 0.5, t)
	var eye: Vector3 = actor.global_position + _side * (VIEW_FAR - 0.6 * near + 1.1 * back) + Vector3.UP * lerpf(1.5, 1.15, back)
	eye.y = maxf(eye.y, actor.ground_at(eye).y + 0.5)
	return Transform3D(Basis.IDENTITY, eye).looking_at(actor.global_position + Vector3.UP * lerpf(1.6, 1.4, back))

func _on_film_over() -> void:
	if state_machine.current_state == self:
		state_machine.change_state(&"Chase")

func _shake(degrees: float) -> void:
	if actor.in_scene:
		_scene.shake(degrees * 0.03, 0.4)
	else:
		actor._shake(degrees)

func _comes(at: float) -> bool:
	return _before < at and _elapsed >= at

func _veil() -> void:
	actor.look.glow = smoothstep(LIFT_AT, STAMP_AT, _elapsed)
	if _comes(LIFT_AT):
		actor.play_sound(actor.rise_sound)
	elif _comes(STAMP_AT):
		actor.burst_ground(_foot_of_spear(), 2.4, 1.2, 1.5, actor.stamp_sound)
		actor.play_sound(actor.fog_sound)
		actor.fog.eye_of_calm(actor.get_player().global_position, 3.6)
		actor.fog.roll(0.85, 1.6)
		actor._shake(3.5)
	elif _comes(STAMP_AT + WAVE_AFTER):
		actor.burst_ground(_foot_of_spear(), 4.6, 3.6, 0.9, actor.skid_sound)
	if _elapsed >= VEIL_TIME:
		state_machine.change_state(&"Fog")

func _foot_of_spear() -> Vector3:
	return actor.global_position - actor.global_basis.z * 0.75

func _break() -> void:
	for i in CRACKS.size():
		if _comes(CRACKS[i]):
			actor.play_sound(actor.crack_sound)
			actor.look.splinter(0.25 + 0.2 * i)
			_shake(1.0 + i)
	if _comes(STRAIN_TIME):
		actor.look.snap()
		actor.begin_phase(3)
		actor.play_anim(&"burst", 0.05)
		actor.play_sound(actor.snap_sound)
		actor.burst_ground(actor.global_position, 2.6, 1.8, 1.2, actor.stamp_sound)
		if not actor.in_scene:
			actor.fog.roll(0.12, 1.2)
			actor.fog.blow_away(actor.global_position)
		_shake(4.5)
	elif _comes(LOOSE_AT):
		actor.play_sound(actor.chain_sound)
	elif _comes(CATCH_AT):
		actor.play_sound(CATCH)
	if _elapsed >= CATCH_AT:
		actor.look.glow = smoothstep(CATCH_AT, CATCH_AT + 0.4, _elapsed) * (1.0 - smoothstep(BREAK_TIME - 0.4, BREAK_TIME, _elapsed))
	if not _comes(BREAK_TIME):
		return
	if actor.in_scene:
		actor.play_anim(&"idle", 0.3)
	else:
		state_machine.change_state(&"Chase")

func exit() -> void:
	if _scene != null:
		_scene.cancel(_film)
		_run_while_paused(false)
	if is_instance_valid(_stage):
		_stage.bring_back()
		actor._leap_wait = LEAP_WAITS
	actor.in_scene = false
	actor.hurtbox.ignores_hits = false
	actor.look.glow = 0.0
	if actor.phase == 3:
		actor._whirl_wait = WHIRL_WAITS

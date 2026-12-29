extends Prowler

const MOVES := preload("res://characters/enemies/akaname/akaname_moves.res")
const Life := preload("res://characters/enemies/akaname/akaname_life.gd")
const Steps := preload("res://characters/enemies/boss/boss_steps.gd")
const Puddle := preload("res://characters/enemies/akaname/akaname_puddle.gd")
const LEGS := {&"hips": &"hips", &"back": [&"spine", &"chest"], &"legs": [&"upperleg.l", &"lowerleg.l", &"foot.l", &"upperleg.r", &"lowerleg.r", &"foot.r"], &"arms": [&"upperarm.l", &"lowerarm.l", &"hand.l", &"upperarm.r", &"lowerarm.r", &"hand.r"]}
const GAITS: Array[StringName] = [&"run", &"prowl_l", &"prowl_r", &"crawl"]
const CROUCH := &"moves/crouch"
const LICKS := &"moves/lick_ground"
const EASES: Dictionary[StringName, float] = {&"hurt": 0.09, &"attack": 0.2, &"lick": 0.2, &"tongue_whip": 0.2, &"crawl_lunge": 0.2, &"alert": 0.16}
const EASE := 0.3
const STANDS := 0.2
const WALKS := 0.35
const RUN_PACE := Vector2(0.6, 1.15)
const MOST_TURN := deg_to_rad(780.0)
const TURN_GRIP := deg_to_rad(9000.0)
const TURN_EASE := 13.0
const LICK_TIMES: Array[float] = [0.55, 1.35, 2.15]

@export var lick_sound: AudioStream

var life: Life
var _asked := &""
var _asked_speed := 1.0
var _rests := 0.0
var _licking := false
var _lick_at := 0.0
var _hurt_side := false
var _spin := 0.0
var _spun := 0


func _ready() -> void:
	anim_player.add_animation_library(&"moves", MOVES)
	var skeleton: Skeleton3D = $akaname/Armature/Skeleton3D
	Steps.on(self, skeleton, LEGS)
	life = Life.new()
	life.enemy = self
	skeleton.add_child(life)
	skeleton.move_child(life, 0)
	_licking = randf() < 0.5
	add_to_group(&"warm_up")
	super._ready()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _asked in GAITS:
		_play(_gait(), _pace(), EASE)
	elif _asked == &"idle":
		_rest(delta)


func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	_asked = anim
	_asked_speed = speed
	if anim in GAITS:
		_play(_gait(), _pace(), EASE)
	elif anim == &"idle":
		_rests = randf_range(5.0, 9.0)
		_play(CROUCH if is_fighting() else LICKS if _licking else anim, speed, EASE)
	elif anim == &"alert":
		_play(&"moves/notice", MOVES.get_animation(&"notice").length / maxf(alert_duration, 0.1), EASES[anim])
	elif anim == &"hurt":
		_hurt_side = not _hurt_side
		_play(&"moves/hurt_l" if _hurt_side else &"moves/hurt_r", speed, EASES[anim])
	elif has_anim(anim):
		_play(anim, speed, EASES.get(anim, EASE) if blend > 0.0 else 0.0)


func face_toward(point: Vector3) -> void:
	var way := point - global_position
	way.y = 0.0
	if way.length_squared() < 0.001:
		return
	var delta := get_physics_process_delta_time()
	if _spun < Engine.get_physics_frames() - 1:
		_spin = 0.0
	_spun = Engine.get_physics_frames()
	var gap := angle_difference(rotation.y, atan2(-way.x, -way.z))
	_spin = move_toward(_spin, clampf(gap * TURN_EASE, -MOST_TURN, MOST_TURN), TURN_GRIP * delta)
	rotation.y += _spin * delta


func warm_up(warmup: Node3D) -> void:
	if warmup.has_meta(&"akaname"):
		return
	warmup.set_meta(&"akaname", true)
	var puddle := Puddle.new()
	warmup.add_child(puddle)
	puddle.global_position = warmup.global_position
	puddle.pour(warmup.global_position, warmup.global_position + Vector3.RIGHT, [])
	puddle.set_process(false)
	var body := MeshInstance3D.new()
	body.mesh = eyes.mesh
	body.material_override = Puddle.melting(eyes.get_active_material(0))
	warmup.add_child(body)


func _gait() -> StringName:
	var now := anim_player.current_animation
	var slow := _asked_speed < (WALKS if now == CROUCH else STANDS) if _asked != &"run" else not is_moving() and _asked_speed > 0.0 and Vector2(velocity.x, velocity.z).length() < MOVING_SPEED
	return CROUCH if slow and is_on_floor() else _asked


func _pace() -> float:
	if _gait() == CROUCH:
		return 1.0
	if _asked != &"run":
		return maxf(_asked_speed, 0.5)
	return _asked_speed * clampf(Vector2(velocity.x, velocity.z).length() / stats.get_stat(StatNames.MOVE_SPEED), RUN_PACE.x, RUN_PACE.y)


func _play(clip: StringName, speed: float, ease_time: float) -> void:
	var was := StringName(anim_player.current_animation)
	if was != clip:
		if ease_time > 0.0:
			life.ease_from_here(ease_time)
		var turn := anim_player.current_animation_position / anim_player.current_animation_length if was in GAITS and clip in GAITS else -1.0
		anim_player.play(clip, 0.0, speed)
		if turn >= 0.0:
			anim_player.seek(turn * anim_player.current_animation_length)
		anim_player.advance(0.0)
		_lick_at = 0.0
		return
	anim_player.play(clip, 0.0, speed)


func _rest(delta: float) -> void:
	_rests -= delta
	if _rests <= 0.0:
		_rests = randf_range(5.0, 9.0)
		_licking = not _licking
		_play(LICKS if _licking else &"idle", 1.0, EASE * 1.5)
	if anim_player.current_animation != LICKS or lick_sound == null:
		return
	var at := anim_player.current_animation_position
	for time in LICK_TIMES:
		if _lick_at < time and at >= time:
			SpotSound.play_at(get_parent(), lick_sound, global_position, 16.0, -12.0, randf_range(0.85, 1.0))
	_lick_at = at

class_name ArenaBarrier
extends Node3D

const WALL_HEIGHT := 5.0
const WALL_DEPTH := 0.5
const WALL_THICKNESS := 0.6
const WALL_SEGMENTS := 48
const INTRO_SECONDS := 1.6
const LOOP_FADE := 0.8
const TURN_SECONDS := 1.0
const STEP_ANGLE := 0.2
const STEP_SPEED := 0.6
const BREATH_SECONDS := 0.9

@export var boss: Node3D
@export var radius: float = 12.0

@export_group("Sound")
@export var rise_sound: AudioStream
@export var lower_sound: AudioStream
@export var loop_sound: AudioStream

var _wall: StaticBody3D
var _up := false
var _intro_shown := false
var _intro_waiting := false
var _intro_playing := false
var _held_state: State
var _held_clip: StringName
var _held_speed := 1.0
var _tweens: Array[Tween] = []
var _shake_tween: Tween
var _audio: AudioStreamPlayer
var _loop_audio: AudioStreamPlayer

func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	if is_instance_valid(boss) and boss is Boss:
		(boss as Boss).barrier = self
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	if not is_instance_valid(boss):
		queue_free()
		return
	global_position = _center()
	_build()
	_wall = _build_wall(wall_face())
	_audio = _speaker(null)
	_loop_audio = _speaker(loop_sound)
	set_physics_process(true)
	set_process(true)

func _physics_process(_delta: float) -> void:
	var wanted := _boss_holds_player()
	if wanted == _up:
		return
	_up = wanted
	for shape in _wall.get_children():
		(shape as CollisionShape3D).set_deferred(&"disabled", not _up)
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
	if _up:
		if not _queue_intro():
			_raise()
	elif not _cancel_intro():
		_lower()

func is_up() -> bool:
	return _up

## False from the start until its boss's intro has been shown
func is_intro_over() -> bool:
	return not _intro_playing and (_intro_shown or not _has_intro())

func _has_intro() -> bool:
	return has_node(^"Shot") and _cutscene() != null

func wall_face() -> float:
	return radius - inner_reach()

func inner_reach() -> float:
	return 0.3

func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene

func _queue_intro() -> bool:
	if _intro_shown or not _has_intro():
		return false
	_intro_waiting = true
	_hold_boss(true)
	_cutscene().play((get_node(^"Shot") as Marker3D).global_transform, _intro, true)
	return true

func _cancel_intro() -> bool:
	if not _intro_waiting:
		return false
	_intro_waiting = false
	_hold_boss(false)
	_cutscene().cancel(_intro)
	return true

func _hold_boss(held: bool) -> void:
	if not is_instance_valid(boss):
		return
	boss.get(&"state_machine").process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT
	var enemy := boss as Enemy
	if enemy == null or enemy.anim_player == null or enemy.has_method(&"play_entrance"):
		return
	if held:
		_held_state = enemy.state_machine.current_state
		_held_clip = enemy.anim_player.current_animation
		_held_speed = enemy.anim_player.get_playing_speed()
		enemy.play_anim(&"idle", 0.2)
	elif enemy.state_machine.current_state == _held_state:
		enemy.play_anim(_held_clip, 0.15, _held_speed)

func _intro() -> float:
	_intro_waiting = false
	_intro_shown = true
	_intro_playing = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cutscene().finished.connect(_on_intro_finished, CONNECT_ONE_SHOT)
	if not boss.has_method(&"raises_wall"):
		_raise()
	if boss.has_method(&"play_entrance"):
		return boss.call(&"play_entrance")
	_face_player()
	return INTRO_SECONDS

func _face_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null or not is_instance_valid(boss):
		return
	var gap := player.global_position - boss.global_position
	var turn := angle_difference(boss.rotation.y, atan2(-gap.x, -gap.z))
	var tween := create_tween()
	tween.tween_property(boss, ^"rotation:y", turn, TURN_SECONDS).as_relative().set_trans(Tween.TRANS_SINE)
	var enemy := boss as Enemy
	if enemy == null or enemy.anim_player == null or absf(turn) < STEP_ANGLE:
		return
	var anim := enemy.anim_player
	var clip := anim.current_animation
	var speed := anim.get_playing_speed()
	anim.process_mode = Node.PROCESS_MODE_ALWAYS
	enemy.play_anim(enemy.walk_anim, 0.2, STEP_SPEED)
	tween.tween_callback(enemy.play_anim.bind(&"idle", 0.3))
	_cutscene().finished.connect(func() -> void:
		anim.process_mode = Node.PROCESS_MODE_INHERIT
		enemy.play_anim(clip, 0.15, speed), CONNECT_ONE_SHOT)

func _on_intro_finished() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	_intro_playing = false
	create_tween().tween_callback(_hold_boss.bind(false)).set_delay(BREATH_SECONDS)

func _build() -> void:
	pass

func _raise() -> void:
	_play(rise_sound)
	if loop_sound == null:
		return
	_loop_audio.volume_linear = 0.0
	_loop_audio.play()
	_tween().tween_property(_loop_audio, ^"volume_linear", 1.0, LOOP_FADE)

func _lower() -> void:
	_play(lower_sound)
	var fade := _tween()
	fade.tween_property(_loop_audio, ^"volume_linear", 0.0, LOOP_FADE)
	fade.tween_callback(_loop_audio.stop)

func _speaker(sound: AudioStream) -> AudioStreamPlayer:
	var speaker := AudioStreamPlayer.new()
	speaker.bus = &"SFX"
	speaker.stream = sound
	add_child(speaker)
	return speaker

func _play(sound: AudioStream) -> void:
	_audio.stop()
	if sound == null:
		return
	_audio.stream = sound
	_audio.play()

func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween

func _shake(strength: float, seconds: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(left: float) -> void: camera.v_offset = randf_range(-1.0, 1.0) * strength * left, 1.0, 0.0, seconds)
	_shake_tween.tween_callback(func() -> void: camera.v_offset = 0.0)

func _boss_holds_player() -> bool:
	if not is_instance_valid(boss):
		return false
	var fighter: Variant = boss
	return fighter.is_fighting() and fighter.holds_player()

func _center() -> Vector3:
	var center := global_position
	for child in get_parent().get_children():
		var area_shape := child as CollisionShape3D
		if area_shape != null and area_shape.shape is CylinderShape3D:
			center = area_shape.global_position
	if is_instance_valid(boss):
		center.y = boss.global_position.y
	return center

func _build_wall(face: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = &"Wall"
	body.add_to_group(&"camera_ignore")
	add_child(body)
	var center := global_position
	var mid_radius := face + WALL_THICKNESS * 0.5
	for k in WALL_SEGMENTS:
		var a0 := TAU * k / WALL_SEGMENTS
		var a1 := TAU * (k + 1) / WALL_SEGMENTS
		var p0 := center + Vector3(sin(a0), 0.0, cos(a0)) * mid_radius
		var p1 := center + Vector3(sin(a1), 0.0, cos(a1)) * mid_radius
		p0.y = low_ground(self, p0, 0.3)
		p1.y = low_ground(self, p1, 0.3)
		var low := minf(p0.y, p1.y) - WALL_DEPTH
		var high := maxf(maxf(p0.y, p1.y), center.y) + WALL_HEIGHT
		var box := BoxShape3D.new()
		box.size = Vector3(Vector2(p1.x - p0.x, p1.z - p0.z).length() + 0.2, high - low, WALL_THICKNESS)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.disabled = true
		body.add_child(shape)
		var mid := (p0 + p1) * 0.5
		shape.global_transform = Transform3D(Basis(Vector3.UP, (a0 + a1) * 0.5), Vector3(mid.x, (low + high) * 0.5, mid.z))
	return body

static func low_ground(from: Node, spot: Vector3, reach: float) -> float:
	var terrain := from.get_tree().root.find_child("Terrain3D", true, false)
	var low := INF
	for k in 9:
		var at := spot
		if k > 0:
			var a := TAU * k / 8.0
			at += Vector3(sin(a), 0.0, cos(a)) * reach
		var h := NAN
		if terrain != null:
			h = terrain.get(&"data").get_height(at)
		if is_nan(h) or absf(h - spot.y) > 6.0:
			var space := (from as Node3D).get_world_3d().direct_space_state
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 6.0))
			h = hit.position.y if not hit.is_empty() else spot.y
		low = minf(low, h)
	return low - 0.1

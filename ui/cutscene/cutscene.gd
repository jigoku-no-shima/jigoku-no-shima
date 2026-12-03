class_name Cutscene
extends Node

signal finished

const GROUP := &"cutscene"
const EDGE_SAMPLES := 0.15
const SAMPLES := 24
const STEPS := 64
const MAX_LIFT := 90.0
const LIFT_TRIES: Array[float] = [1.0, 1.5, 2.2, 3.2]
const PULL_TRIES: Array[float] = [1.0, 1.8, 2.8]

@export var bar_height: float = 64.0
@export var bar_seconds: float = 0.5
@export var calm_seconds: float = 0.35
@export var hold_seconds: float = 0.6
@export var min_flight: float = 1.5
@export var max_flight: float = 3.5
@export var flight_speed: float = 24.0
@export var arc_per_meter: float = 0.15
@export var min_lift: float = 2.0
@export var clearance: float = 16.0
@export var pull_per_meter: float = 0.2
@export var min_pull: float = 2.0
@export var max_pull: float = 16.0
@export var camera_radius: float = 1.2
@export var fade_seconds: float = 0.35
@export var focus_distance: float = 8.0
@export var focus_weight: float = 0.6

@onready var _camera: Camera3D = $Camera
@onready var _bars: CanvasLayer = $Bars
@onready var _top: Control = $Bars/Top
@onready var _bottom: Control = $Bars/Bottom
@onready var _fade: ColorRect = $Bars/Fade

var _queue: Array[Dictionary] = []
var _playing := false
var _calm := 0.0
var _hidden: Array[CanvasLayer] = []

func _ready() -> void:
	add_to_group(GROUP)
	_set_bars(0.0)
	_fade.modulate.a = 0.0
	_bars.hide()

func play(shot: Transform3D, effect: Callable) -> void:
	_queue.append({"shot": shot, "effect": effect})

func is_playing() -> bool:
	return _playing

func is_waiting() -> bool:
	return not _queue.is_empty()

func shake(strength: float, seconds: float) -> void:
	if _playing:
		_tween().tween_method(_shake_step.bind(strength), 1.0, 0.0, seconds)

func _shake_step(left: float, strength: float) -> void:
	_camera.v_offset = randf_range(-1.0, 1.0) * strength * left

func _input(_event: InputEvent) -> void:
	if _playing:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _playing or _queue.is_empty():
		return
	if not _is_calm():
		_calm = 0.0
		return
	_calm += delta
	if _calm >= calm_seconds:
		_calm = 0.0
		_run(_queue.pop_front())

func _is_calm() -> bool:
	if get_tree().paused or Dialogue.active:
		return false
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player == null or (player.is_alive() and not player.is_talking)

func _run(item: Dictionary) -> void:
	_playing = true
	get_tree().paused = true
	_hide_ui()
	_bars.show()
	_tween().tween_method(_set_bars, 0.0, 1.0, bar_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var eye := get_viewport().get_camera_3d()
	if eye == _camera:
		eye = null
	if eye != null:
		_copy_lens(eye)
		_camera.global_transform = eye.global_transform
		_camera.current = true
		await _travel(eye.global_transform, item["shot"], eye.h_offset, 0.0, false)
	await _hold(hold_seconds)
	await _hold(_run_effect(item["effect"]))
	if eye != null and is_instance_valid(eye):
		await _travel(_camera.global_transform, eye.global_transform, 0.0, eye.h_offset, true)
		eye.current = true
	else:
		await _hide_bars()
	_camera.current = false
	_bars.hide()
	_restore_ui()
	get_tree().paused = false
	_playing = false
	finished.emit()

func _run_effect(effect: Callable) -> float:
	if not effect.is_valid():
		return 0.0
	var seconds: Variant = effect.call()
	if seconds is float or seconds is int:
		return float(seconds)
	return 0.0

func _hold(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, true).timeout

func _tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _hide_bars() -> void:
	var tween := _tween()
	tween.tween_method(_set_bars, 1.0, 0.0, bar_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

func _set_bars(amount: float) -> void:
	_top.offset_bottom = bar_height * amount
	_bottom.offset_top = -bar_height * amount

func _copy_lens(eye: Camera3D) -> void:
	_camera.fov = eye.fov
	_camera.near = eye.near
	_camera.far = eye.far
	_camera.keep_aspect = eye.keep_aspect
	_camera.cull_mask = eye.cull_mask
	_camera.environment = eye.environment
	_camera.attributes = eye.attributes
	_camera.h_offset = eye.h_offset
	_camera.v_offset = eye.v_offset

func _travel(from: Transform3D, to: Transform3D, from_shift: float, to_shift: float, closing: bool) -> void:
	var path := _plan(from, to)
	if path.is_empty():
		await _cut(to, to_shift, closing)
	else:
		await _fly(path, from, to, from_shift, to_shift, closing)

func _cut(to: Transform3D, to_shift: float, closing: bool) -> void:
	var tween := _tween()
	tween.tween_property(_fade, ^"modulate:a", 1.0, fade_seconds)
	await tween.finished
	_camera.global_transform = to
	_camera.h_offset = to_shift
	tween = _tween()
	tween.tween_property(_fade, ^"modulate:a", 0.0, fade_seconds)
	if closing:
		tween.parallel().tween_method(_set_bars, 1.0, 0.0, bar_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

func _fly(path: PackedVector3Array, from: Transform3D, to: Transform3D, from_shift: float, to_shift: float, closing: bool) -> void:
	var seconds := clampf(from.origin.distance_to(to.origin) / flight_speed, min_flight, max_flight)
	var turn_from := from.basis.get_rotation_quaternion()
	var turn_to := to.basis.get_rotation_quaternion()
	var tween := _tween()
	var focus := to.origin - to.basis.z * focus_distance
	tween.tween_method(_pose.bind(path, turn_from, turn_to, focus, from_shift, to_shift), 0.0, 1.0, seconds)
	if closing:
		tween.parallel().tween_method(_set_bars, 1.0, 0.0, bar_seconds).set_delay(maxf(seconds - bar_seconds, 0.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

func _pose(t: float, path: PackedVector3Array, turn_from: Quaternion, turn_to: Quaternion, focus: Vector3, from_shift: float, to_shift: float) -> void:
	var eased := 0.5 - 0.5 * cos(PI * t)
	var at := _curve(path, eased)
	var turn := turn_from.slerp(turn_to, eased)
	if not at.is_equal_approx(focus) and absf((focus - at).normalized().y) < 0.99:
		var facing := Basis.looking_at(focus - at).get_rotation_quaternion()
		turn = turn.slerp(facing, focus_weight * sin(PI * eased))
	_camera.global_transform = Transform3D(Basis(turn), at)
	_camera.h_offset = lerpf(from_shift, to_shift, eased)

func _plan(from: Transform3D, to: Transform3D) -> PackedVector3Array:
	var distance := from.origin.distance_to(to.origin)
	var pull := clampf(distance * pull_per_meter, min_pull, max_pull)
	var ground_lift := _lift(_path(from, to, pull, 0.0), distance)
	for lift_scale in LIFT_TRIES:
		for pull_scale in PULL_TRIES:
			var path := _path(from, to, pull * pull_scale, minf(ground_lift * lift_scale, MAX_LIFT))
			if _is_clear(path):
				return path
	return PackedVector3Array()

func _path(from: Transform3D, to: Transform3D, pull: float, lift: float) -> PackedVector3Array:
	var up := Vector3.UP * lift
	return PackedVector3Array([from.origin, from.origin + from.basis.z * pull + up, to.origin + to.basis.z * pull + up, to.origin])

func _curve(path: PackedVector3Array, t: float) -> Vector3:
	var u := 1.0 - t
	return path[0] * u * u * u + path[1] * 3.0 * u * u * t + path[2] * 3.0 * u * t * t + path[3] * t * t * t

func _lift(path: PackedVector3Array, distance: float) -> float:
	var lift := maxf(distance * arc_per_meter, min_lift)
	var data := _terrain_data()
	if data == null:
		return lift
	for i in range(1, SAMPLES):
		var t := float(i) / SAMPLES
		if t < EDGE_SAMPLES or t > 1.0 - EDGE_SAMPLES:
			continue
		var at := _curve(path, t)
		var ground: float = data.get_height(at)
		if is_nan(ground):
			continue
		var floor_height := ground + clearance * sin(PI * t)
		lift = maxf(lift, (floor_height - at.y) / (3.0 * t * (1.0 - t)))
	return lift

func _is_clear(path: PackedVector3Array) -> bool:
	var space := _camera.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = camera_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.exclude = _ignored()
	var at := path[0]
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		var next := _curve(path, t)
		ball.radius = maxf(camera_radius * clampf(minf(t, 1.0 - t) * 5.0, 0.0, 1.0), 0.1)
		query.transform = Transform3D(Basis.IDENTITY, at)
		query.motion = next - at
		if space.cast_motion(query)[0] < 1.0:
			return false
		at = next
	return true

func _ignored() -> Array[RID]:
	var ignore: Array[RID] = []
	for group: StringName in [&"player", &"camera_ignore", LockOnComponent.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as CollisionObject3D
			if body != null:
				ignore.append(body.get_rid())
	return ignore

func _terrain_data() -> Object:
	var found := get_tree().root.find_children("*", "Terrain3D", true, false)
	if found.is_empty():
		return null
	return found[0].get(&"data")

func _hide_ui() -> void:
	_hidden.clear()
	var layers: Array[Node] = get_parent().find_children("*", "CanvasLayer", true, false)
	layers.append(Dialogue)
	for node in layers:
		var layer := node as CanvasLayer
		if layer != null and layer != _bars and layer.visible:
			layer.hide()
			_hidden.append(layer)

func _restore_ui() -> void:
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()

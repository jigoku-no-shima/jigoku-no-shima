class_name Cutscene
extends Node

signal finished

const GROUP := &"cutscene"
const EDGE_SAMPLES := 0.15
const SAMPLES := 24
const STEPS := 64
const MAX_LIFT := 90.0
const LIFT_TRIES: Array[float] = [1.0, 1.5, 2.2, 3.2]
const CLEAR_PER_METER := 0.15
const PULL_TRIES: Array[float] = [1.0, 1.8, 2.8]
const SKIP_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_accept"]
const LIVING: Array[String] = ["res://assets/", "res://systems/audio/", "res://characters/animals/", "res://levels/map/exit_fire.gd", "res://levels/map/cloth_push.gd", "res://levels/map/plant_push.gd", "res://levels/map/fresh_water.gd", "res://levels/map/veil_walls.gd"]
const RING_WIDTH := 3.0
const RING_TRACK := Color(1, 1, 1, 0.25)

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
@export var near_flight: float = 0.8
@export var skip_hold_seconds: float = 1.0

@onready var _camera: Camera3D = $Camera
@onready var _bars: CanvasLayer = $Bars
@onready var _top: Control = $Bars/Top
@onready var _bottom: Control = $Bars/Bottom
@onready var _fade: ColorRect = $Bars/Fade
@onready var _old: TextureRect = $Bars/Old
@onready var _skip: Label = $Bars/Skip
@onready var _ring: Control = $Bars/Skip/Ring

var _queue: Array[Dictionary] = []
var _playing := false
var _calm := 0.0
var _hidden: Array[CanvasLayer] = []
var _on_skip := Callable()
var _skipped := false
var _skip_armed := false
var _held := 0.0
var _using_pad := false
var _eye: Camera3D
var _home := false
var _crossing: Tween
var _scenery: Array = []
var _awake: Array = []

func _ready() -> void:
	add_to_group(GROUP)
	_set_bars(0.0)
	_fade.modulate.a = 0.0
	_old.hide()
	_bars.hide()
	_skip.hide()
	_ring.draw.connect(_draw_ring)
	_find_scenery.call_deferred(get_parent())

## urgent plays at once, even over a Mission Complete on screen, which goes on afterwards
func play(shot: Transform3D, effect: Callable, urgent: bool = false) -> void:
	_queue.append({"shot": shot, "effect": effect, "urgent": urgent, "on_skip": Callable()})

## Something the hero does, filmed from close by. Plays while he is busy with it and can be skipped:
## on_skip then puts everything as the effect would have left it
func play_act(shot: Transform3D, effect: Callable, on_skip: Callable) -> void:
	_queue.append({"shot": shot, "effect": effect, "urgent": true, "on_skip": on_skip})

## The end of a fight. Plays before anything that waits, from the player's own view with no flight:
## the effect takes the camera at once. It cannot be skipped: a valid on_skip only lets it start during a talk
func play_now(effect: Callable, on_skip: Callable) -> void:
	_queue.push_front({"shot": Transform3D(), "effect": effect, "urgent": true, "on_skip": on_skip, "now": true})

## Begins with a cut: set_up puts everyone in place behind black and returns the first picture.
## Ends on the last picture, for a talk that opens at finished
func play_cut(set_up: Callable, effect: Callable, on_skip: Callable) -> void:
	_queue.append({"shot": Transform3D(), "effect": effect, "urgent": true, "on_skip": on_skip, "set_up": set_up})

func cancel(effect: Callable) -> void:
	_queue = _queue.filter(func(item: Dictionary) -> bool: return item["effect"] != effect)

func is_playing() -> bool:
	return _playing

func is_waiting() -> bool:
	return not _queue.is_empty()

func cut_to(shot: Transform3D) -> void:
	if _playing:
		_cut(shot, 0.0, false)

## Moves the camera while a scene plays. The caller sends a new place every frame
func aim(shot: Transform3D, fov: float = 0.0) -> void:
	if _playing and not _skipped:
		_camera.global_transform = shot
		if fov > 0.0:
			_camera.fov = fov

## The old picture melts into the new shot, with no black between
func cross_to(shot: Transform3D, seconds: float) -> void:
	if not _playing or _skipped:
		return
	var picture := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if picture != null:
		_old.texture = ImageTexture.create_from_image(picture)
		_old.modulate.a = 1.0
		_old.show()
		if _crossing != null:
			_crossing.kill()
		_crossing = _tween()
		_crossing.tween_property(_old, ^"modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)
		_crossing.tween_callback(_old.hide)
	_camera.global_transform = shot

## Melts back to the view the player had, so the scene ends without a flight
func cross_home(seconds: float) -> void:
	if _playing and not _skipped and _eye != null:
		_eye = _way_back(_eye)
	if _playing and not _skipped and is_instance_valid(_eye):
		_home = true
		cross_to(_eye.global_transform, seconds)
		_camera.h_offset = _eye.h_offset
		_camera.fov = _eye.fov

func shake(strength: float, seconds: float) -> void:
	if _playing:
		_tween().tween_method(_shake_step.bind(strength), 1.0, 0.0, seconds)

func _shake_step(left: float, strength: float) -> void:
	_camera.v_offset = randf_range(-1.0, 1.0) * strength * left

func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_name_skip()
	if _playing:
		get_viewport().set_input_as_handled()

func _name_skip() -> void:
	_skip.text = "Hold %s or %s to skip" % [ControlsMenu.button_name(&"ui_accept", _using_pad), ControlsMenu.button_name(&"ui_cancel", _using_pad)]

func _draw_ring() -> void:
	var middle := _ring.size / 2.0
	var radius := middle.x - RING_WIDTH
	_ring.draw_arc(middle, radius, 0.0, TAU, 48, RING_TRACK, RING_WIDTH, true)
	if _held > 0.0:
		_ring.draw_arc(middle, radius, -PI / 2.0, TAU * minf(_held / skip_hold_seconds, 1.0) - PI / 2.0, 48, Color.WHITE, RING_WIDTH, true)

func _watch_skip(delta: float) -> void:
	var holding := SKIP_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	_skip_armed = _skip_armed or not holding
	_held = _held + delta if holding and _skip_armed else 0.0
	_ring.queue_redraw()
	if _held >= skip_hold_seconds:
		_skipped = true
		_skip.hide()

func _process(delta: float) -> void:
	if _skip.visible:
		_watch_skip(delta)
	if _playing or _queue.is_empty():
		return
	if not _is_calm():
		_calm = 0.0
		return
	_calm += delta
	if _calm >= calm_seconds or _queue[0].has("now"):
		_calm = 0.0
		_run(_queue.pop_front())

func _is_calm() -> bool:
	if get_tree().paused or Dialogue.active or (Missions.is_moment_showing() and not _queue[0]["urgent"]):
		return false
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player == null or (player.is_alive() and (not player.is_talking or (_queue[0]["on_skip"] as Callable).is_valid()))

func _run(item: Dictionary) -> void:
	_playing = true
	_on_skip = item["on_skip"]
	_skipped = false
	_skip_armed = false
	_held = 0.0
	_name_skip()
	_skip.visible = _on_skip.is_valid() and not item.has("now")
	_keep_world_going()
	get_tree().paused = true
	_hide_ui()
	_bars.show()
	_tween().tween_method(_set_bars, 0.0, 1.0, bar_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var eye := get_viewport().get_camera_3d()
	if eye == _camera:
		eye = null
	var had_view := eye != null
	var cut := item.has("set_up")
	_eye = eye
	_home = false
	if eye != null:
		_copy_lens(eye)
		_camera.global_transform = eye.global_transform
		_camera.current = true
		_detail_ground_at(_camera)
		if item.has("now"):
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0
		elif cut:
			await _cut_in(item["set_up"])
		else:
			await _travel(eye.global_transform, item["shot"], eye.h_offset, 0.0, false)
	if not _on_skip.is_valid() and not item.has("now"):
		await _hold(hold_seconds)
	if not _skipped:
		await _hold(_run_effect(item["effect"]))
	_skip.hide()
	if _skipped:
		await _fade_to(1.0)
		_old.hide()
		_on_skip.call()
		if had_view:
			eye = _way_back(eye)
		if cut:
			await _hide_bars()
		if eye != null and is_instance_valid(eye):
			_camera.fov = eye.fov
			_camera.global_transform = eye.global_transform
			_camera.h_offset = eye.h_offset
		if not cut:
			_tween().tween_property(_fade, ^"modulate:a", 0.0, fade_seconds)
			await _hide_bars()
		if eye != null and is_instance_valid(eye):
			eye.current = true
	elif (_home or cut) and is_instance_valid(_eye):
		await _hide_bars()
		_eye.current = true
	elif had_view and _way_back(eye) != null:
		eye = _way_back(eye)
		_tween().tween_property(_camera, ^"fov", eye.fov, min_flight)
		await _travel(_camera.global_transform, eye.global_transform, 0.0, eye.h_offset, true)
		eye.current = true
	else:
		await _hide_bars()
	_camera.current = false
	_detail_ground_at(null)
	_old.hide()
	_old.texture = null
	if cut and _skipped:
		var tween := _tween()
		tween.tween_property(_fade, ^"modulate:a", 0.0, fade_seconds)
		tween.tween_callback(_bars.hide)
	else:
		_bars.hide()
	_restore_ui()
	_let_world_be()
	get_tree().paused = false
	_playing = false
	finished.emit()

func _cut_in(set_up: Callable) -> void:
	await _fade_to(1.0)
	if _skipped:
		return
	_camera.global_transform = set_up.call()
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	_tween().tween_property(_fade, ^"modulate:a", 0.0, fade_seconds)

func _way_back(eye: Variant) -> Camera3D:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null and not player.is_talking:
		return player.camera
	return eye if is_instance_valid(eye) else null

func _run_effect(effect: Callable) -> float:
	if not effect.is_valid():
		return 0.0
	var seconds: Variant = effect.call()
	if seconds is float or seconds is int:
		return float(seconds)
	return 0.0

func _hold(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _skipped:
		await get_tree().process_frame
		left -= get_process_delta_time()

func _tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _fade_to(amount: float) -> void:
	var tween := _tween()
	tween.tween_property(_fade, ^"modulate:a", amount, fade_seconds)
	await tween.finished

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
	if path.is_empty() and _on_skip.is_valid() and not closing:
		cross_to(to, fade_seconds)
		_camera.h_offset = to_shift
		await _hold(fade_seconds)
	elif path.is_empty():
		await _cut(to, to_shift, closing)
	else:
		await _fly(path, from, to, from_shift, to_shift, closing)

func _cut(to: Transform3D, to_shift: float, closing: bool) -> void:
	await _fade_to(1.0)
	if _skipped and not closing:
		return
	_camera.global_transform = to
	_camera.h_offset = to_shift
	var tween := _tween()
	tween.tween_property(_fade, ^"modulate:a", 0.0, fade_seconds)
	if closing:
		tween.parallel().tween_method(_set_bars, 1.0, 0.0, bar_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

func _fly(path: PackedVector3Array, from: Transform3D, to: Transform3D, from_shift: float, to_shift: float, closing: bool) -> void:
	var seconds := clampf(from.origin.distance_to(to.origin) / flight_speed, min_flight, max_flight)
	if _on_skip.is_valid() and not closing:
		seconds = near_flight
	var turn_from := from.basis.get_rotation_quaternion()
	var turn_to := to.basis.get_rotation_quaternion()
	var tween := _tween()
	tween.tween_method(_pose.bind(path, turn_from, turn_to, from_shift, to_shift), 0.0, 1.0, seconds)
	if closing:
		tween.parallel().tween_method(_set_bars, 1.0, 0.0, bar_seconds).set_delay(maxf(seconds - bar_seconds, 0.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tween.finished

func _pose(t: float, path: PackedVector3Array, turn_from: Quaternion, turn_to: Quaternion, from_shift: float, to_shift: float) -> void:
	var eased := 0.5 - 0.5 * cos(PI * t)
	var at := _curve(path, eased)
	var start := Basis(turn_from).get_euler()
	var end := Basis(turn_to).get_euler()
	var pitch := lerpf(start.x, end.x, eased)
	var yaw := lerp_angle(start.y, end.y, eased)
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), at)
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
		var floor_height := ground + minf(clearance, distance * CLEAR_PER_METER) * sin(PI * t)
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
	var terrain := _terrain()
	return terrain.get(&"data") if terrain != null else null

func _terrain() -> Node:
	var found := get_tree().root.find_children("*", "Terrain3D", true, false)
	return found[0] if not found.is_empty() else null

## Terrain3D keeps its fine ground around the player's camera: a shot far from him shows coarse ground that buries streams
func _detail_ground_at(eye: Node3D) -> void:
	var terrain := _terrain()
	if terrain != null:
		terrain.call(&"set_clipmap_target", eye)
		terrain.process_mode = PROCESS_MODE_ALWAYS if eye != null else PROCESS_MODE_INHERIT

func _find_scenery(from: Node) -> void:
	for node in from.get_children():
		if node == self or node is CanvasLayer or node is Player or node is Enemy:
			continue
		if _is_scenery(node):
			_scenery.append(node)
		else:
			_find_scenery(node)

func _is_scenery(node: Node) -> bool:
	if node is GPUParticles3D or node is CPUParticles3D or node is AudioStreamPlayer3D or node is AnimationPlayer or node is NPC:
		return true
	var script := node.get_script() as Script
	return script != null and LIVING.any(func(path: String) -> bool: return script.resource_path.begins_with(path))

func _keep_world_going() -> void:
	for node: Variant in _scenery:
		if not is_instance_valid(node) or not node.is_inside_tree() or node.process_mode != PROCESS_MODE_INHERIT or not node.can_process():
			continue
		if node is EscortNPC and node.is_escorting():
			continue
		node.process_mode = PROCESS_MODE_ALWAYS
		_awake.append(node)

func _let_world_be() -> void:
	for node: Variant in _awake:
		if is_instance_valid(node):
			node.process_mode = PROCESS_MODE_INHERIT
	_awake.clear()

func _hide_ui() -> void:
	_hidden.clear()
	var layers: Array[Node] = get_parent().find_children("*", "CanvasLayer", true, false)
	layers.append(Dialogue)
	for node in layers:
		var layer := node as CanvasLayer
		if layer != null and layer != _bars and layer.visible:
			layer.hide()
			_hidden.append(layer)

func _exit_tree() -> void:
	_restore_ui()

func _restore_ui() -> void:
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()

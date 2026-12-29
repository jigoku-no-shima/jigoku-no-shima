extends Node3D

const Tongue := preload("res://characters/enemies/akaname_giant/giant_tongue.gd")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const Fx := preload("res://characters/enemies/akaname_giant/giant_fx.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const WOOD := Color(0.62, 0.38, 0.2)
const STROKE := 1.7
const SEEN := 70.0
const HEARD := 26.0
const GAP := 0.085
const TILT := 0.32
const WIDE := 0.5
const PEERS := 0.3
const FREEZE := 0.85
const PULL := 0.38
const SHUT := 0.22
const OPEN := 0.42

@export var radius: float = 0.55
@export var height: float = 0.5
@export var lick_sound: AudioStream
@export var pull_sound: AudioStream
@export var crunch_sound: AudioStream

@onready var _giant: AkanameGiant = get_parent()

var _clock := 0.0
var _taken := -1.0
var _crunched := false
var _rest: Transform3D

func _ready() -> void:
	_rest = transform
	hide()

func _process(delta: float) -> void:
	if _taken >= 0.0:
		_swallow(delta)
		return
	var on := _giant.is_licking()
	if on != visible:
		visible = on
		_giant.keep_moving(on)
		if not on:
			_giant.pose.rest()
			_giant.tongue.release()
	if not on or (get_tree().paused and not _in_scene()):
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(global_position) > SEEN:
		return
	var before := _clock
	_clock += delta
	if floorf(before / STROKE) != floorf(_clock / STROKE):
		Spot.play_at(_giant.get_parent(), lick_sound, global_position, HEARD, -4.0)
	var swing := sin(TAU * _clock / STROKE)
	_giant.pose.yaw = _turned()
	_giant.pose.peek = PEERS + 0.06 * swing
	_giant.pose.open = TILT + 0.04 * swing
	rotation.y = _rest.basis.get_euler().y + 0.03 * swing
	_lick(0.5 + 0.5 * swing, 0.35 * sin(TAU * _clock / (STROKE * 5.0)))

func _turned() -> float:
	var way := _rest.origin + Vector3(0.0, 0.0, AkanameGiant.Pose.TUB_AHEAD)
	return atan2(-way.x, -way.z)

func _in_scene() -> bool:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	return cutscene != null and cutscene.is_playing()

func _lick(high: float, around: float) -> void:
	var base := _giant.global_transform
	var middle := base * _rest.origin
	var from := _giant.tongue.mouth()
	var rim := _giant.lips()
	var edge := radius + GAP
	var front := base.basis * Vector3(0.0, 0.0, -1.0)
	var out := front.rotated(Vector3.UP, around)
	var corner := (front + base.basis.x).normalized()
	var up := Vector3.UP
	var top := height * lerpf(0.5, 1.02, high)
	var line: PackedVector3Array = [from, rim, middle + corner * (edge + 0.25) + up * GAP, middle + out * (edge + 0.2) + up * (GAP + 0.03), middle + out * edge + up * top * 0.55, middle + out * (edge + 0.01) + up * top]
	if high > 0.55:
		line.append(middle + out * lerpf(edge, radius - 0.12, (high - 0.55) / 0.45) + up * (top + 0.10))
	_giant.tongue.follow(Tongue.smooth(line))

func set_out() -> void:
	transform = _rest
	_taken = -1.0
	_crunched = false
	set_process(true)

func crush() -> void:
	if not visible:
		return
	_crunch()
	_giant.pose.rest()
	_giant.keep_moving(false)

func swallow() -> float:
	if not visible:
		return 0.0
	_taken = 0.0
	return FREEZE + PULL + SHUT + OPEN

func _swallow(delta: float) -> void:
	_taken += delta
	var pull := clampf((_taken - FREEZE) / PULL, 0.0, 1.0)
	var base := _giant.global_transform
	if _taken < FREEZE:
		_lick(1.0, 0.0)
		rotation.x = 0.03 * sin(_taken * 55.0)
		var wide := smoothstep(FREEZE * 0.3, FREEZE, _taken)
		_giant.pose.open = lerpf(TILT, WIDE, wide)
		_giant.pose.peek = lerpf(PEERS, 1.0, wide)
		_giant.pose.grip = wide
		return
	if not _crunched:
		if pull * PULL <= delta:
			Spot.play_at(_giant.get_parent(), pull_sound, global_position)
		var went := pull * pull
		position = _rest.origin.lerp(Vector3(0.0, 0.0, -0.95), went * 0.85)
		scale = _rest.basis.get_scale() * lerpf(1.0, 0.8, went)
		rotation.x = -0.35 * went
		var from := _giant.tongue.mouth()
		var to := global_position + Vector3.UP * height
		_giant.tongue.follow(Tongue.smooth([from, from.lerp(to, 0.5), to, global_position + (to - from).normalized() * Vector3(1, 0, 1) * radius + Vector3.UP * height * 0.8]))
		var shuts := smoothstep(0.85, 1.0, pull)
		_giant.pose.open = lerpf(WIDE, 0.0, shuts)
		_giant.pose.peek = lerpf(1.0, 0.0, smoothstep(0.6, 1.0, pull))
		_giant.pose.grip = 1.0 - smoothstep(0.2, 1.0, pull)
		_giant.pose.yaw = _turned() * (1.0 - went)
		if pull >= 1.0:
			_crunch()
		return
	var after := _taken - FREEZE - PULL
	_giant.pose.open = 0.1 * absf(sin(after * 26.0)) * exp(-after * 5.0)
	_giant.pose.hop = 0.07 * absf(sin(after * 13.0)) * exp(-after * 4.0)
	if after >= SHUT + OPEN:
		_giant.pose.rest()
		_taken = -1.0
		set_process(false)

func _crunch() -> void:
	_crunched = true
	hide()
	_giant.tongue.release()
	Spot.play_at(_giant.get_parent(), crunch_sound, global_position)
	var mouth := _giant.global_transform * Vector3(0.0, 0.15, -1.9)
	_giant.throw_planks(mouth, -_giant.global_basis.z * 1.6, 6, 0.5, WOOD)
	Fx.slop(_giant.get_parent(), mouth, 0.8, 18)
	WaterFx.dust(_giant.get_parent(), mouth, 1.0)

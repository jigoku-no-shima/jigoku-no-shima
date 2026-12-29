## Slime gushing out of his mouth in one thick stream that swells, falls and spreads where it lands
extends Node3D

const Stream := preload("res://characters/enemies/akaname_giant/slime_stream.gd")
const AIR := 0.85
const SPEED := 3.7
const GRAVITY := 9.0
const THICK := 0.23
const LONGEST := 1.35
const FRONT := 0.16

var floor_y := 0.0
var _clock := 0.0
var _ended := INF
var _past: Array[Array] = []
var _stream := Stream.new()
var _speaker := AudioStreamPlayer3D.new()

func start(sound: AudioStream) -> void:
	add_child(_stream)
	_speaker.stream = sound
	_speaker.bus = &"SFX"
	_speaker.unit_size = 14.0
	add_child(_speaker)
	_speaker.play()

func stop() -> void:
	_ended = _clock
	var end := create_tween()
	end.tween_property(_speaker, ^"volume_db", -40.0, 1.5)
	end.tween_callback(queue_free)

func lands_at() -> Vector3:
	var spot := _place(_fall_time())
	return Vector3(spot.x, floor_y, spot.z)

func _fall_time() -> float:
	return sqrt(2.0 * maxf(global_position.y - floor_y, 0.05) / GRAVITY)

func _process(delta: float) -> void:
	_clock += delta
	_past.push_front([_clock, global_position, (global_basis * Vector3(0.0, -0.05, -1.0)).normalized()])
	while _past.size() > 2 and _clock - _past[-2][0] > LONGEST:
		_past.pop_back()
	_draw_stream()

func _left_mouth(age: float) -> Array:
	var when := _clock - age
	for i in _past.size() - 1:
		if _past[i + 1][0] <= when:
			var part := inverse_lerp(_past[i + 1][0], _past[i][0], when)
			return [(_past[i + 1][1] as Vector3).lerp(_past[i][1], part), (_past[i + 1][2] as Vector3).lerp(_past[i][2], part)]
	return [_past[-1][1], _past[-1][2]]

func _place(age: float) -> Vector3:
	var from := _left_mouth(age)
	return from[0] + (from[1] as Vector3) * SPEED * (1.0 + 0.1 * sin((_clock - age) * 7.0)) * age + Vector3.DOWN * GRAVITY * age * age / 2.0

func _draw_stream() -> void:
	var newest := maxf(_clock - _ended, 0.0)
	var lands := _fall_time()
	var oldest := minf(_clock, lands + 0.03)
	if newest >= oldest:
		_stream.hide()
		return
	var spots: PackedVector4Array = []
	var born: PackedFloat32Array = []
	for i in Stream.SPOTS:
		var k := float(i) / (Stream.SPOTS - 1)
		var age := lerpf(newest, oldest, k)
		var since := _clock - age
		var swell := 1.0 + 0.2 * sin(since * 19.0) + 0.12 * sin(since * 33.0 + 1.0)
		var front := minf(0.35 + _clock * 2.5, 1.0) * sqrt(clampf(since / FRONT, 0.0, 1.0)) * (1.0 + 0.5 * exp(-since * 9.0))
		var tail := sqrt(clampf((age - newest) / 0.25, 0.0, 1.0)) if _ended < INF else 1.0
		var spot := _place(age)
		spots.append(Vector4(spot.x, maxf(spot.y, floor_y), spot.z, THICK * swell * front * tail * lerpf(0.65, 1.15, smoothstep(0.0, 0.4, age / lands))))
		born.append(since)
	_stream.lay(spots, born, floor_y)

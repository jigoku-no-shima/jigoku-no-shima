## Slime gushing out of his mouth: one gush for each pool, thrown to where the pool will be, that spreads only there
extends Node3D

const Stream := preload("res://characters/enemies/akaname_giant/slime_stream.gd")
const POURS := 0.5
const SPEED := 4.6
const SHORTEST := 1.0
const FALLS := 9.0
const HIGHEST := 2.6
const THICK := 0.33
const FRONT := 0.16
const LOOKS_EARLY := 0.14
const NARROW := 2.1
const WIDE := 2.6

class Gush:
	var to: Vector3
	var flight: float
	var size: float
	var born: float
	var landed := false
	var left: PackedFloat32Array = []
	var mouths: PackedVector3Array = []
	var stream := Stream.new()

var _boss: AkanameGiant
var _spots: Array[Vector3] = []
var _gap := 0.0
var _clock := 0.0
var _next := 0
var _stopped := false
var _gushes: Array[Gush] = []
var _speaker := AudioStreamPlayer3D.new()

func start(boss: AkanameGiant, spots: Array[Vector3], gap: float) -> void:
	_boss = boss
	_spots = spots
	_gap = gap
	_speaker.stream = boss.spew_sound
	_speaker.bus = &"SFX"
	_speaker.unit_size = 14.0
	add_child(_speaker)
	_speaker.play()

func is_pouring() -> bool:
	return not _stopped and _clock < _gap * (_spots.size() - 1) + POURS

func stop() -> void:
	if _stopped:
		return
	_stopped = true
	create_tween().tween_property(_speaker, ^"volume_db", -40.0, 1.5)

func _process(delta: float) -> void:
	_clock += delta
	if is_pouring():
		_boss.pose.shake = lerpf(_boss.pose.shake, _boss.head_turn(aims_at()), 0.3)
		if _next < _spots.size() and _clock >= _gap * _next:
			_throw(_spots[_next])
			_next += 1
	else:
		stop()
	for gush in _gushes:
		_draw(gush)
		if not gush.landed and _clock - gush.born >= gush.flight:
			gush.landed = true
			_boss.slime.pour(gush.to, gush.to, gush.size, _boss.slime_life)
			_boss.play_sound(_boss.splat_sound)
	if _stopped and _gushes.all(func(gush: Gush) -> bool: return _clock - gush.born > gush.flight + POURS) and _speaker.volume_db <= -40.0:
		queue_free()

func aims_at() -> Vector3:
	return _spots[clampi(int((_clock + LOOKS_EARLY) / _gap), 0, _spots.size() - 1)]

func _throw(to: Vector3) -> void:
	var gush := Gush.new()
	gush.to = Vector3(to.x, _boss.slime.position.y, to.z)
	var way := gush.to - _boss.mouth()
	gush.flight = maxf((Vector2(way.x, way.z).length() + 2.0 * way.y) / SPEED, SHORTEST)
	gush.size = randf_range(NARROW, WIDE)
	gush.born = _clock
	add_child(gush.stream)
	_gushes.append(gush)

func _draw(gush: Gush) -> void:
	var now := _clock - gush.born
	if now <= POURS and not _stopped:
		gush.left.append(now)
		gush.mouths.append(_boss.mouth())
	var until := gush.left[-1]
	var newest := maxf(now - until, 0.0)
	var oldest := minf(now, gush.flight + 0.03)
	if newest >= oldest:
		gush.stream.hide()
		return
	var spots: PackedVector4Array = []
	var born: PackedFloat32Array = []
	for i in Stream.SPOTS:
		var age := lerpf(newest, oldest, float(i) / (Stream.SPOTS - 1))
		var since := now - age
		var swell := 1.0 + 0.2 * sin(since * 19.0) + 0.12 * sin(since * 33.0 + 1.0)
		var front := sqrt(clampf(since / FRONT, 0.0, 1.0)) * (1.0 + 0.5 * exp(-since * 9.0))
		var tail := sqrt(clampf((until - since) / 0.2, 0.0, 1.0)) if now > until else 1.0
		var spot := _place(gush, since, age)
		spots.append(Vector4(spot.x, maxf(spot.y, gush.to.y), spot.z, THICK * swell * front * tail * lerpf(0.65, 1.15, smoothstep(0.0, 0.4, age / gush.flight))))
		born.append(since)
	gush.stream.lay(spots, born, gush.to.y)

func _place(gush: Gush, since: float, age: float) -> Vector3:
	var from := gush.mouths[-1]
	for i in range(1, gush.left.size()):
		if gush.left[i] >= since:
			from = gush.mouths[i - 1].lerp(gush.mouths[i], inverse_lerp(gush.left[i - 1], gush.left[i], since))
			break
	var share := minf(age / gush.flight, 1.0)
	return from.lerp(gush.to, share) + Vector3.UP * minf(FALLS * gush.flight * gush.flight / 8.0, HIGHEST) * 4.0 * share * (1.0 - share)

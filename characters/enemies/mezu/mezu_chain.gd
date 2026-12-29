## The long iron chain of one of his cuffs. It is wound round the forearm, comes off it as it flies out
## and hangs from the cuff in the last phase. The broken half of a cuff weighs down its end
extends MultiMeshInstance3D

const LINK := 0.078
const SHAPE := Vector3(0.76, 1.0, 1.22)
const RUST := Color(0.34, 0.27, 0.205)
const TWIST := 0.3
const COIL_TWIST := PI / 4.0
const MOST := 160
const FLIGHT := 24
const STEP := 0.12
const PARTS := 4
const NEAR := 0.35
const KEEPS := 0.3
const FASTEST := 5.0
const RUB := 0.4
const TAKE_OFF := 0.12
const BESIDE := 9
const TURNS := 2.3
const COIL_LINKS := 16
const COIL_FROM := 0.27
const COIL_TO := 0.76
const COIL_WIDE := 0.1
const COIL_NARROW := 0.092
const DRAG := 0.96
const SWAY := 0.88
const FALL := 9.8
const TORN := 2.5
const ON_GROUND := 0.04
const Solids := preload("res://characters/enemies/mezu/mezu_solids.gd")

var _knots: PackedVector3Array = []
var _before: PackedVector3Array = []
var _end := MeshInstance3D.new()
var _drawn := 0
var _flies := false
var _loose := false
var _thrown := 0.0
var _start: PackedVector3Array = []
var _beat := 1.0 / 240.0

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	layers = 2
	var iron := StandardMaterial3D.new()
	iron.albedo_color = RUST
	iron.metallic_specular = 0.3
	iron.roughness = 0.75
	var ring := _ring(0.027, 0.053, iron)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ring
	multimesh.instance_count = MOST
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	_end.mesh = _ring(0.06, 0.1, iron)
	_end.layers = 2
	add_child(_end)
	hide()

func _ring(inner: float, outer: float, look: Material) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 14
	ring.ring_segments = 8
	ring.material = look
	return ring

func begin() -> void:
	show()
	_drawn = 0

## The part still round the forearm, share 1 is all of it
func wind(elbow: Vector3, wrist: Vector3, share: float) -> void:
	var links := roundi(COIL_LINKS * clampf(share, 0.0, 1.0))
	var along := (wrist - elbow).normalized()
	for i in links:
		var at := _coil_place(elbow, wrist, i)
		var turned := (at - elbow).slide(along).normalized()
		_put(at, (turned.rotated(along, PI / 2.0) + along * 0.25).normalized(), turned, i, COIL_TWIST)

func _coil_place(elbow: Vector3, wrist: Vector3, link: int) -> Vector3:
	var along := (wrist - elbow).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var t := float(link) / COIL_LINKS
	return elbow.lerp(wrist, lerpf(COIL_FROM, COIL_TO, t)) + side.rotated(along, TAU * TURNS * t) * lerpf(COIL_WIDE, COIL_NARROW, t)

## Flies out along a bent line, in front of the hero seen from his feet. Returns how long it is
func pull(from: Vector3, middle: Vector3, to: Vector3, feet: Vector3, solids: Solids, delta: float) -> float:
	var last := _knots
	_knots = []
	_knots.resize(FLIGHT)
	for i in FLIGHT:
		var t := float(i) / (FLIGHT - 1)
		_knots[i] = from.lerp(middle, t).lerp(middle.lerp(to, t), t)
	if not _flies:
		_start = _laid(last, FLIGHT) if last.size() > 1 else _knots.duplicate()
		_thrown = 0.0
		_flies = true
	_thrown = minf(_thrown + delta / TAKE_OFF, 1.0)
	for i in FLIGHT:
		_knots[i] = (_start[i] + from - _start[0]).lerp(_knots[i], smoothstep(0.0, 1.0, _thrown))
	for i in range(1, FLIGHT):
		_knots[i] = solids.before_hero(_knots[i], feet)
	for i in range(1, BESIDE):
		_knots[i] = solids.out_of(_knots[i], solids.near(_knots[i], NEAR, PackedInt32Array()), 1.0)
	_before = last if last.size() == FLIGHT else _knots.duplicate()
	_draw_line()
	return _long(_knots)

func start_over() -> void:
	_knots.clear()
	_flies = false

## The same line with evenly spaced knots
func _laid(line: PackedVector3Array, count: int) -> PackedVector3Array:
	var long := _long(line)
	var laid: PackedVector3Array = [line[0]]
	var i := 1
	var gone := 0.0
	for k in range(1, count):
		var want := long * k / (count - 1)
		while i < line.size() - 1 and gone + line[i - 1].distance_to(line[i]) < want:
			gone += line[i - 1].distance_to(line[i])
			i += 1
		laid.append(line[i - 1].move_toward(line[i], want - gone))
	return laid

func _long(line: PackedVector3Array) -> float:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i - 1].distance_to(line[i])
	return long

func _land(delta: float) -> void:
	_flies = false
	var count := ceili(_long(_knots) / STEP) + 1
	var was := _laid(_before, count)
	_knots = _laid(_knots, count)
	_before.resize(count)
	for i in count:
		_before[i] = _knots[i] - ((_knots[i] - was[i]) * KEEPS).limit_length(FASTEST * delta) / PARTS
	_beat = delta / PARTS

## Hangs, swings and drags on the ground. What gets shorter goes in at the cuff, so the rest follows its own way
func hang(from: Vector3, long: float, ground: Plane, solids: Solids, own: PackedInt32Array, delta: float) -> void:
	if _flies:
		_land(delta)
	if _knots.is_empty() or (not _loose and _knots[0].distance_to(from) > TORN):
		_knots = [from, from + Vector3.DOWN * 0.01]
		_before = _knots.duplicate()
	var count := _knots.size() if _loose else maxi(ceili(long / STEP), 1) + 1
	while _knots.size() > count:
		_knots.remove_at(1)
		_before.remove_at(1)
	while _knots.size() < count:
		var next := _knots[0].lerp(_knots[1], 0.5)
		_before.insert(1, next + _before[1] - _knots[1])
		_knots.insert(1, next)
	var beat := delta / PARTS
	var faster := clampf(beat / maxf(_beat, 0.0001), 0.2, 5.0)
	_beat = beat
	var sways := pow(SWAY, beat * 60.0)
	var slows := Vector3(sways, pow(DRAG, beat * 60.0), sways)
	var drop := Vector3.DOWN * FALL * beat * beat
	var near: Array[PackedInt32Array] = []
	for i in count:
		near.append(solids.near(_knots[i], NEAR, own if _loose else PackedInt32Array()))
	var start := _knots[0]
	var first := STEP if _loose else long - (count - 2) * STEP
	for part in PARTS:
		var k := float(part + 1) / PARTS
		for i in range(0 if _loose else 1, count):
			var now := _knots[i]
			_knots[i] = now + ((now - _before[i]) * faster * slows).limit_length(FASTEST * beat) + drop
			_before[i] = now
		faster = 1.0
		if not _loose:
			_knots[0] = start.lerp(from, k)
		for i in count:
			if i > 0:
				var gap := _knots[i] - _knots[i - 1]
				_knots[i] = _knots[i - 1] + gap * ((first if i == 1 else STEP) / maxf(gap.length(), 0.0001))
			elif not _loose:
				continue
			_knots[i] = solids.out_of(_knots[i], near[i], k)
			var under := ground.distance_to(_knots[i]) - ON_GROUND
			if under < 0.0:
				_knots[i] -= ground.normal * under
				_before[i] = _before[i].lerp(_knots[i], RUB)
	_draw_line()

## Comes off his arm as it is wound and drops
func let_go(elbow: Vector3, wrist: Vector3, share: float, hangs: bool) -> void:
	var links := roundi(COIL_LINKS * clampf(share, 0.0, 1.0))
	var line: PackedVector3Array = []
	for i in links:
		line.append(_coil_place(elbow, wrist, i))
	if hangs:
		line.append_array(_knots)
	if line.size() < 2:
		return
	_knots = _laid(line, maxi(ceili(_long(line) / STEP), 1) + 1)
	_before = _knots.duplicate()
	_flies = false
	_loose = true

func _draw_line() -> void:
	var left := 0.5 * LINK
	for i in range(1, _knots.size()):
		var gap := _knots[i] - _knots[i - 1]
		var long := gap.length()
		if long < 0.0005:
			continue
		var along := gap / long
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		while left < long:
			_put(_knots[i - 1] + along * left, along, side, _drawn)
			left += LINK
		left -= long
	var last := (_knots[-1] - _knots[-2]).normalized()
	var wide := last.cross(Vector3.UP if absf(last.y) < 0.95 else Vector3.RIGHT).normalized()
	_end.show()
	_end.global_transform = Transform3D(Basis(wide, last.cross(wide), last).rotated(last, 0.5), _knots[-1] + last * 0.09)

func finish(has_end: bool) -> void:
	multimesh.visible_instance_count = _drawn
	_end.visible = has_end
	if _drawn == 0:
		hide()

func _put(at: Vector3, along: Vector3, side: Vector3, number: int, twist := TWIST) -> void:
	if _drawn >= MOST:
		return
	var turned := side.rotated(along, PI / 2.0 * (number % 2) + twist)
	multimesh.set_instance_transform(_drawn, Transform3D(Basis(turned * SHAPE.x, along.cross(turned) * SHAPE.y, along * SHAPE.z), at))
	_drawn += 1

func fade(left: float) -> void:
	transparency = 1.0 - left
	_end.transparency = 1.0 - left

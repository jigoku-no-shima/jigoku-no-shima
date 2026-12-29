extends Node3D

const RopeLine := preload("res://cine/boat/rope_line.gd")

const THICK := 0.017
const GAP := 0.0156
const RINGS := 308
const POST := 0.1
const TOP := 0.6
const EDGE := 0.13
const STIFF := 0.88
const KNOT := Vector3(0.0, 0.36, 0.176)
const BEND: Array[Vector3] = [
	Vector3(-8.1, 1.3, -3.4), Vector3(-7.5, 1.25, -1.7), Vector3(-6.4, 1.15, -1.1), Vector3(-5.0, 1.1, -1.12), Vector3(-2.7, 1.5, -0.3),
	Vector3(0.0, 2.4, 1.12), Vector3(1.4, 2.95, 0.75), Vector3(2.6, 3.35, 0.1), Vector3(3.7, 3.2, -0.55), Vector3(4.8, 2.3, -1.05),
	Vector3(5.5, 0.0, -1.18), Vector3(4.8, -2.3, -1.05), Vector3(2.6, -3.35, 0.1), Vector3(0.0, -2.4, 1.12), Vector3(-2.7, -1.5, -0.3),
	Vector3(-5.0, -1.1, -1.12), Vector3(-6.7, -1.35, -0.6),
]
const LEAVE: Array[Vector3] = [Vector3(5.0, -1.1, 1.12), Vector3(7.0, -1.25, 0.2), Vector3(8.0, -1.4, -2.4)]
const ENTER: Array[Vector3] = [Vector3(9.5, 1.3, 0.3), Vector3(7.8, 1.2, 0.7), Vector3(6.3, 1.15, 1.05)]
const TAIL: Array[Vector3] = [Vector3(-8.4, -2.6, 0.0), Vector3(-9.4, -5.2, 0.4), Vector3(-9.8, -9.0, 0.5), Vector3(-9.8, -14.0, 0.5), Vector3(-9.8, -20.0, 0.5)]
const TURNS := 1.5
const STEPS := 18
const TIMES: Array[float] = [0.0, 0.1, 0.33, 0.42, 0.6, 0.69, 0.83, 0.92, 1.0]

@export_range(0.0, 1.0) var untied := 0.0

var _poses: Array[PackedVector3Array] = []
var _rights: Array[Vector3] = []
var _lefts: Array[Vector3] = []
var _start := 4
var _woven := 0

@onready var _rope: RopeLine = %Rope
@onready var _right: Marker3D = %HandRight
@onready var _left: Marker3D = %HandLeft


func _ready() -> void:
	_rope.build(RINGS, THICK, true, 5.0)
	_woven = _start + BEND.size() + STEPS + 1
	_make_poses()
	seek(0.0)


func seek(t: float) -> void:
	var u := clampf(untied, 0.0, 1.0)
	var k := 0
	while k < TIMES.size() - 2 and u > TIMES[k + 1]:
		k += 1
	var s := smoothstep(0.0, 1.0, (u - TIMES[k]) / (TIMES[k + 1] - TIMES[k]))
	var points := _mix(k, s)
	for i in _start:
		points[i].y += 0.012 * sin(t * 1.4) * (1.0 - float(i) / _start)
	var laid := rings(points)
	_rope.lay(laid)
	_right.position = _grip(laid, _rights[k].lerp(_rights[k + 1], s))
	_left.position = _grip(laid, _lefts[k].lerp(_lefts[k + 1], s))


func rings(points: PackedVector3Array) -> PackedVector3Array:
	var out := RopeLine.even(_smooth(points), RINGS, GAP)
	for turn in 8:
		for i in range(1, out.size() - 1):
			var before := (out[i] - out[i - 1]).normalized()
			if before.dot((out[i + 1] - out[i]).normalized()) < STIFF:
				out[i] = out[i].lerp((out[i - 1] + out[i + 1]) / 2.0, 0.5)
	for i in out.size():
		if out[i].x < EDGE:
			out[i].y = maxf(out[i].y, THICK)
	return out


func _grip(laid: PackedVector3Array, hand: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var weight := 0.0001
	var near := 1.0
	for at in laid:
		var gap := at.distance_to(hand)
		near = minf(near, gap)
		if gap < 0.12:
			var w := pow(1.0 - gap / 0.12, 6.0)
			sum += at * w
			weight += w
	return hand.lerp(sum / weight, smoothstep(0.12, 0.05, near))


func _mix(k: int, s: float) -> PackedVector3Array:
	var a := _poses[k]
	var b := _poses[k + 1]
	var out := PackedVector3Array()
	for i in a.size():
		var at := a[i].lerp(b[i], s)
		if k == 2 and i > _woven + 7:
			at += Vector3(0.0, 0.09, 0.0) * sin(s * PI)
		if k == 6 and i >= _start:
			at.y += 0.05 * sin(s * PI)
		if k == 4 and i > _woven + 2:
			at += Vector3(-0.03, 0.0, 0.05) * sin(s * PI)
		out.append(at)
	return out


func _make_poses() -> void:
	var tight := _pose(_knot(BEND, 1.14), _knot(TAIL, 1.0), 1.14, _ring(POST + THICK + 0.002, 0.0, Vector3.ZERO), 0.0)
	_add(tight, KNOT + Vector3(0.045, 0.06, 0.03), KNOT + Vector3(-0.09, -0.03, 0.03))
	var loose := _pose(_knot(BEND, 1.34), _knot(TAIL, 1.15), 1.34, _ring(POST + THICK + 0.006, 0.0, Vector3.ZERO), 0.04)
	_add(loose, KNOT + Vector3(0.05, 0.085, 0.035), KNOT + Vector3(-0.1, -0.02, 0.035))
	var reach := _solve(loose, _pull_up, _woven + 10)
	var up := _pull_up(loose, reach)
	_add(up, up[_woven + 7], KNOT + Vector3(-0.09, -0.02, 0.05))
	var over := up.duplicate()
	var hand := up[_woven + 7]
	_drape(over, _woven + 8, Vector3(0.75, 0.0, 0.65))
	_add(over, hand, KNOT + Vector3(-0.13, 0.02, 0.02))
	var pull := _solve(over, _pull_out, _woven + 3)
	var out := _pull_out(over, pull)
	_add(out, KNOT + Vector3(0.05, 0.05, 0.05), out[_woven + 1])
	var free := out.duplicate()
	var grip := out[_woven + 1]
	_drape(free, _woven + 2, Vector3(-0.45, 0.0, 0.9))
	_sag(free, 0.12)
	for i in BEND.size():
		var s := (i + 1.0) / (BEND.size() + 1.0)
		free[_start + i] = free[3].lerp(Vector3(POST + THICK + 0.012, 0.325, 0.03), s) + Vector3(0.0, -0.03, 0.05) * sin(s * PI)
	_add(free, KNOT + Vector3(0.12, -0.03, 0.03), grip)
	var lifted := free.duplicate()
	var high := _ring(0.185, 0.31, Vector3(0.02, 0.0, 0.01))
	_place(lifted, high)
	_carry(lifted, free, Vector3(0.03, 0.25, 0.05))
	_sag(lifted, 0.1)
	_add(lifted, high[2] + Vector3(0.0, 0.0, 0.05), high[STEPS - 1] + Vector3(0.0, 0.0, 0.04))
	var aside := lifted.duplicate()
	var fallen := _ring(0.15, 0.06, Vector3(0.66, 0.0, 0.14))
	for i in fallen.size():
		fallen[i].y += 0.07 * sin(i * 0.7)
	_place(aside, fallen)
	for i in range(_woven, aside.size()):
		var s := (i - _woven + 1.0) / (aside.size() - _woven)
		aside[i] = fallen[-1] + Vector3(-0.24 * s, 0.1 * sin(s * PI) - 0.25 * s, 0.05 * sin(s * PI) + 0.5 * s)
	aside[1] = Vector3(1.75, 0.16, 0.06)
	aside[2] = Vector3(1.5, 0.12, 0.08)
	aside[3] = Vector3(1.28, 0.14, 0.1)
	for i in BEND.size():
		var s := (i + 1.0) / (BEND.size() + 1.0)
		aside[_start + i] = aside[3].lerp(fallen[0], s) + Vector3(0.0, 0.1, 0.0) * s * (1.0 - s)
	_add(aside, KNOT + Vector3(0.2, 0.12, 0.12), KNOT + Vector3(0.04, 0.14, 0.12))
	var gone := PackedVector3Array()
	var last := aside.size() - 1
	for i in aside.size():
		var s := 5.2 * i / last
		gone.append(Vector3(2.0 - 0.6 * smoothstep(0.0, 1.8, s), 0.28 - minf(s, 1.9), 0.05 + 0.1 * s + maxf(s - 1.7, 0.0)))
	_add(gone, KNOT + Vector3(0.05, 0.02, 0.16), KNOT + Vector3(-0.08, 0.0, 0.14))


func _add(points: PackedVector3Array, right: Vector3, left: Vector3) -> void:
	_poses.append(points)
	_rights.append(right)
	_lefts.append(left)


func _knot(points: Array[Vector3], grow: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for at in points:
		out.append(KNOT + at * THICK * Vector3(lerpf(1.0, grow, 0.8), grow, lerpf(1.0, grow, 1.2)))
	return out


func _pose(weave: PackedVector3Array, tail: PackedVector3Array, grow: float, ring: PackedVector3Array, slack: float) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(2.0, 0.28, 0.05), Vector3(1.4, 0.3, 0.09), Vector3(0.8, 0.33, 0.14), Vector3(0.36, 0.365, 0.178)])
	var turned: Array[Vector3] = []
	for at in BEND:
		turned.append(Vector3(-at.x, at.y, -at.z))
	for i in 3:
		turned[i] = ENTER[i]
		turned[BEND.size() - 3 + i] = LEAVE[i]
	out.append_array(_knot(turned, grow))
	out.append_array(ring)
	out.append_array(weave)
	out.append_array(tail)
	_sag(out, slack)
	return out


func _ring(wide: float, rise: float, shift: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in STEPS + 1:
		var s := float(i) / STEPS
		var angle := -s * TURNS * TAU
		out.append(shift + Vector3(cos(angle) * wide, KNOT.y - 0.032 + 0.064 * s + rise, sin(angle) * wide))
	return out


func _place(points: PackedVector3Array, ring: PackedVector3Array) -> void:
	for i in ring.size():
		points[_woven - ring.size() + i] = ring[i]


func _carry(points: PackedVector3Array, before: PackedVector3Array, by: Vector3) -> void:
	for i in BEND.size():
		var s := float(i) / BEND.size()
		points[_start + i] = before[_start + i] + by * s * s
	for i in range(_woven, points.size()):
		points[i] = before[i] + by * Vector3(-0.6, 1.0, 1.0)


func _sag(points: PackedVector3Array, by: float) -> void:
	points[1].y = 0.3 - by
	points[2].y = 0.33 - by * 0.9
	points[3].y = 0.365 - by * 0.4


func _pull_up(from: PackedVector3Array, reach: float) -> PackedVector3Array:
	var out := from.duplicate()
	out[_woven + 6] += Vector3(-0.17, 0.62, 0.52) * reach
	out[_woven + 7] += Vector3(-0.02, 0.88, 0.8) * reach
	out[_woven + 8] += Vector3(0.14, 0.58, 0.4) * reach
	return out


func _pull_out(from: PackedVector3Array, reach: float) -> PackedVector3Array:
	var out := from.duplicate()
	out[_woven] += Vector3(-0.5, 0.17, 0.46) * reach
	out[_woven + 1] += Vector3(-0.8, 0.0, 0.62) * reach
	out[_woven + 2] += Vector3(-0.46, -0.16, 0.28) * reach
	return out


func _drape(points: PackedVector3Array, first: int, toward: Vector3) -> void:
	var from := points[first - 1]
	var tall := from.y - THICK - 0.004
	for i in range(first, points.size()):
		var s := 1.15 * (i - first + 1.0) / (points.size() - first)
		var fall := maxf(s - 0.05, 0.0)
		points[i] = from + toward * (0.075 * minf(s / 0.075, 1.0) + maxf(fall - tall, 0.0)) + Vector3.DOWN * minf(fall, tall)


func _solve(from: PackedVector3Array, pull: Callable, tip: int) -> float:
	var low := 0.0
	var high := 1.0
	for i in 14:
		var middle := (low + high) / 2.0
		var points: PackedVector3Array = pull.call(from, middle)
		points.resize(tip + 1)
		var path := _smooth(points)
		var long := 0.0
		for j in path.size() - 1:
			long += path[j].distance_to(path[j + 1])
		if long < (RINGS - 1) * GAP:
			low = middle
		else:
			high = middle
	return high


static func _smooth(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		var from := points[i]
		var to := points[i + 1]
		var before := points[i - 1] if i > 0 else from * 2.0 - to
		var after := points[i + 2] if i < last - 1 else to * 2.0 - from
		var span := maxf(sqrt(from.distance_to(to)), 0.01)
		var early := -maxf(sqrt(before.distance_to(from)), 0.01)
		var late := span + maxf(sqrt(to.distance_to(after)), 0.01)
		for j in 6:
			out.append(from.cubic_interpolate_in_time(to, before, after, j / 6.0, span, early, late))
	out.append(points[last])
	return out

extends Node3D

const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const Chain := preload("res://characters/enemies/gozu/gozu_chain.gd")
const WOOD := preload("res://assets/paint/kit_wood_dark.tres")
const CENTER := Vector3(0.0, -0.62, 0.0)
const FALL := 0.42
const COLLAPSE := 0.45
const LEVER := 0.85
const SPRING := 26.0
const DAMP := 1.5
const MOST_LEAN := 0.5
const LYING := 1.12
const LINKS := 9

var down := false
var lift: float = 0.0: set = _set_lift

var _time := randf() * 10.0
var _lean := Vector2.ZERO
var _speed := Vector2.ZERO
var _held := false
var _tween: Tween
var _low := 0.0
var _hang := 0.0
var _yaw := 0.0

@onready var model: Node3D = $Model
@onready var chain: Chain = $Chain
@onready var _door: MeshInstance3D = $Model.find_child("door", true, false)
@onready var _body: MeshInstance3D = $Model.find_child("cage", true, false)

func _ready() -> void:
	_low = position.y
	_hang = chain.hang
	_yaw = rotation.y
	Bits.parts_of(_body.mesh)

func _process(delta: float) -> void:
	_time += delta
	if not _held:
		var step := minf(delta, 0.05)
		_speed += (-_lean * SPRING - _speed * DAMP) * step
		_lean = (_lean + _speed * step).limit_length(MOST_LEAN)
	var idle := Vector2(sin(_time * 1.5 + 1.0), sin(_time * 1.9)) * 0.012
	var tilt := _lean + (Vector2.ZERO if _held else idle)
	basis = Basis(Vector3(-tilt.y, 0.0, tilt.x).normalized(), tilt.length()) * Basis(Vector3.UP, _yaw) if tilt.length() > 0.0001 else Basis(Vector3.UP, _yaw)

func pull(by: Vector3) -> void:
	_held = true
	_speed = Vector2.ZERO
	_lean = Vector2(by.x, by.z).limit_length(LEVER * MOST_LEAN) / LEVER

func let_go() -> void:
	_held = false

func jolt(by: Vector3) -> void:
	_speed += Vector2(by.x, by.z)

func shove(from: Vector3, room: float) -> void:
	var off := Vector2(global_position.x - from.x, global_position.z - from.z)
	if off.length() < room and off.length() > 0.01:
		var wanted := off.normalized() * (room - off.length()) / LEVER
		_speed += (wanted - _lean) * 1.5

func rattle(strength: float) -> void:
	jolt(Vector3(randfn(0.0, 1.0), 0.0, randfn(0.0, 1.0)).normalized() * strength * 12.0)

func _set_lift(amount: float) -> void:
	if is_equal_approx(amount, lift) or down:
		return
	lift = amount
	position.y = _low + lift
	chain.hang = _hang - lift

func roof() -> Vector3:
	return global_position + Vector3.UP * chain.hang

func center() -> Vector3:
	return global_position + CENTER

func body_mesh() -> Mesh:
	return _body.mesh

func take_down() -> void:
	down = true
	_held = false
	model.hide()
	chain.hide()

func fall(ground: float) -> void:
	down = true
	rattle(0.1)
	_tween = create_tween()
	_tween.tween_property(self, ^"position:y", position.y + ground + LYING - global_position.y, FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_burst.bind(ground))
	_tween.tween_property(chain, ^"hang", 0.01, COLLAPSE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(chain, ^"position:y", -LYING + 0.05, COLLAPSE * 0.4)
	_tween.tween_callback(chain.hide)

func _burst(ground: float) -> void:
	model.hide()
	shatter(get_parent(), model.global_transform, _body.mesh, _door, ground, Vector3.ZERO)

static func shatter(parent: Node, at: Transform3D, body: Mesh, door: MeshInstance3D, ground: float, push: Vector3) -> void:
	var parts: Array = [[body, at, null, true]]
	if door != null:
		parts.append([door.mesh, at * door.transform])
	for i in 7:
		parts.append([GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER, Vector3(0.11, 0.7, 0.09), i % 4), at * Transform3D(Basis(), Vector3(sin(i), -1.2, cos(i)) * Vector3(0.45, 0.5, 0.45)), WOOD])
	for i in LINKS:
		parts.append([Chain.link_mesh(), at * Transform3D(Basis(), Vector3(sin(i * 2.4) * 0.2, 0.1 * i, cos(i * 2.4) * 0.2))])
	Bits.burst(parent, parts, ground, push, 3.2)

func mend() -> void:
	if _tween != null:
		_tween.kill()
	down = false
	_held = false
	_lean = Vector2.ZERO
	_speed = Vector2.ZERO
	lift = 0.0
	position.y = _low
	chain.position = Vector3.ZERO
	chain.hang = _hang
	chain.show()
	model.show()

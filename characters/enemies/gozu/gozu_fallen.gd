extends Node3D

const Chain := preload("res://characters/enemies/gozu/gozu_chain.gd")
const Rope := preload("res://characters/enemies/gozu/gozu_rope.gd")
const GRAVITY := 14.0
const LIE := 2.8
const LOOSE := 0.3
const SINK := 0.7
const DEPTH := 0.22
const LIFT := 0.05
const OFF_HIM := 0.55

var _boss: GozuBoss
var _rope := Rope.new()
var _chain: Chain
var _pin: Vector3
var _hold := Callable()
var _speed := 0.0
var _age := -1.0

static func drop(boss: GozuBoss, pin: Vector3, end: Vector3, thick: float, spare: float = 0.0, hold: Callable = Callable()) -> Node3D:
	var fallen: Node3D = new()
	fallen._boss = boss
	fallen._pin = pin
	fallen._hold = hold
	boss.get_parent().add_child(fallen)
	fallen._chain.thick = thick
	fallen._rope.lay(pin, end)
	fallen._rope.length += spare
	if spare > pin.distance_to(end):
		fallen._rope.coil(LOOSE)
	return fallen

func _init() -> void:
	_chain = Chain.new()
	_chain.layers = GozuBoss.BODY_LAYER
	add_child(_chain)

func let_go() -> void:
	_hold = Callable()
	_age = maxf(_age, 0.0)

func _process(delta: float) -> void:
	if not is_instance_valid(_boss):
		queue_free()
		return
	var ground := _boss.global_position.y
	if _hold.is_valid():
		_pin = _hold.call()
	elif _age >= 0.0:
		_age += delta
		_speed += GRAVITY * delta
		_pin.y = maxf(_pin.y - _speed * delta, ground + 0.05)
		if _age > LIE + SINK:
			queue_free()
			return
	var player := _boss.get_player()
	_rope.hero = player.global_position if player != null else Vector3.INF
	_rope.step(delta, _pin, ground + LIFT * _chain.thick, _boss.global_position, OFF_HIM, Vector3.INF)
	var points := _rope.points.duplicate()
	var low := Vector3.DOWN * DEPTH * clampf((_age - LIE) / SINK, 0.0, 1.0)
	for i in points.size():
		points[i] += low
	_chain.along(points)

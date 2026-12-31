extends Node3D

const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const BROKEN := Color(0.36, 0.085, 0.07)
const HERO_WIDE := 0.3
const HERO_HIGH: Array[float] = [0.1, 0.35, 0.6, 0.85, 1.1]

static var _splinter: Material

@export var splinters: int = 10
## Candle and embers, there at night only. They go out with the wood, and the candle falls
@export var lights: Node3D

var broken := false

var _shards: Array[Node3D] = []

@onready var _model: Node3D = $Model
@onready var _model_rest: Transform3D = _model.transform

func _ready() -> void:
	if _splinter == null:
		var look := StandardMaterial3D.new()
		look.albedo_color = BROKEN
		look.vertex_color_use_as_albedo = true
		look.roughness = 0.9
		_splinter = look
	process_priority = 1
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		piece.layers = EnmaBoss.BODY_LAYER

func _process(_delta: float) -> void:
	if lights != null:
		lights.visible = not broken and lights.get_node(^"Lamp")._night > 0.0
	_shards = _shards.filter(is_instance_valid)
	var hero := get_tree().get_first_node_in_group(&"player") as Node3D
	if hero == null:
		return
	for shards in _shards:
		for piece: Dictionary in shards._pieces:
			_push_aside(piece, hero.global_position)

func _push_aside(piece: Dictionary, foot: Vector3) -> void:
	var node: MeshInstance3D = piece["node"]
	var box := node.mesh.get_aabb()
	for high in HERO_HIGH:
		var at := foot + Vector3.UP * high
		var near := node.global_transform * (node.global_transform.affine_inverse() * at).clamp(box.position, box.end)
		var inside := HERO_WIDE - near.distance_to(at)
		if inside <= 0.0:
			continue
		var way := (near - at) * Vector3(1.0, 0.0, 1.0)
		if way.length() < 0.01:
			way = (node.to_global(box.get_center()) - at) * Vector3(1.0, 0.0, 1.0)
		way = way.normalized() if way.length() > 0.01 else Vector3.RIGHT
		node.global_position += way * inside
		var speed: Vector3 = piece["speed"]
		piece["speed"] = speed - way * minf(speed.dot(way), 0.0)

func shatter(push: Vector3, strength: float = 4.0) -> void:
	if broken:
		return
	broken = true
	var parts: Array = []
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false).filter(func(one: MeshInstance3D) -> bool: return one.visible):
		parts.append([piece.mesh, piece.global_transform])
	if lights != null and lights.visible:
		var candle: MeshInstance3D = lights.get_node(^"Lamp/Model").find_child("candle_one", true, false)
		parts.append([candle.mesh, candle.global_transform])
		lights.hide()
	for i in splinters:
		var spot := Vector3(randf_range(-1.4, 1.4), randf_range(0.4, 1.8), randf_range(-0.5, 0.5))
		parts.append([GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER, Vector3(0.14, 0.9, 0.19), i % 4), _model.global_transform * Transform3D(Basis(Vector3.FORWARD, randf() * PI), spot), _splinter])
	_shards.append(Bits.burst(get_parent(), parts, global_position.y, push, strength))
	_model.hide()

func break_part(part: String, push: Vector3) -> void:
	var piece: MeshInstance3D = _model.find_child(part, true, false)
	if broken or piece == null or not piece.visible:
		return
	piece.hide()
	var parts: Array = []
	var box := piece.mesh.get_aabb()
	for i in 13:
		var spot := box.position + box.size * Vector3(randf(), lerpf(0.45, 1.0, randf()), randf())
		var kind := GroundBurst.Debris.Kind.BOARD if i % 3 == 0 else GroundBurst.Debris.Kind.SPLINTER
		var size := Vector3(0.24, 0.62, 0.09) if i % 3 == 0 else Vector3(0.12, 0.6, 0.15)
		parts.append([GroundBurst.Debris.mesh(kind, size, i % 4), piece.global_transform * Transform3D(Basis(Vector3.RIGHT, randf_range(0.8, 2.2)), spot), _splinter])
	_shards.append(Bits.burst(get_parent(), parts, global_position.y, push, 2.6))

func lean(amount: float) -> void:
	_model.transform = Transform3D(Basis(Vector3.RIGHT, amount), Vector3.ZERO) * _model_rest

func mend() -> void:
	broken = false
	_model.transform = _model_rest
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		piece.show()
	_model.show()

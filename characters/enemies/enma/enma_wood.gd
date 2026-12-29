extends Node3D

const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const BROKEN := Color(0.36, 0.085, 0.07)

static var _splinter: Material

@export var splinters: int = 10
## Candle and embers, there at night only. They go out with the wood, and the candle falls
@export var lights: Node3D

var broken := false

@onready var _model: Node3D = $Model
@onready var _model_rest: Transform3D = _model.transform

func _ready() -> void:
	if _splinter == null:
		var look := StandardMaterial3D.new()
		look.albedo_color = BROKEN
		look.vertex_color_use_as_albedo = true
		look.roughness = 0.9
		_splinter = look
	set_process(lights != null)
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		piece.layers = EnmaBoss.BODY_LAYER

func _process(_delta: float) -> void:
	lights.visible = not broken and lights.get_node(^"Lamp")._night > 0.0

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
	Bits.burst(get_parent(), parts, global_position.y, push, strength)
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
	Bits.burst(get_parent(), parts, global_position.y, push, 2.6)

func lean(amount: float) -> void:
	_model.transform = Transform3D(Basis(Vector3.RIGHT, amount), Vector3.ZERO) * _model_rest

func mend() -> void:
	broken = false
	_model.transform = _model_rest
	for piece: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		piece.show()
	_model.show()

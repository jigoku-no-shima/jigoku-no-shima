extends StaticBody3D

const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const RUBBLE := preload("res://assets/cave/gozu_rubble.glb")
const Spot := preload("res://systems/audio/spot_sound.gd")

const SEE_THROUGH := 0.85
const FADES := 6.0

@export var break_sound: AudioStream

var broken := false

var _stump: MeshInstance3D
var _asked := 0
var _clear := 0.0

@onready var _model: Node3D = $Model
@onready var _shape: CollisionShape3D = $Shape

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)

func clear_view() -> void:
	_asked = 2
	set_process(true)

func _process(delta: float) -> void:
	_asked -= 1
	_clear = move_toward(_clear, SEE_THROUGH if _asked > 0 else 0.0, delta / maxf(Engine.time_scale, 0.01) * FADES)
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		part.transparency = _clear
	if _clear <= 0.0 and _asked <= 0:
		set_process(false)

func shatter(push: Vector3) -> void:
	if broken:
		return
	broken = true
	_model.hide()
	_shape.set_deferred(&"disabled", true)
	var rubble := RUBBLE.instantiate()
	var parts: Array = []
	for piece: MeshInstance3D in rubble.find_children("*", "MeshInstance3D", true, false):
		if piece.name == &"stump":
			_stump = MeshInstance3D.new()
			_stump.mesh = piece.mesh
			add_child(_stump)
		else:
			parts.append([piece.mesh, global_transform * piece.transform])
	rubble.free()
	Bits.burst(get_parent(), parts, global_position.y, push, 1.5)
	GozuBoss.dust(get_parent(), global_position, 1.0, 0.0, 1.8)
	if break_sound != null:
		Spot.play_at(get_parent(), break_sound, global_position + Vector3.UP * 1.5)

func mend() -> void:
	broken = false
	_model.show()
	_shape.set_deferred(&"disabled", false)
	if _stump != null:
		_stump.queue_free()
		_stump = null

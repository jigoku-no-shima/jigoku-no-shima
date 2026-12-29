extends StaticBody3D

const Bits := preload("res://characters/enemies/gozu/gozu_bits.gd")
const RUBBLE := preload("res://assets/cave/gozu_rubble.glb")
const Spot := preload("res://systems/audio/spot_sound.gd")

@export var break_sound: AudioStream

var broken := false

var _stump: MeshInstance3D

@onready var _model: Node3D = $Model
@onready var _shape: CollisionShape3D = $Shape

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

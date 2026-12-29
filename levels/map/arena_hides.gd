extends Node

const VIEW_SLACK := 3.0

@export var barrier: ArenaBarrier
@export var unseen: Array[Node3D] = []
@export var far_off: Array[Node3D] = []

var _hidden: Array[Node3D] = []
var _stilled: Array[AnimationMixer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if not is_instance_valid(barrier):
		_show_all()
		set_process(false)
		return
	var closed := barrier.is_up() and _is_camera_inside()
	if closed and _hidden.is_empty():
		for part in unseen:
			if is_instance_valid(part) and part.visible:
				part.visible = false
				_hidden.append(part)
				_still(part)
		for part in far_off:
			if is_instance_valid(part):
				_still(part)
	elif not closed:
		_show_all()


func _is_camera_inside() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var off := camera.global_position - barrier.global_position
	return Vector2(off.x, off.z).length() < barrier.radius + VIEW_SLACK


func _still(part: Node3D) -> void:
	for mixer: AnimationMixer in part.find_children("*", "AnimationMixer", true, false):
		if mixer.active:
			mixer.active = false
			_stilled.append(mixer)


func _show_all() -> void:
	for part in _hidden:
		if is_instance_valid(part):
			part.visible = true
	_hidden.clear()
	for mixer in _stilled:
		if is_instance_valid(mixer):
			mixer.active = true
	_stilled.clear()

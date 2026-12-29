extends Node3D

const MODEL := preload("res://assets/cave/onibi.glb")
const SIZE := 0.42
const LIGHT := 2.2
const REACH := 5.0
const HOME := Vector3(0.0, -0.78, 0.0)
const SHY := 0.17
const RISE := 1.6
const HIDDEN := 0.14
const HIDE := 2.4
const SINK := 0.16

var cage: Node3D
var carrier: Node3D
var scared_of: Node3D
var hiding := false

var _time := randf() * 20.0
var _fear := 0.0
var _hid := 0.0
var _gone := -1.0
var _from: Vector3
var _light: OmniLight3D

static func put_in(in_cage: Node3D) -> Node3D:
	var spirit: Node3D = new()
	spirit.cage = in_cage
	in_cage.get_parent().add_child(spirit)
	return spirit

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(MODEL.instantiate())
	_light = OmniLight3D.new()
	_light.light_color = Color(0.408, 0.816, 0.847)
	_light.omni_range = REACH
	add_child(_light)

func _process(delta: float) -> void:
	if get_tree().paused and not _on_show():
		return
	_time += delta
	if _gone >= 0.0:
		_fly(delta)
		return
	_fear = move_toward(_fear, 1.0 if is_instance_valid(scared_of) else 0.0, delta * 2.5)
	_hid = move_toward(_hid, 1.0 if hiding else 0.0, delta * HIDE)
	var bob := Vector3(sin(_time * 2.1) * 0.05, sin(_time * 3.1) * 0.04, cos(_time * 1.7) * 0.04) * (1.0 - _fear * 0.7)
	bob += Vector3(sin(_time * 41.0), sin(_time * 53.0), 0.0) * 0.008 * _fear
	var place := (carrier if is_instance_valid(carrier) else cage).global_transform * (HOME + bob)
	if is_instance_valid(scared_of):
		_from = ((place - scared_of.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	global_position = place + _from * SHY * maxf(_fear, _hid) + Vector3.DOWN * SINK * _hid
	_show(lerpf(1.0, HIDDEN, smoothstep(0.0, 1.0, _hid)) * (1.0 - _fear * 0.25))

func _show(amount: float) -> void:
	scale = Vector3.ONE * SIZE * maxf(amount, 0.02)
	_light.light_energy = LIGHT * amount

func leave() -> void:
	if _gone < 0.0:
		_gone = 0.0
		_from = global_position

func is_leaving() -> bool:
	return _gone >= 0.0

func _fly(delta: float) -> void:
	_gone += delta / RISE
	if _gone >= 1.0:
		queue_free()
		return
	var turn := _gone * 9.0
	var wide := 0.55 * sin(_gone * PI)
	global_position = _from + Vector3(sin(turn) * wide, 4.2 * _gone * _gone + 0.6 * _gone, (1.0 - cos(turn)) * wide * 0.6)
	_show(minf((1.0 - _gone) * 2.2, 1.15) * lerpf(lerpf(1.0, HIDDEN, _hid), 1.0, minf(_gone * 6.0, 1.0)))

func _on_show() -> bool:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	return cutscene != null and cutscene.is_playing()

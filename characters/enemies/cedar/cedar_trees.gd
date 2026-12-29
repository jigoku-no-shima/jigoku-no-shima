extends Node

const REACH := 36.0
const AWAKE_REACH := 75.0
const LEAN := deg_to_rad(13.0)
const BREATH := deg_to_rad(1.1)
const TURN_PACE := 1.6
const SITTING := 6.0
const Sapling := preload("res://characters/enemies/cedar/sapling.gd")

var lean: float = 0.0
var breath: float = 1.0
var toward := Vector3.ZERO

var sapling: Node3D

var _models: Array[Node3D] = []
var _rests: Array[Transform3D] = []
var _clock := 0.0
var _swayed := false

@onready var cedar := get_parent() as CedarBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_find.call_deferred()

func _find() -> void:
	sapling = cedar.get_parent().get_node_or_null(^"Sapling")
	if sapling is Sapling:
		(sapling as Sapling).belong_to(cedar)
	var trees := cedar.get_parent().get_node_or_null(^"Trees")
	if trees == null:
		return
	for tree in trees.get_children():
		var model := tree.get_node_or_null(^"Model") as Node3D
		if model != null and tree is Node3D and cedar.horizontal_distance_to((tree as Node3D).global_position) < REACH:
			_models.append(model)
			_rests.append(model.transform)

func breath_time() -> float:
	return cedar.anim_player.current_animation_position / SITTING if cedar.anim_player.current_animation == &"tend" else _clock / 4.0

func _physics_process(delta: float) -> void:
	_clock += delta
	var player := cedar.get_player()
	if player == null or cedar.horizontal_distance_to(player.global_position) > AWAKE_REACH:
		if _swayed:
			_rest()
		return
	toward = player.global_position if toward == Vector3.ZERO else toward.lerp(player.global_position, 1.0 - exp(-TURN_PACE * delta))
	var wave := sin(breath_time() * TAU) * BREATH * breath
	_swayed = true
	if is_instance_valid(sapling) and sapling is Sapling:
		(sapling as Sapling).sway = ((sapling.global_position - cedar.global_position) * Vector3(1.0, 0.0, 1.0)).normalized() * wave
	for i in _models.size():
		if not is_instance_valid(_models[i]):
			continue
		var tree := _models[i].get_parent() as Node3D
		var out := (tree.global_position - cedar.global_position) * Vector3(1.0, 0.0, 1.0)
		var ahead := (toward - tree.global_position) * Vector3(1.0, 0.0, 1.0)
		var tip := ahead.normalized() * LEAN * lean + out.normalized() * wave
		var axis := (tree.global_basis.orthonormalized().inverse() * Vector3.UP.cross(tip))
		_models[i].transform = _rests[i] if axis.length() < 0.0001 else Transform3D(Basis(axis.normalized(), axis.length()), Vector3.ZERO) * _rests[i]

func _rest() -> void:
	_swayed = false
	if is_instance_valid(sapling) and sapling is Sapling:
		(sapling as Sapling).sway = Vector3.ZERO
	for i in _models.size():
		if is_instance_valid(_models[i]):
			_models[i].transform = _rests[i]

func _exit_tree() -> void:
	_rest()

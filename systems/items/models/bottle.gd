class_name Bottle
extends Node3D

const FIST := Vector3(-0.0052, 0.0265, 0.0026)
const AHEAD := Vector3(0.49, 0.61, 0.62)
const FLIGHT := 0.55

## Height up the bottle where the hand closes round it
@export var grip: float = 0.05
## How thick it is there, from the middle out
@export var girth: float = 0.05
@export var spout: float = 0.15
## Height up the bottle where he carries it
@export var neck: float = 0.1

var drinking: float = 0.0
var at_mouth := Transform3D.IDENTITY
var _cork: Node3D
var _corked: bool = true

func _ready() -> void:
	_cork = find_child("*_cork", true, false) as Node3D

func lose_cork() -> void:
	_corked = false

func flick_cork() -> void:
	_corked = false
	var flying := _cork.duplicate() as Node3D
	var from := _cork.global_transform
	_world().add_child(flying)
	flying.global_transform = from
	flying.show()
	var away := global_basis.orthonormalized() * Vector3(0.0, 1.5, 0.0) + global_basis.orthonormalized().x * 0.7
	var flight := flying.create_tween()
	flight.tween_method(func(t: float) -> void:
		flying.global_position = from.origin + away * t + Vector3.DOWN * 4.9 * t * t
		flying.rotation.x = t * 22.0
	, 0.0, FLIGHT, FLIGHT)
	flight.tween_callback(flying.queue_free)

func _world() -> Node:
	return get_tree().get_first_node_in_group(&"player").get_parent()

func _process(_delta: float) -> void:
	if drinking == 0.0:
		_corked = true
	_cork.visible = _corked
	var hand := (get_parent() as Node3D).global_basis.orthonormalized()
	var ahead := hand * AHEAD
	ahead.y = 0.0
	if ahead.length() < 0.05:
		return
	ahead = ahead.normalized()
	var side := Vector3.UP.cross(ahead).normalized()
	var to_hand := hand.inverse()
	var hanging := Transform3D(to_hand * Basis(side, Vector3.UP, ahead), FIST - to_hand * Vector3.UP * neck)
	transform = hanging.interpolate_with(at_mouth, drinking)

class_name Animal
extends Node3D

const GROW_TIME := 0.6

var spot: AnimalSpot
var perch: Marker3D
var gone: bool = false

var _grow: Tween

@onready var anim: AnimationPlayer = $Model/AnimationPlayer


func settle(home: Transform3D) -> void:
	global_transform = home.orthonormalized()
	gone = false
	show()
	set_process(true)
	_resize(0.01, 1.0, GROW_TIME)


func scare(_from: Vector3, _motion: Vector3) -> void:
	pass


func leave() -> void:
	pass


func is_busy() -> bool:
	return false


func vanish() -> void:
	gone = true
	perch = null
	hide()
	anim.pause()
	set_process(false)


func _resize(from: float, to: float, time: float) -> void:
	if _grow != null:
		_grow.kill()
	scale = Vector3.ONE * from
	_grow = create_tween()
	_grow.tween_property(self, ^"scale", Vector3.ONE * to, time)

class_name AmbienceCall
extends Node

@export var sounds: Array[AudioStream] = []
@export var volume_db: float = 0.0
@export_range(0.0, 0.3) var pitch_spread: float = 0.05
@export var gap := Vector2(10, 25)
@export_flags("Day", "Dusk", "Night", "Dawn") var times: int = 15
@export var distance := Vector2(8, 25)
@export var height := Vector2(0, 5)
@export_group("Comes from")
@export var source: Node3D
@export var source_name: String = ""
@export var clip: StringName = &""

var wait := 0.0
var _last: AudioStream


func _ready() -> void:
	wait = randf_range(0.0, gap.y)


func next_sound() -> AudioStream:
	var others := sounds.filter(func(sound: AudioStream) -> bool: return sound != _last)
	_last = (sounds if others.is_empty() else others).pick_random()
	return _last


func place(from: Vector3) -> Variant:
	if source == null:
		return from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(distance.x, distance.y) + Vector3.UP * randf_range(height.x, height.y)
	var near := _things().filter(func(thing: Node3D) -> bool: return thing.global_position.distance_to(from) <= distance.y)
	if near.is_empty():
		return null
	var thing: Node3D = near.pick_random()
	if clip != &"" and thing is Animal:
		thing.anim.play(clip, 0.08)
		thing.anim.queue(&"idle")
	return thing.global_position + Vector3.UP * randf_range(height.x, height.y)


func _things() -> Array[Node3D]:
	var things: Array[Node3D] = []
	for child: Node3D in source.find_children(source_name + "*", "Node3D", false, false):
		if child is AnimalSpot:
			for animal: Animal in child.animals():
				if not animal.gone and not animal.is_busy():
					things.append(animal)
		elif child.is_visible_in_tree():
			things.append(child)
	return things

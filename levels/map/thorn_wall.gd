## Blocks a path until a mission is done, then disappears with everything under it
extends Node3D

## Mission that clears this wall when complete
@export var removed_by_mission: StringName = &""

func _ready() -> void:
	Missions.changed.connect(_check)
	_check()

func _check() -> void:
	if removed_by_mission != &"" and Missions.is_done(removed_by_mission):
		queue_free()

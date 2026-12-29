extends Node

var parts: Array[Node] = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part in parts:
			if is_instance_valid(part):
				part.free()

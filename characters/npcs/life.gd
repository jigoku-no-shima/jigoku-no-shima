extends Node


func _ready() -> void:
	var npc := get_parent() as NPC
	await npc.ready
	if npc.gestures == null:
		return
	var life := NpcLife.new()
	life.name = "Life"
	life.npc = npc
	npc.gestures.get_skeleton().add_child(life)
	npc.gestures.get_skeleton().move_child(life, npc.gestures.get_index() + 3)

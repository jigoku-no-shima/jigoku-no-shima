extends Node


func _ready() -> void:
	var npc := get_parent() as EscortNPC
	await npc.ready
	if npc.gestures != null:
		KairiFeel.on(npc)

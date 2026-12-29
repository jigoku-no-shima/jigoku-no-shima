extends Node3D

const SpiritCage := preload("res://levels/map/spirit_cage.gd")

func _ready() -> void:
	Save.register("spirit_cages", self)

func save_state() -> Dictionary:
	var open: Array[String] = []
	for child in get_children():
		if child is SpiritCage and child.is_open:
			open.append(String(child.name))
	return {"open": open}

func load_state(data: Dictionary) -> void:
	var open: Array = data.get("open", [])
	for child in get_children():
		if child is SpiritCage and String(child.name) in open:
			child.open_now()

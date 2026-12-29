## One place on the hero: its slot, its name and the thing worn there
extends Control

const FAINT := 0.4

@export var part := ""
@export var takes: Array[StringName] = []

@onready var slot: InventorySlot = $Slot
@onready var _stroke: Control = $Stroke
@onready var _part: Label = $Part
@onready var _name: Label = $Name


func _ready() -> void:
	_part.text = part
	StatBar.dress(_stroke, _stroke.size, Color.BLACK)
	_stroke.draw.connect(func() -> void: StatBar.draw_ink(_stroke, Rect2(Vector2.ZERO, _stroke.size), 0.0, 0.0, 0.0, 1.0))


func fits(item: ItemData) -> bool:
	return item is EquipmentData and (item as EquipmentData).slot in takes


## other shows a two-handed weapon that keeps this hand busy
func show_worn(item: ItemData, count: int, other := false) -> void:
	slot.show_stack({} if item == null else {"id": item.id, "count": count})
	InventorySlot.set_faint(slot, other)
	_part.text = "In hand" if item is FoodData else part
	_name.text = "" if item == null else item.display_name
	_name.modulate.a = FAINT if other else 1.0


func _gui_input(event: InputEvent) -> void:
	slot._gui_input(event)

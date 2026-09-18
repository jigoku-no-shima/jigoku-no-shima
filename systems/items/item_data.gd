## Base item
class_name ItemData
extends Resource

@export var id: StringName = &""
@export var display_name: String = "Item"
@export var buy_price: int = 0
@export var sell_price: int = 0
@export_range(1, 999) var max_stack: int = 99
@export var icon: Texture2D
@export var model: PackedScene

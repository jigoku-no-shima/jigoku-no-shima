## Base item
class_name ItemData
extends Resource

## Kind of item. Saved as a number in each .tres
enum Category { UNSET, WEAPON, CROP, MISSION, TOOL, ENEMY_DROP, CONSUMABLE }

@export var id: StringName = &""
@export var display_name: String = "Item"
@export_multiline var description: String = ""
@export var category: Category = Category.UNSET
@export var buy_price: int = 0
@export var sell_price: int = 0
## Off means no merchant sells it
@export var buyable: bool = true
## Off means no merchant buys it
@export var sellable: bool = true
@export_range(1, 999) var max_stack: int = 99
## One of a kind: the bag never holds more than one (the Halo)
@export var unique: bool = false
@export var icon: Texture2D
@export var picture: Texture2D
@export var model: PackedScene

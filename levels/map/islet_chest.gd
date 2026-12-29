extends StaticBody3D

@export var save_id: String = "islet_chest"
@export var coins: int = 150
@export var item_id: StringName = &""
@export var item_count: int = 1
@export var interact_prompt: String = "Press {key} to open the chest"

@onready var _look: Node3D = $Opening

const KNEEL_LOCK := 1.05
const STAND_OFF := 0.62

var _taken := false
var _opening := false

func _ready() -> void:
	Save.register(save_id, self)
	$Model/chest_treasure.visible = coins > 0
	_look.poured.connect(_give)
	_look.finished.connect(_tell)

func is_interactable() -> bool:
	return not _taken and not _opening

func start_dialogue(player: Player) -> void:
	if item_id != &"" and not Inventory.can_add(item_id, item_count):
		_refuse()
		return
	_opening = true
	_look.open(player, coins, _item(), item_count)
	var act := HandAct.quick(player, &"chest", global_position, KNEEL_LOCK)
	act.spare()
	var away := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	act.approach(global_position + away.normalized() * STAND_OFF)

func burst(player: Player) -> void:
	if _taken or _opening or item_id != &"" and not Inventory.can_add(item_id, item_count):
		return
	_opening = true
	_look.open(player, coins, _item(), item_count, true)

func _item() -> ItemData:
	return Items.get_item(item_id) if item_id != &"" else null

func _refuse() -> void:
	Missions.notify("", "Your inventory is full. Make room for the %s, then come back." % _item().display_name)

func _give() -> void:
	if item_id != &"" and not Inventory.add(item_id, item_count):
		_opening = false
		_look.shut()
		_refuse()
		return
	_taken = true
	Money.add(coins)

func _tell() -> void:
	if coins > 0:
		Missions.obtained_coins(coins)
	if item_id != &"":
		Missions.obtained(_item(), item_count)

func save_state() -> Dictionary:
	return {"taken": _taken}

func load_state(data: Dictionary) -> void:
	_taken = data.get("taken", false)
	if _taken:
		_look.show_open()

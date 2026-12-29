extends StaticBody3D

const Act := preload("res://levels/map/secrets/act.gd")

@export var save_id: String = ""
@export var item_id: StringName = &""
@export var interact_prompt: String = "Press {key} to pick it up"
@export var find_sound: AudioStream

var _taken := false
var _act: Act


func _ready() -> void:
	Save.register(save_id, self)


func is_interactable() -> bool:
	return not _taken and _act == null


func start_dialogue(player: Player) -> void:
	var item := Items.get_item(item_id)
	if not Inventory.can_add(item_id, 1):
		Missions.notify("", "Your inventory is full. Make room for the %s, then come back." % item.display_name)
		return
	_act = _begin(player)
	_act.ended.connect(_on_ended)


func _begin(_player: Player) -> Act:
	return null


func _put_back() -> void:
	pass


func _take() -> void:
	if not _taken and Inventory.add(item_id, 1):
		_taken = true


func _on_ended(_whole: bool) -> void:
	_act = null
	if _taken:
		_set_taken(true)
		Missions.obtained(Items.get_item(item_id))
	else:
		_put_back()


func save_state() -> Dictionary:
	return {"taken": _taken}


func load_state(data: Dictionary) -> void:
	_set_taken(data.get("taken", false) == true)


func _set_taken(taken: bool) -> void:
	_taken = taken
	visible = not taken


func _toward(player: Player, away: float) -> Vector3:
	var way := player.global_position - global_position
	way.y = 0.0
	if way.length() < 0.05:
		way = global_basis.z
	return global_position + way.normalized() * away

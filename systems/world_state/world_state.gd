extends Node

var _npcs: Dictionary[String, NPC] = {}
var _items: Dictionary[String, CarryItem] = {}
var _gone: Array[String] = []
var _handing: Dictionary[String, Node3D] = {}
var _bosses: Dictionary[String, ArenaBoss] = {}
## Bosses beaten so far, by node path, kept gone after loading
var _beaten: Array[String] = []
## What a boss dropped while the bag was full. Goes into the bag as soon as there is room
var _owed: Array[String] = []

func _ready() -> void:
	var game := get_parent()
	for node in game.find_children("*", "CharacterBody3D", true, false):
		var npc := node as NPC
		if npc != null:
			_npcs[String(game.get_path_to(npc))] = npc
		var boss := node as ArenaBoss
		if boss != null:
			var boss_key := String(game.get_path_to(boss))
			_bosses[boss_key] = boss
			boss.beaten.connect(_on_beaten.bind(boss_key))
	for node in game.find_children("*", "RigidBody3D", true, false):
		var item := node as CarryItem
		if item != null:
			var key := String(game.get_path_to(item))
			_items[key] = item
			item.delivered.connect(_on_delivered.bind(key))
	add_to_group(&"world_state")
	Inventory.changed.connect(_pay_owed)
	Save.register("world", self)

func save_state() -> Dictionary:
	var npcs := {}
	for key in _npcs:
		npcs[key] = _npcs[key].save_state()
	var items := {}
	for key in _items:
		var item := _items[key]
		var at := item.global_position
		var turn := item.global_rotation
		items[key] = {
			"position": [at.x, at.y, at.z],
			"rotation": [turn.x, turn.y, turn.z],
			"held": item.is_held,
		}
	var gone := _gone.duplicate()
	for key in _handing:
		if is_instance_valid(_handing[key]) and (_handing[key] as NPC).is_thanking():
			gone.erase(key)
			var at := (_handing[key] as NPC).global_position
			items[key] = {"position": [at.x, at.y, at.z], "rotation": [0.0, 0.0, 0.0], "held": true}
	return {"npcs": npcs, "items": items, "gone": gone, "beaten": _beaten, "owed": _owed}

func owe(id: StringName) -> void:
	_owed.append(String(id))

func _pay_owed() -> void:
	for id in _owed.duplicate():
		if not _owed.has(id) or not Inventory.can_add(StringName(id), 1):
			continue
		_owed.erase(id)
		Inventory.add(StringName(id), 1)
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.show_reward(0, StringName(id), true)

func load_state(data: Dictionary) -> void:
	_owed.clear()
	for id in _part(data, "owed", []):
		if Items.exists(StringName(str(id))):
			_owed.append(str(id))
	_pay_owed.call_deferred()
	var npcs: Dictionary = _part(data, "npcs", {})
	_report_unknown(npcs, _npcs, "NPC")
	for key in _npcs:
		_npcs[key].load_state(_part(npcs, key, {}))
	for key in _part(data, "gone", []):
		var id := str(key)
		if _items.has(id):
			_items[id].queue_free()
			_items.erase(id)
			_gone.append(id)
		elif not _gone.has(id):
			push_error("WorldState: no carry item at %s, so it is not removed" % id)
	for key in _part(data, "beaten", []):
		var boss_key := str(key)
		if _bosses.has(boss_key):
			_bosses[boss_key].remove_beaten()
			_bosses.erase(boss_key)
			_beaten.append(boss_key)
		elif not _beaten.has(boss_key):
			push_error("WorldState: no boss at %s, so it is not removed" % boss_key)
	var items: Dictionary = _part(data, "items", {})
	_report_unknown(items, _items, "carry item")
	var player := get_tree().get_first_node_in_group("player") as Player
	for key in _items:
		if items.has(key):
			_place(_items[key], _part(items, key, {}), player)

func _on_delivered(receiver: Node3D, key: String) -> void:
	if receiver is NPC:
		_handing[key] = receiver
	_items.erase(key)
	_gone.append(key)

func _on_beaten(key: String) -> void:
	_bosses.erase(key)
	if not _beaten.has(key):
		_beaten.append(key)

func _place(item: CarryItem, spot: Dictionary, player: Player) -> void:
	var at := _vector(spot, "position", item.global_position)
	var turn := _vector(spot, "rotation", item.global_rotation)
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.global_transform = Transform3D(Basis.from_euler(turn), at)
	if spot.get("held", false) == true and player != null:
		player.pick_up(item)

func _report_unknown(saved: Dictionary, known: Dictionary, what: String) -> void:
	for key in saved:
		if not known.has(key):
			push_error("WorldState: no %s at %s, its saved state is dropped" % [what, key])

func _part(data: Dictionary, key: Variant, fallback: Variant) -> Variant:
	var value: Variant = data.get(key, fallback)
	if typeof(value) != typeof(fallback):
		push_error("WorldState: saved %s has the wrong type, using default" % key)
		return fallback
	return value

func _vector(spot: Dictionary, key: String, fallback: Vector3) -> Vector3:
	if not spot.has(key):
		return fallback
	var saved: Variant = spot[key]
	if not (saved is Array and saved.size() == 3 and saved.all(_is_number)):
		push_error("WorldState: saved %s is not three numbers, using default" % key)
		return fallback
	return Vector3(saved[0], saved[1], saved[2])

func _is_number(value: Variant) -> bool:
	return value is float or value is int

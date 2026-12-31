extends RefCounted

const MAIN: Array[StringName] = [
	&"where_am_i", &"seek_the_elder", &"lost_kairi", &"field_work", &"shore_pests", &"foul_water",
	&"sticky_situation", &"broken_twig", &"splinter", &"find_joen", &"tetsus_charm", &"the_seal",
	&"warden", &"caged_spirits", &"the_summit", &"jigoku_no_shima", &"the_truth", &"lantern_night",
]
const SIDE: Dictionary[StringName, StringName] = {
	&"kairis_flower": &"tetsus_charm",
	&"smithing_cube": &"caged_spirits",
	&"the_boat": &"lantern_night",
}
const SHRINES: Dictionary[StringName, StringName] = {
	&"village": &"seek_the_elder", &"forest": &"lost_kairi", &"pass": &"splinter",
	&"cave": &"the_seal", &"summit_path": &"caged_spirits",
}
const HINTS: Array[String] = ["move", "attack", "lock_on", "hotbar", "food", "shrine", "menus"]
const TOY_BOAT_STEP := 4
const HELD_FIRST: Array[StringName] = [&"sword", &"torch"]

var coins := Money.START_BALANCE
var bag: Dictionary[StringName, int] = {}
var talk_after := &""
var _mission: StringName
var _step: int
var _main: StringName
var _done: Array[StringName] = []
var _passed: Array[StringName] = []
var _beaten: Array[StringName] = []
var _carried := &""
var _game: Node
var _bosses: Array[Boss] = []
var _gifts: Dictionary[StringName, StringName] = {}


func _init(game: Node, mission: StringName, step: int) -> void:
	_game = game
	_mission = mission
	_step = step
	for body in game.find_children("*", "CharacterBody3D", true, false):
		if body is Boss:
			_bosses.append(body)
	for spot in game.find_children("*", "Node3D", true, false):
		if spot.get(&"spot_id") is StringName and spot.get(&"gives_item") is StringName:
			_gifts[spot.get(&"spot_id")] = spot.get(&"gives_item")
	if mission != &"":
		var now: MissionStep = Missions.get_mission(mission).steps[step]
		if now.kind == MissionStep.Kind.ESCORT:
			_step = step - 1
			talk_after = now.target
	_main = SIDE.get(mission, mission)
	_done = MAIN.slice(0, MAIN.size() if mission == &"" else MAIN.find(_main))
	for id in _done:
		_play(id, Missions.get_mission(id).steps.size())
		_reward(Missions.get_mission(id))
	if _main != _mission:
		_play(_main, 0)
	if _mission != &"":
		_play(_mission, _step)


func _play(id: StringName, steps: int) -> void:
	var mission := Missions.get_mission(id)
	for item in mission.start_items:
		_gain(item)
	for step: MissionStep in mission.steps.slice(0, steps):
		_pass(step)
	if id == &"the_boat" and steps == TOY_BOAT_STEP:
		_gain(&"toy_boat")


func _pass(step: MissionStep) -> void:
	_passed.append(step.target)
	match step.kind:
		MissionStep.Kind.PICK_UP:
			if step.target == &"smithing_cube":
				_carried = step.target
			else:
				_gain(step.target, step.amount)
		MissionStep.Kind.DEFEAT:
			_beat(step.target)
		MissionStep.Kind.TALK:
			if _gifts.has(step.target) and _gifts[step.target] != &"":
				_gain(_gifts[step.target])
			if step.each_gives != &"":
				_gain(step.each_gives, step.everyone.size())
			if step.item != &"":
				bag[step.item] = bag.get(step.item, 0) - step.amount
				if bag[step.item] <= 0:
					bag.erase(step.item)


func _beat(id: StringName) -> void:
	for boss in _bosses:
		if boss.enemy_id == id:
			_beaten.append(id)
			coins += boss.coin_reward
			if boss.drop_item_id != &"":
				_gain(boss.drop_item_id)


func _reward(mission: MissionData) -> void:
	coins += mission.reward_money
	if mission.reward_item != &"":
		_gain(mission.reward_item)


func _gain(id: StringName, amount := 1) -> void:
	bag[id] = bag.get(id, 0) + amount


func build(kept: Dictionary, at: Variant) -> Dictionary:
	var active: Array[String] = []
	var steps := {}
	if _main != &"":
		active.append(String(_main))
		steps[String(_main)] = 0
	if _mission != _main:
		active.append(String(_mission))
	if _mission != &"":
		steps[String(_mission)] = _step
	var player := {"shrines": _shrines()}
	if at is Vector3:
		player["position"] = [at.x, at.y + 1.0, at.z]
	return {
		"missions": {
			"active": active, "steps": steps, "tracked": String(_mission),
			"done": _done.map(func(id: StringName) -> String: return String(id)),
		},
		"inventory": _inventory(kept, player),
		"money": {"balance": coins},
		"player": player,
		"hints": {"shown": HINTS},
		"world": _world(at) if _game.is_inside_tree() else {},
		"spirit_cages": {"open": _open_cages()},
		"bathhouse_mallet": {"taken": &"wooden_mallet" in _passed},
	}


func _shrines() -> Array[String]:
	var prayed: Array[String] = []
	for shrine in SHRINES:
		if SHRINES[shrine] in _done:
			prayed.append(String(shrine))
	return prayed


func _inventory(kept: Dictionary, player: Dictionary) -> Dictionary:
	var slots: Array = []
	slots.resize(Inventory.capacity())
	slots.fill({})
	var state := {"slots": slots, "mission": {}, "equipped": {}, "gear": {}}
	var owned: Array[String] = []
	var worn: Array[String] = []
	if not kept.is_empty():
		state["slots"] = kept["inventory"]["slots"].duplicate(true)
		state["equipped"] = kept["inventory"]["equipped"]
		state["gear"] = kept["inventory"]["gear"]
		worn.assign(kept["equipped"])
		for slot: Dictionary in state["slots"]:
			owned.append(slot.get("id", ""))
		owned.append_array(state["gear"].values())
	slots = state["slots"]
	var order: Array = range(Hotbar.first_slot(), slots.size()) + range(Hotbar.first_slot())
	for id in bag:
		if Items.get_item(id).category == ItemData.Category.MISSION:
			state["mission"][String(id)] = bag[id]
			continue
		if String(id) in owned:
			continue
		for i: int in order:
			if slots[i].is_empty():
				slots[i] = {"id": String(id), "count": bag[id]}
				if kept.is_empty() and id in HELD_FIRST:
					worn.append(String(id))
					if id == &"sword":
						state["equipped"]["sword"] = i
				break
	player["equipped"] = worn
	return state


func _world(at: Variant) -> Dictionary:
	var gone: Array[String] = []
	for boss in _bosses:
		if boss is ArenaBoss and boss.enemy_id in _beaten:
			gone.append(String(_game.get_path_to(boss)))
	var items := {}
	if _carried != &"" and at is Vector3:
		for item: CarryItem in _game.get_tree().get_nodes_in_group(CarryItem.GROUP):
			if item.item_id == _carried:
				items[String(_game.get_path_to(item))] = {"position": [at.x, at.y + 1.0, at.z], "rotation": [0.0, 0.0, 0.0], "held": true}
	return {"beaten": gone, "items": items}


func _open_cages() -> Array[String]:
	var open: Array[String] = []
	for cage in _game.get_node(^"Map/Cave/Cages").get_children():
		if cage.get(&"spot_id") in _passed:
			open.append(String(cage.name))
	return open

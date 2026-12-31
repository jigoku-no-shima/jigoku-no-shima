extends RefCounted

const FISH := &"test_fish"
const SWORD := &"test_sword"
const BAIT := &"test_bait"
const KEY := &"test_key"


static func register_items() -> void:
	_ensure(make(FISH, ItemData.Category.CROP, 99, 10, 4))
	_ensure(make(SWORD, ItemData.Category.WEAPON, 1, 50, 20))
	_ensure(make(BAIT, ItemData.Category.TOOL, 5, 2, 1))
	_ensure(make(KEY, ItemData.Category.MISSION))


static func make(id: StringName, category: int, max_stack := 99, buy := 0, sell := 0) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.set("category", category)
	item.max_stack = max_stack
	item.buy_price = buy
	item.sell_price = sell
	return item


## Wait for cond, or false after seconds. Works while paused, unlike GUT's waits
static func wait_for(tree: SceneTree, cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() >= end:
			return false
		await tree.process_frame
	return true


## Press Wake Up on the death screen, then wait for the screen to go. False if it never offers it
static func wake_up(tree: SceneTree) -> bool:
	var screen := tree.get_first_node_in_group(&"death_screen")
	if not await wait_for(tree, func() -> bool: return screen._waiting, 5.0):
		return false
	screen._wake.pressed.emit()
	return await wait_for(tree, func() -> bool: return not screen._showing, 3.0)


## True while a mission popup shows, as a box with OK or as a moment over the game
static func popup_shown() -> bool:
	return Dialogue.active or Missions._moment.visible


## What the popup on screen is about, like "Mission Complete"
static func popup_kind() -> String:
	return Missions._moment._title.text if Missions._moment.visible else Dialogue.speaker_label.text


## Press OK on a box, or let a moment end now
static func close_popup() -> void:
	if Missions._moment.visible:
		Missions._moment.stop()
	if Dialogue.active:
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)


## Give the player a copy if he has none, then equip it
static func equip(player: Player, id: StringName) -> void:
	if Inventory.count(id) == 0 and not Inventory.add(id, 1):
		Inventory.load_state({})
		Inventory.add(id, 1)
	player.equip(id)


static func _ensure(item: ItemData) -> void:
	if not Items.exists(item.id):
		Items.register(item)

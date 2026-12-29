extends CanvasLayer

const HOLD := 6.0
const FADE := 0.3
const HALO := &"halo"
const HALO_GAP := 45.0
const GRABBED := &"grabbed"
const BOSS_LOCK := &"boss_lock_on"
const MENUS := &"menus"
const SHRINE := preload("res://levels/map/shrine_checkpoint.gd")
const NOTICE_STATES: Array[StringName] = [&"Alert", &"Chase"]
const KNOWN_AFTER := {
	&"where_am_i": [&"move"],
	&"lost_kairi": [&"attack", &"hotbar"],
}
const DONE_ACTIONS := {
	&"move": [&"run"],
	&"attack": [&"attack", &"block"],
	&"lock_on": [&"lock_on"],
	BOSS_LOCK: [&"lock_on"],
	&"hotbar": [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5", &"hotbar_prev", &"hotbar_next", &"equip_toggle"],
	&"food": [],
	&"shrine": [&"interact"],
	MENUS: [&"inventory", &"island_map", &"missions"],
	HALO: [],
	GRABBED: [],
}

@onready var _panel: PanelContainer = $Panel
@onready var _text: KeyWords = $Panel/Text

var _player: Player
var _boss: Boss
var _shown: Array[StringName] = []
var _queue: Array[StringName] = []
var _current: StringName = &""
var _left := 0.0
var _halo_wait := 0.0
var _using_pad := false
var _keys: Array[String] = []

func _ready() -> void:
	_panel.modulate.a = 0.0
	Save.register("hints", self)
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.equipped_changed.connect(_on_equipped_changed)
		_player.hitbox.hit_withheld.connect(_on_hit_withheld)
		(_player.get_node(^"InteractionArea") as Area3D).body_entered.connect(_on_body_near)
	for enemy in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if enemy is Enemy:
			_watch(enemy.state_machine)
	get_tree().node_added.connect(_on_node_added)
	Settings.bindings_changed.connect(_refresh)
	Inventory.changed.connect(_on_bag_changed)
	Missions.changed.connect(_on_missions_changed)
	Missions.tracked_changed.connect(_on_missions_changed)
	_start.call_deferred()

func show_hint(id: StringName) -> void:
	if id not in _shown and id not in _queue and id != _current:
		_queue.append(id)

func _start() -> void:
	show_hint(&"move")
	_on_missions_changed()
	_on_bag_changed()

func _input(event: InputEvent) -> void:
	var pad := ControlsMenu.pad_used(event, _using_pad)
	if pad != _using_pad:
		_using_pad = pad
		_refresh()
	if _current == &"" or _panel.modulate.a == 0.0:
		return
	for action: StringName in DONE_ACTIONS[_current]:
		if event.is_action_pressed(action):
			_left = 0.0

func _process(delta: float) -> void:
	_halo_wait = maxf(_halo_wait - delta, 0.0)
	if _current == MENUS and _panel.modulate.a > 0.0 and DONE_ACTIONS[MENUS].any(Input.is_action_just_pressed):
		_left = 0.0
	if is_instance_valid(_boss) and _boss.is_introduced() and _boss.holds_player() and _boss in _player.lock_on._lockable_in_range():
		show_hint(BOSS_LOCK)
		_boss = null
	var can_show := _can_show()
	if _current == &"" and can_show and not _queue.is_empty() and _panel.modulate.a == 0.0:
		_current = _queue.pop_front()
		_shown.append(_current)
		_left = HOLD
		_refresh()
		_text.play()
	if _current != &"" and can_show:
		_left -= delta
		if _left <= 0.0:
			_current = &""
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if can_show and _current != &"" else 0.0, delta / FADE)

func _can_show() -> bool:
	return Settings.get_hints() and _player != null and _player.is_alive() \
		and not get_tree().paused and not Dialogue.active \
		and get_viewport().get_camera_3d() == _player.camera

func _refresh() -> void:
	if _current != &"":
		_keys.clear()
		_text.show_words(_hint_text(_current), _keys)

func _hint_text(id: StringName) -> String:
	match id:
		&"move":
			return "%s to move, %s to run" % [_move_name(), _name(&"run")]
		&"attack":
			return "%s to attack, hold %s to block" % [_name(&"attack"), _name(&"block")]
		&"lock_on":
			return "%s to lock on to an enemy" % _name(&"lock_on")
		BOSS_LOCK:
			var button := _name(&"lock_on")
			if button == ControlsMenu.MOUSE_BUTTONS[MOUSE_BUTTON_MIDDLE]:
				button = "Middle mouse button"
				_keys.assign([button])
			return "%s: lock on" % button
		&"hotbar":
			if _using_pad:
				return "%s or %s to pick a hotbar slot, %s to hold its item" % [_name(&"hotbar_prev"), _name(&"hotbar_next"), _name(&"equip_toggle")]
			return "%s to %s to hold an item from the hotbar" % [_name(Hotbar.KEY_ACTIONS[0]), _name(Hotbar.KEY_ACTIONS[-1])]
		&"food":
			return "Put food in hand from the hotbar, then %s to eat" % _name(&"attack")
		&"shrine":
			return "Pray at shrines to heal, set where you return, and travel between them"
		&"menus":
			return "%s:\u00a0inventory  %s:\u00a0map  %s:\u00a0missions" % [_name(&"inventory"), _name(&"island_map"), _name(&"missions")]
		HALO:
			return "Take off the Halo to fight"
		GRABBED:
			return "%s away from a Gaki to break its grip" % _move_name()
	return ""

func _name(action: StringName) -> String:
	_keys.append(ControlsMenu.button_name(action, _using_pad))
	return _keys[-1]

func _move_name() -> String:
	var names := PackedStringArray()
	for action: StringName in [&"forward", &"left", &"back", &"right"]:
		var text := _name(action)
		if text not in names:
			names.append(text)
	var whole := "".join(names)
	for text in names:
		if text.length() > 1:
			whole = "/".join(names)
	_keys.assign([whole])
	return whole

func _watch(machine: StateMachine) -> void:
	if not machine.state_changed.is_connected(_on_state_changed):
		machine.state_changed.connect(_on_state_changed)

func _on_node_added(node: Node) -> void:
	if node is StateMachine:
		_watch(node)

func _on_state_changed(_from: State, to: State) -> void:
	var enemy := to.actor as Enemy
	if enemy != null and to.name in NOTICE_STATES and enemy.get_target() == _player:
		show_hint(&"attack")
		if not enemy is Boss:
			show_hint(&"lock_on")
		elif BOSS_LOCK not in _shown:
			_boss = enemy
	if enemy != null and to.name == &"Feed" and GRABBED not in _shown and _current != GRABBED:
		_queue.erase(GRABBED)
		_queue.push_front(GRABBED)
		_left = 0.0

func _on_hit_withheld() -> void:
	if _halo_wait > 0.0 or HALO in _queue or _current == HALO:
		return
	_halo_wait = HALO_GAP
	_shown.erase(HALO)
	_queue.push_front(HALO)

func _on_equipped_changed(hand: StringName, item_id: StringName) -> void:
	if hand == &"head" and item_id != HALO:
		_halo_wait = 0.0
		_queue.erase(HALO)
		if _current == HALO:
			_left = 0.0
	if Items.exists(item_id) and Items.get_item(item_id).category == ItemData.Category.WEAPON:
		show_hint(&"attack")

func _on_body_near(body: Node3D) -> void:
	if body.get_script() == SHRINE:
		show_hint(&"shrine")

func _on_missions_changed() -> void:
	if Missions.tracked() != &"":
		show_hint(&"menus")

func _on_bag_changed() -> void:
	for i in Inventory.capacity():
		var entry := Inventory.slot(i)
		if entry.is_empty():
			continue
		show_hint(&"menus")
		var item := Items.get_item(entry["id"])
		if item is FoodData:
			show_hint(&"food")
		elif item is EquipmentData:
			show_hint(&"hotbar")

func save_state() -> Dictionary:
	var shown := []
	for id in _shown:
		shown.append(String(id))
	return {"shown": shown}

func load_state(data: Dictionary) -> void:
	_shown.clear()
	if data.is_empty():
		for mission: StringName in KNOWN_AFTER:
			if Missions.is_done(mission):
				_shown.append_array(KNOWN_AFTER[mission])
	for id in data.get("shown", []):
		_shown.append(StringName(id))
	_queue.assign(_queue.filter(func(id: StringName) -> bool: return id not in _shown))

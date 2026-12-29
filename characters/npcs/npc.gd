class_name NPC
extends CharacterBody3D

signal item_received(item_id: StringName, choice_index: int)
signal shop_opened

enum TalkMode { NORMAL, ITEM, CONVERSATION }

@export var display_name: String = "Villager"
@export var interactable: bool = true
@export_multiline var prompt: String = "May I follow you on your journey?"
@export var options: Array[String] = ["No", "Yes"]
@export var face_player: bool = true

@export var move_speed: float = 2.0
@export var idle_duration: float = 0.5
@export var interact_duration: float = 0.2
# for future reference, change this if you don't want the npc to track in the inspector
@export var track_range: float = 6.0 
# same thing for the stopping distance
@export var stop_distance: float = 1.5
@export var follow_distance: float = 2.5
@export var waypoints: Array[Node3D] = []
@export var waypoint_reach_distance: float = 0.5
@export var wander_radius: float = 0.0
@export var wander_pause: Vector2 = Vector2(1.5, 4.0)
@export var notice_player_range: float = 0.0

@export_group("Item Delivery")
@export var accepted_item_id: StringName = &"temp_cube"
@export_multiline var item_prompt: String = "Oh! You brought this for me? Thank you!"
@export var item_options: Array[String] = ["You're welcome", "Take care of it"]
@export var accept_item_once: bool = true
@export var approach_patience: float = 8.0
@export var approach_cooldown: float = 6.0

@export_group("Speech Bubble")
@export var bark_lines: Array[String] = []
@export var bark_range: float = 4.0
@export var bark_duration: float = 3.5
@export var bark_cooldown: float = 10.0
@export var give_up_line: String = "I'll catch you later, I guess...?"

@export_group("Conversation")
@export var conversation: Array[String] = []
@export_multiline var repeat_line: String = ""

@export_group("Missions")
@export var npc_id: StringName = &""
## Mission this NPC hands out. It starts once the player hears mission_offer
@export var gives_mission: StringName = &""
## Said before mission_offer, to set it up. Empty skips straight to the offer
@export_multiline var mission_offer_lead_in: String = ""
## Button on the lead-in page. Empty shows "..."
@export var mission_offer_lead_in_reply: String = ""
## What the NPC says when asking for help. The mission starts after this line
@export_multiline var mission_offer: String = ""
## Button the player presses to accept mission_offer. Empty shows "Goodbye"
@export var mission_offer_reply: String = ""
## What the NPC says after the player accepts. Empty ends the talk right away
@export_multiline var mission_offer_thanks: String = ""
## Mission the player must finish before this NPC offers theirs. Finishing it in this same talk counts
@export var offer_requires_mission: StringName = &""
## What the NPC says instead of offering, until offer_requires_mission is done. A mission step's own line comes first
@export_multiline var offer_locked_line: String = ""
## What the NPC says while hint_mission (or their own mission) is still going
@export_multiline var mission_hint: String = ""
## Mission the hint is for. Empty uses gives_mission, so another NPC's mission can have hints too
@export var hint_mission: StringName = &""
## What the NPC says before that mission has started
@export_multiline var mission_waiting_line: String = ""
## Lines said while a mission is active, by mission id. A mission step's own line or this NPC's offer comes first.
## Not said once this NPC's last step in it is done
@export var active_mission_lines: Dictionary[StringName, String] = {}
## Line said once a mission (the key) is done, instead of the usual talk. The latest finished wins.
## A merchant says it above their options
@export var done_mission_lines: Dictionary[StringName, String] = {}

@export_group("Shop")
## Sold and bought when the player picks the Shop option
@export var shop_stock: ShopStock
## Mission that opens this shop. Until it's done the NPC says shop_closed_line instead
@export var shop_requires_mission: StringName = &""
## Boss (its enemy_id) that must be beaten before the shop opens
@export var shop_requires_beaten: StringName = &""
@export_multiline var shop_closed_line: String = ""
## Plays instead of the area's music while this NPC's shop is open
@export var shop_music: AudioStream
@export var shop_music_volume_db: float = 0.0

@onready var dialogue_camera: Camera3D = $DialogueCamera
@onready var state_machine: StateMachine = $StateMachine
@onready var bubble: SpeechBubble = get_node_or_null(^"SpeechBubble") as SpeechBubble

const lerp_value := 0.15
## Option text that opens the shop
const SHOP_OPTION := "Shop"
## Said when handed an item and neither the mission step nor item_prompt has a line
const ITEM_THANKS := "Oh! You brought this for me? Thank you!"
const GROUP := &"npc"

var _player: Player
var _talking: bool = false
var following: bool = false
var has_received_item: bool = false
var _mode: TalkMode = TalkMode.NORMAL
var _received_item_id: StringName = &""
# Line and buttons for the item just handed over
var _item_line: String = ""
var _item_replies: Array[String] = []
var waypoint_index: int = 0
var home_position: Vector3
var home_yaw: float
var _approach_cooldown_left: float = 0.0
var _bark_cooldown_left: float = 0.0
var _pages: Array[String] = []
var _page: int = 0
var _heard_conversation: bool = false
var _mission_talk: bool = false
var _offering: bool = false
# Button text for each page, matching _pages. Empty uses "..." or "Goodbye"
var _buttons: Array[String] = []

func _ready() -> void:
	home_position = global_position
	home_yaw = rotation.y
	add_to_group(GROUP)
	if accepted_item_id != &"" and not Items.exists(accepted_item_id):
		push_error("NPC: unknown accepted_item_id %s on %s" % [accepted_item_id, name])
	if shop_stock != null and not options.has(SHOP_OPTION):
		push_error("NPC: %s has a shop stock but no Shop option" % name)
	elif shop_stock == null and options.has(SHOP_OPTION):
		push_error("NPC: %s has a Shop option but no shop stock" % name)
	if shop_stock != null and not conversation.is_empty():
		push_error("NPC: %s has conversation lines, so its Shop option never shows" % name)

func get_player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
	return _player

func distance_to_player() -> float:
	var player := get_player()
	if player == null:
		return INF
	return global_position.distance_to(player.global_position)

func horizontal_distance_to(point: Vector3) -> float:
	var flat := point - global_position
	flat.y = 0.0
	return flat.length()

func _process(delta: float) -> void:
	_approach_cooldown_left = maxf(_approach_cooldown_left - delta, 0.0)
	_update_barks(delta)

func say(line: String) -> void:
	if bubble == null or line.is_empty() or _talking:
		return
	bubble.say(line, bark_duration)

func _update_barks(delta: float) -> void:
	if bubble == null:
		return
	if _talking or Dialogue.active:
		if bubble.visible:
			bubble.hide_now()
		return
	_bark_cooldown_left -= delta
	if bark_lines.is_empty() or _bark_cooldown_left > 0.0 or bubble.is_showing():
		return
	if distance_to_player() > bark_range:
		return
	bubble.say(bark_lines.pick_random(), bark_duration)
	_bark_cooldown_left = bark_cooldown + randf_range(0.0, bark_cooldown * 0.5)

func player_has_wanted_item() -> bool:
	var player := get_player() as Player
	if player == null or not player.is_holding():
		return false
	return accepts_item(player.held_item)

func wants_to_approach() -> bool:
	if following or _talking or track_range <= 0.0 or _approach_cooldown_left > 0.0:
		return false
	return player_has_wanted_item() and distance_to_player() <= track_range

func give_up_approach() -> void:
	_approach_cooldown_left = approach_cooldown
	say(give_up_line)
	state_machine.change_state(&"Return")

func nearest_waypoint_index() -> int:
	var best := 0
	var best_distance := INF
	for i in waypoints.size():
		var d := horizontal_distance_to(waypoints[i].global_position)
		if d < best_distance:
			best_distance = d
			best = i
	return best

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

func move_toward_point(point: Vector3, speed: float) -> void:
	var direction := point - global_position
	direction.y = 0.0
	direction = direction.normalized()
	velocity.x = lerp(velocity.x, direction.x * speed, lerp_value)
	velocity.z = lerp(velocity.z, direction.z * speed, lerp_value)
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.y), lerp_value)

func stop_moving() -> void:
	velocity.x = lerp(velocity.x, 0.0, lerp_value)
	velocity.z = lerp(velocity.z, 0.0, lerp_value)

func face_toward(point: Vector3) -> void:
	var direction := point - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), lerp_value)

func look_at_player() -> void:
	var player := get_player()
	if face_player and player != null:
		face_toward(player.global_position)
		
func face_home_direction() -> void:
	rotation.y = lerp_angle(rotation.y, home_yaw, lerp_value * 0.5)

func is_talking() -> bool:
	return _talking

func is_interactable() -> bool:
	return interactable and not _talking

## True until the player has been given this NPC's mission
func can_offer_mission() -> bool:
	if gives_mission == &"" or mission_offer == "":
		return false
	return not Missions.is_done(gives_mission) and not gives_mission in Missions.active()

func _offer_locked() -> bool:
	return offer_requires_mission != &"" and not Missions.is_done(offer_requires_mission) and not _ends_here(offer_requires_mission)

func _ends_here(mission: StringName) -> bool:
	var step := Missions.current_step(mission)
	return npc_id != &"" and step != null and step == Missions.get_mission(mission).steps[-1] \
		and step.kind == MissionStep.Kind.TALK and step.target == npc_id

func start_dialogue(player: Player) -> void:
	if _talking or Dialogue.active or not interactable:
		return

	_offering = can_offer_mission() and not _offer_locked()
	var mission_line := ""
	var more_lines: Array[String] = []
	var last_reply := ""
	if _offering:
		mission_line = mission_offer
	elif npc_id != &"":
		var lines := Missions.talk_lines(npc_id)
		if not lines.is_empty():
			mission_line = lines[0]
			more_lines.assign(lines.slice(1))
			last_reply = Missions.talk_reply(npc_id)
	if mission_line == "" and _offer_locked() and can_offer_mission():
		mission_line = offer_locked_line
	# Merchants keep their shop whatever the story says
	if mission_line == "" and shop_stock == null:
		mission_line = Missions.everyone_line(active_mission_lines)
	if mission_line == "":
		mission_line = _active_mission_line()
	if mission_line == "" and shop_stock == null:
		mission_line = _done_mission_line()
	if mission_line == "" and is_shop_closed():
		mission_line = shop_closed_line
	# A mission step's own line wins, so the hint never covers the final talk
	var hint_for := hint_mission if hint_mission != &"" else gives_mission
	if mission_line == "" and hint_for != &"":
		if hint_for in Missions.active():
			mission_line = mission_hint
		elif not Missions.is_done(hint_for):
			mission_line = mission_waiting_line
	_mission_talk = mission_line != ""
	if _mission_talk:
		_mode = TalkMode.CONVERSATION
		_pages.clear()
		_buttons.clear()
		if _offering:
			if mission_offer_lead_in != "":
				_add_page(mission_offer_lead_in, mission_offer_lead_in_reply)
			_add_page(mission_offer, mission_offer_reply)
			if mission_offer_thanks != "":
				_add_page(mission_offer_thanks)
		else:
			_add_page(mission_line)
			for line in more_lines:
				_add_page(line)
			if last_reply != "":
				_buttons[_buttons.size() - 1] = last_reply
		_page = 0
	elif conversation.is_empty():
		_mode = TalkMode.NORMAL
	else:
		_mode = TalkMode.CONVERSATION
		_pages.clear()
		_buttons.clear()
		if _heard_conversation and repeat_line != "":
			_pages.append(repeat_line)
		else:
			_pages.assign(conversation)
		_page = 0

	_talking = true
	_player = player
	state_machine.change_state(&"Interact")

## Has a shop that hasn't opened yet
func is_shop_closed() -> bool:
	if shop_stock == null:
		return false
	if shop_requires_mission != &"" and not Missions.is_done(shop_requires_mission):
		return true
	return shop_requires_beaten != &"" and _boss_standing(shop_requires_beaten)

## True while the boss with this enemy_id is still alive. Beaten bosses are freed or dead
func _boss_standing(enemy_id: StringName) -> bool:
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var boss := node as ArenaBoss
		if boss != null and boss.enemy_id == enemy_id and boss.is_alive() and not boss.is_queued_for_deletion():
			return true
	return false

func _active_mission_line() -> String:
	for id in Missions.active():
		if active_mission_lines.has(id) and not _is_past_last_step(id):
			return active_mission_lines[id]
	return ""

func _is_past_last_step(mission: StringName) -> bool:
	var steps := Missions.get_mission(mission).steps
	for i in range(steps.size() - 1, -1, -1):
		if steps[i].target == npc_id:
			return i < Missions.step_number(mission)
	return false

func _done_mission_line() -> String:
	var done := Missions.done()
	for i in range(done.size() - 1, -1, -1):
		if done_mission_lines.has(done[i]):
			return done_mission_lines[done[i]]
	return ""

func _add_page(text: String, button: String = "") -> void:
	_pages.append(text)
	_buttons.append(button)

func begin_talking() -> void:
	if is_instance_valid(_player):
		_player.enter_dialogue()
	dialogue_camera.current = true
	if bubble != null:
		bubble.hide_now()
	# A merchant's song starts as soon as the player walks up and talks
	if shop_music != null and not is_shop_closed():
		var music := _biome_music()
		if music != null:
			music.play_override(shop_music, shop_music_volume_db)
	_show_current()
	state_machine.change_state(&"Talking")

func _show_current() -> void:
	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	match _mode:
		TalkMode.ITEM:
			Dialogue.show_dialogue(_item_line, _item_replies, display_name)
		TalkMode.CONVERSATION:
			var is_last := _page >= _pages.size() - 1
			var option := "Goodbye" if is_last else "..."
			if _page < _buttons.size() and _buttons[_page] != "":
				option = _buttons[_page]
			var page_options: Array[String] = [option]
			Dialogue.show_dialogue(_pages[_page], page_options, display_name)
		_:
			var confession := _done_mission_line()
			Dialogue.show_dialogue(confession if confession != "" else prompt, options, display_name)

func _on_choice_made(index: int) -> void:
	if _mode == TalkMode.CONVERSATION and _page < _pages.size() - 1:
		_page += 1
		_show_current()
		return

	var mode := _mode
	_mode = TalkMode.NORMAL
	if mode == TalkMode.CONVERSATION and not _mission_talk:
		_heard_conversation = true
	_end_dialogue()
	if npc_id != &"":
		Missions.talked_to(npc_id)
	if _offering:
		_offering = false
		Missions.start(gives_mission)
	if mode == TalkMode.ITEM:
		if npc_id != &"":
			Missions.gave(npc_id, _received_item_id)
		_handle_item_choice(index)
	elif mode == TalkMode.NORMAL:
		_handle_choice(index)
	_release_shop_music()

## Hand the music back once the player leaves: now, or when the shop they opened closes
func _release_shop_music() -> void:
	var music := _biome_music()
	if shop_music == null or music == null:
		return
	var shop := get_tree().get_first_node_in_group(&"shop")
	if shop != null and shop.visible:
		if not shop.closed.is_connected(music.clear_override):
			shop.closed.connect(music.clear_override, CONNECT_ONE_SHOT)
	else:
		music.clear_override()

func _biome_music() -> Node:
	return get_tree().get_first_node_in_group(&"biome_music")

func accepts_item(item: CarryItem) -> bool:
	if item != null and npc_id != &"" and Missions.wants_item(npc_id, item.item_id):
		return true
	if item == null or accepted_item_id == &"":
		return false
	if accept_item_once and has_received_item:
		return false
	return item.item_id == accepted_item_id

func can_receive_item(item: CarryItem) -> bool:
	return accepts_item(item) and not _talking and not Dialogue.active
	
func receive_item(player: Player, item: CarryItem) -> bool:
	if not can_receive_item(item):
		return false
	has_received_item = true
	_received_item_id = item.item_id
	_choose_item_talk(item.item_id)
	item.consume(self)
	_mode = TalkMode.ITEM
	_talking = true
	_player = player
	state_machine.change_state(&"Interact")
	return true

## A mission's Give step line (and reply) wins, then item_prompt and item_options.
## Villagers clear those, so there is always a fallback line and a Goodbye button
func _choose_item_talk(item_id: StringName) -> void:
	var step := Missions.give_step(npc_id, item_id) if npc_id != &"" else null
	_item_line = item_prompt
	_item_replies = item_options.duplicate()
	if step != null and step.line != "":
		_item_line = step.line
		_item_replies.clear()
	if step != null and step.reply != "":
		_item_replies.assign([step.reply])
	if _item_line == "":
		_item_line = ITEM_THANKS
	if _item_replies.is_empty():
		_item_replies.assign(["Goodbye"])

func _end_dialogue() -> void:
	_talking = false
	if is_instance_valid(_player):
		_player.exit_dialogue()
	_player = null
	state_machine.change_state(&"Chase" if following else &"Return")

func _handle_choice(index: int) -> void:
	match options[index]:
		"Yes":
			following = true
			state_machine.change_state(&"Chase")
		"No":
			following = false
			state_machine.change_state(&"Return")
		SHOP_OPTION:
			_open_shop()

func _open_shop() -> void:
	var shop := get_tree().get_first_node_in_group(&"shop")
	if shop == null:
		push_error("NPC: no shop in the scene for %s" % name)
		return
	shop.open(shop_stock, display_name, dialogue_camera)
	if shop.visible:
		shop_opened.emit()

func _handle_item_choice(index: int) -> void:
	item_received.emit(_received_item_id, index)
	_received_item_id = &""

func save_state() -> Dictionary:
	return {"received_item": has_received_item, "heard_conversation": _heard_conversation}

func load_state(data: Dictionary) -> void:
	has_received_item = data.get("received_item", false) == true
	_heard_conversation = data.get("heard_conversation", false) == true

class_name NpcGestures
extends SkeletonModifier3D

const Spot := preload("res://systems/audio/spot_sound.gd")
const CLOTH_SOUND := preload("res://assets/sfx/life/cloth.tres")
const Hands := preload("res://characters/hands.gd")
const EYELIDS := preload("res://characters/npcs/eyelids.gdshader")
const NEAR := 14.0
const FOLLOW := 13.0
const HAND_FOLLOW := 9.0
const SPEECH := 17.0
const PAUSE := 0.2
const BLINK := 0.16
const TAKE_AT := 0.5
const BOW_AT := 0.2
const HEAR := 12.0
const NECK := 1.05
const BEHIND := 2.6
const GLIMPSE := 1.5
const GLANCE := 7.0
const WIDE_EYED := 0.25
const CHEST := 14.0
const FOREARM := 1.14
const HANDLE_REACH := 0.028
const ROUND_BELLY := 5
const BELLY_AHEAD := 0.04
const HANDLE := 0.0105
const HELD_GIRTH := 0.022
const WRIST_AT := 0.684
const FIST_ON := 0.316
const MOST_BENT := PI / 4.0
const HANDLES: Array[StringName] = [&"rod", &"hoe", &"broom", &"cane", &"hammer", &"tongs"]
const BUSY: Array[StringName] = [&"tool.r", &"tool.l"]

## Keys are time, value pairs. Hands are in arm lengths from the shoulder: outward, up, ahead
const MOVES: Dictionary[StringName, Dictionary] = {
	&"nod": {"time": 1.05, "head": [0.0, 0.0, 0.2, 17.0, 0.42, -4.0, 0.64, 13.0, 1.0, 0.0], "lean": [0.0, 0.0, 0.25, 3.0, 1.0, 0.0]},
	&"shake": {"time": 1.3, "turn": [0.0, 0.0, 0.22, 20.0, 0.52, -20.0, 0.82, 14.0, 1.2, 0.0], "head": [0.0, 0.0, 0.3, 6.0, 1.2, 0.0], "lid": [0.0, 0.0, 0.2, 0.45, 1.0, 0.45, 1.2, 0.0]},
	&"point": {"time": 2.0, "hand": Vector3(0.62, 0.05, 0.74), "hold": [0.0, 0.0, 0.42, 1.0, 1.4, 1.0, 1.9, 0.0], "side_turn": [0.0, 0.0, 0.4, 30.0, 1.0, 30.0, 1.4, 0.0], "side_twist": [0.0, 0.0, 0.42, 9.0, 1.4, 9.0, 1.9, 0.0]},
	&"bow": {"time": 1.9, "lean": [0.0, 0.0, 0.5, 27.0, 1.0, 27.0, 1.7, 0.0], "head": [0.0, 0.0, 0.5, 14.0, 1.0, 14.0, 1.7, 0.0], "lid": [0.0, 0.0, 0.4, 1.0, 1.1, 1.0, 1.4, 0.0], "both": true, "hand": Vector3(-0.12, -0.8, 0.42), "hold": [0.0, 0.0, 0.4, 0.9, 1.1, 0.9, 1.8, 0.0]},
	&"shrug": {"time": 1.7, "both": true, "hand": Vector3(0.52, -0.5, 0.5), "hold": [0.0, 0.0, 0.35, 1.0, 1.05, 1.0, 1.6, 0.0], "tilt": [0.0, 0.0, 0.35, 11.0, 1.05, 11.0, 1.5, 0.0], "rise": [0.0, 0.0, 0.35, 0.02, 1.05, 0.02, 1.5, 0.0], "head": [0.0, 0.0, 0.35, -5.0, 1.05, -5.0, 1.5, 0.0]},
	&"chest": {"time": 2.0, "hand": Vector3(-0.42, -0.34, 0.5), "hold": [0.0, 0.0, 0.45, 1.0, 1.45, 1.0, 1.95, 0.0], "head": [0.0, 0.0, 0.5, 9.0, 1.4, 6.0, 1.9, 0.0], "lid": [0.0, 0.0, 0.5, 0.35, 1.4, 0.35, 1.8, 0.0]},
	&"worried": {"time": 2.3, "both": true, "hand": Vector3(-0.3, -0.3, 0.52), "hold": [0.0, 0.0, 0.4, 1.0, 1.75, 1.0, 2.25, 0.0], "lean": [0.0, 0.0, 0.4, 7.0, 1.7, 7.0, 2.2, 0.0], "tilt": [0.0, 0.0, 0.4, -9.0, 1.7, -9.0, 2.2, 0.0], "head": [0.0, 0.0, 0.4, 7.0, 1.7, 7.0, 2.2, 0.0], "turn": [0.0, 0.0, 0.6, 0.0, 0.9, 7.0, 1.25, -7.0, 1.6, 0.0], "lid": [0.0, 0.0, 0.3, 0.55, 1.8, 0.55, 2.2, 0.0]},
	&"happy": {"time": 1.7, "both": true, "hand": Vector3(0.18, -0.2, 0.66), "hold": [0.0, 0.0, 0.3, 1.0, 1.1, 1.0, 1.6, 0.0], "rise": [0.0, 0.0, 0.12, -0.02, 0.28, 0.035, 0.45, 0.0, 0.62, 0.03, 0.8, 0.0], "tilt": [0.0, 0.0, 0.35, 10.0, 1.1, 10.0, 1.6, 0.0], "head": [0.0, 0.0, 0.3, -8.0, 1.1, -5.0, 1.6, 0.0], "smile": [0.0, 0.0, 0.2, 0.55, 1.3, 0.55, 1.6, 0.0]},
	&"explain": {"time": 1.6, "hand": Vector3(0.3, -0.45, 0.68), "hold": [0.0, 0.0, 0.35, 1.0, 1.0, 1.0, 1.5, 0.0], "head": [0.0, 0.0, 0.35, 5.0, 0.9, -2.0, 1.5, 0.0], "side_turn": [0.0, 0.0, 0.4, 8.0, 1.0, -4.0, 1.5, 0.0]},
}
const HANDS_ONLY: Array[StringName] = [&"point", &"explain", &"chest"]

## The first match wins, unless it was just played
const WORDS: Array[Array] = [
	[&"happy", "you're safe|i'm home|for finding me|smells like|hugging|delicious|yummy|prettiest|wonderful|hooray|good, strong|you did it|you found it"],
	[&"bow", "thank|welcome|sorry|forgive|grateful"],
	[&"worried", "scared|afraid|missing|monster|hurt|help|careful|danger|alone|worried|trouble|dead|die|died|killed|sick|cruel|lost|beast|gone|drown"],
	[&"point", "over there|cliff|forest|cave|ocean|beside|shore|mountain|summit|gate|bridge|tunnels|seek|go to|look for|this way|north|south|east|west"],
	[&"shrug", "don't know|maybe|perhaps|guess|who knows|wonder|\\?"],
	[&"shake", "never|can't|won't|not |don't|didn't|isn't|no one|nobody|closed|bad"],
	[&"chest", "\\bi\\b|\\bi'm|\\bi've|\\bmy\\b|\\bme\\b|\\bour\\b"],
	[&"nod", "yes|good|fine|true|well|ready|done|of course"],
]
const PLAIN: Array[StringName] = [&"explain", &"nod", &"chest", &"shake"]

const ITEMS: Dictionary[StringName, Dictionary] = {
	&"baby_doll": {"scene": "res://assets/3dMesh/baby_doll.glb", "at": Vector3(0, -0.01, 0.012)},
	&"samishi_bone": {"scene": "res://assets/3dMesh/samishi_bone.glb", "turn": Vector3(0, 0, 70)},
	&"cliff_flower": {"scene": "res://assets/forest/cliff_flower.glb", "size": 0.2, "at": Vector3(0, -0.07, 0)},
	&"wreck_plank": {"scene": "res://assets/beach/boat_plank.glb", "size": 0.42},
	&"tree_sap": {"scene": "res://assets/3dMesh/tree_sap.glb", "size": 0.15, "at": Vector3(0, -0.02, 0), "girth": 0.05},
	&"smithing_cube": {"scene": "res://assets/forest/strange_cube.glb", "size": 0.13},
}
const ICON_SIZE := 0.16

var last := &""
var playing := &""
var held_item := &""
var hands_full := false
## Only Kairi has one: it moves her while she cries or holds her doll
var feel: KairiFeel

var _npc: NPC
var _skeleton: Skeleton3D
var _bones: Dictionary[StringName, int] = {}
var _free: Array[String] = []
var _holds_tools := false
var _side := "r"
var _time := 0.0
var _queue: Array[Dictionary] = []
var _clock := 0.0
var _now: Dictionary[StringName, float] = {&"lean": 0.0, &"twist": 0.0, &"rise": 0.0, &"head": 0.0, &"turn": 0.0, &"tilt": 0.0, &"lid": 0.0, &"smile": 0.0, &"look": 0.0}
var _hand: Dictionary[String, Vector3] = {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _hold: Dictionary[String, float] = {"l": 0.0, "r": 0.0}
var _look := Vector2.ZERO
var _aside := 0.0
var _held: Node3D
var _held_side := ""
var _held_time := 0.0
var _putting_away := false
var _put_down: Array[Node3D] = []
var _eyes: Array[ShaderMaterial] = []
var _eye_low := Vector3.ZERO
var _eye_high := Vector3.ZERO
var _blink_in := 2.0
var _words: Array[RegEx] = []
var _hands: Hands
var _steps: NpcTurnSteps
var _handles: Array[MeshInstance3D] = []
var _open := false


static func attach(npc: NPC) -> NpcGestures:
	for skeleton: Skeleton3D in npc.find_children("*", "Skeleton3D", true, false):
		if (skeleton.owner as Node3D).visible or skeleton.is_visible_in_tree():
			if skeleton.owner.name == &"character2" and npc.has_node(^"Model"):
				continue
			var gestures := NpcGestures.new()
			gestures.name = "Gestures"
			gestures._npc = npc
			skeleton.add_child(gestures)
			return gestures
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = false
	_skeleton = get_skeleton()
	for bone: StringName in [&"body", &"head", &"upperarm.l", &"lowerarm.l", &"upperarm.r", &"lowerarm.r", &"upperleg.l", &"upperleg.r"]:
		_bones[bone] = _skeleton.find_bone(bone)
	var right_busy := _skeleton.find_bone(BUSY[0]) >= 0 or _shows_cane()
	var left_busy := _skeleton.find_bone(BUSY[1]) >= 0
	_holds_tools = right_busy and left_busy
	if not right_busy or left_busy:
		_free.append("r")
	if not left_busy:
		_free.append("l")
	for rule in WORDS:
		_words.append(RegEx.create_from_string("(?i)" + (rule[1] as String)))
	_blink_in = randf_range(0.5, 4.0)
	_find_eyes()
	_find_handles()
	_hands = Hands.new()
	_hands.name = "Hands"
	_skeleton.add_child(_hands)
	_steps = NpcTurnSteps.new()
	_steps.name = "TurnSteps"
	_steps.npc = _npc
	_skeleton.add_child(_steps)


func _shows_cane() -> bool:
	for cane: Node3D in _skeleton.find_children("cane*", "Node3D", true, false):
		if cane.visible:
			return true
	return false


## Plays gestures to fit a line, one for each sentence at about the time it would be said
func speak(line: String) -> void:
	_queue.clear()
	playing = &""
	_clock = 0.0
	if line.strip_edges().is_empty():
		return
	var at := 0.2
	var before := last
	for sentence in _sentences(line):
		var move := pick(sentence, before)
		_queue.append({"at": at, "move": move})
		before = move
		at += maxf(sentence.length() / SPEECH, (MOVES[move]["time"] as float) + PAUSE)


func stop() -> void:
	_queue.clear()
	playing = &""
	_putting_away = _held != null
	if feel != null:
		feel.let_go()


## A sentence's gesture, never the same as the one before it
func pick(sentence: String, before: StringName) -> StringName:
	for i in WORDS.size():
		var move: StringName = WORDS[i][0]
		if move != before and _can_do(move) and _words[i].search(sentence) != null:
			return move
	for move in PLAIN:
		if move != before and _can_do(move):
			return move
	return &"nod"


## The villager reaches out, takes the item and holds it until the talk ends.
## Returns the seconds until his hand closes on it, 0 if he already has it
func take(item_id: StringName) -> float:
	if feel != null and item_id == KairiFeel.DOLL_ID:
		return feel.take()
	if held_item == item_id and not _putting_away:
		return maxf(TAKE_AT - _held_time, 0.0)
	_drop_held()
	_held = _item_model(item_id)
	if _held == null:
		return 0.0
	held_item = item_id
	_held.hide()
	_skeleton.add_child(_held)
	_held_side = _free[0]
	_held_time = 0.0
	_putting_away = false
	if _holds_tools:
		for tool: Node3D in _skeleton.find_children("*", "BoneAttachment3D", true, false):
			if (tool as BoneAttachment3D).bone_name == String(BUSY[0]):
				_put_down.append(tool)
	create_tween().tween_callback(_rustle).set_delay(TAKE_AT)
	return TAKE_AT


func _rustle() -> void:
	Spot.play_at(_npc, CLOTH_SOUND, _npc.global_position + Vector3.UP * 0.8, HEAR)


func is_calm() -> bool:
	return playing == &"" and _queue.is_empty() and _held == null


func _feels() -> bool:
	return feel != null and feel.is_acting()


func _sentences(line: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for found in RegEx.create_from_string("[^.!?]*[.!?]+|[^.!?]+$").search_all(line):
		var text := found.get_string().strip_edges()
		if text.length() < 4 and not out.is_empty():
			out[-1] += text
		elif not text.lstrip(".!?").is_empty():
			out.append(text)
	return out


func _can_do(move: StringName) -> bool:
	if not move in HANDS_ONLY:
		return true
	if move == &"chest" and _holds_tools:
		return false
	return not _open_hands().is_empty()


func _open_hands() -> Array[String]:
	if hands_full or _feels():
		return []
	return _free.filter(func(side: String) -> bool: return (_held == null or side != _held_side) and not (side == "l" and feel != null and feel.holds_left()))


func _process(delta: float) -> void:
	var talking := _npc.is_talking() or _npc.is_watching()
	var busy := (_npc.is_talking() and get_tree().paused) or not is_calm() or _feels()
	var seen := _npc.is_visible_in_tree() and _npc.distance_to_player() < NEAR
	if not seen and not busy:
		if _hands.is_processing():
			_rest()
		return
	active = true
	_hands.set_process(true)
	_skeleton.process_mode = Node.PROCESS_MODE_ALWAYS if busy or _moving() else Node.PROCESS_MODE_INHERIT
	_advance(delta)
	_follow(delta, talking)
	_update_blink(delta)
	_update_held(delta)
	if not hands_full:
		_update_grip()


func _physics_process(_delta: float) -> void:
	if _npc.is_talking() and get_tree().paused and not _npc.has_node(^"Work") and not _is_crying():
		_npc.look_at_player()


func _is_crying() -> bool:
	var escort := _npc as EscortNPC
	return escort != null and escort.is_crying()


func _rest() -> void:
	active = false
	_skeleton.process_mode = Node.PROCESS_MODE_INHERIT
	for channel in _now:
		_now[channel] = 0.0
	_hold = {"l": 0.0, "r": 0.0}
	if not hands_full:
		_update_grip()
	_hands.settle()
	_hands.set_process(false)


func _moving() -> bool:
	return _hold["l"] > 0.01 or _hold["r"] > 0.01 or _now[&"look"] > 0.01 or absf(_now[&"lean"]) > 0.1 or _steps.is_stepping()


func _advance(delta: float) -> void:
	_clock += delta
	if playing != &"":
		_time += delta
		if _time >= (MOVES[playing]["time"] as float):
			playing = &""
	if playing == &"" and not _queue.is_empty() and _clock >= (_queue[0]["at"] as float):
		var next: StringName = _queue.pop_front()["move"]
		if _is_crying():
			return
		if not _can_do(next):
			next = &"nod" if last != &"nod" else &"shake"
		playing = next
		if next == &"bow":
			create_tween().tween_callback(_rustle).set_delay(BOW_AT)
		last = next
		_time = 0.0
		var open := _open_hands()
		if not open.is_empty():
			_side = open.pick_random()


func _follow(delta: float, talking: bool) -> void:
	var move: Dictionary = MOVES[playing] if playing != &"" else {}
	var by_side := 1.0 if _side == "l" else -1.0
	var wanted: Dictionary[StringName, float] = {}
	for channel in _now:
		wanted[channel] = _key(move.get(String(channel), []))
	wanted[&"turn"] += _key(move.get("side_turn", [])) * by_side
	wanted[&"twist"] += _key(move.get("side_twist", [])) * by_side
	wanted[&"look"] = 1.0 if talking and (_feels() or not _is_crying()) and (_npc.is_talking() or absf(_aside) < GLIMPSE) else 0.0
	if _feels():
		wanted[&"look"] *= feel.look()
	if feel != null:
		wanted[&"lid"] *= WIDE_EYED
	var open := _open_hands()
	for side: String in ["l", "r"]:
		var hold := 0.0
		if side in open and move.has("hand") and (move.has("both") or side == _side) and not (_holds_tools and move.has("both")):
			hold = _key(move["hold"])
			_aim_hand(side, move["hand"], delta)
		elif _held != null and side == _held_side:
			hold = _held_hold(delta)
		_hold[side] = lerpf(_hold[side], hold, 1.0 - exp(-FOLLOW * delta))
	if _held != null and not _putting_away:
		var admire := clampf(1.0 - absf(_held_time - 1.35) / 0.6, 0.0, 1.0)
		var reach := clampf(1.0 - absf(_held_time - TAKE_AT) / 0.4, 0.0, 1.0)
		wanted[&"head"] += 24.0 * admire + 6.0 * reach
		wanted[&"lean"] += 11.0 * reach
		wanted[&"look"] *= 1.0 - admire
		wanted[&"smile"] = maxf(wanted[&"smile"], 0.55 * clampf((_held_time - 1.5) * 4.0, 0.0, 1.0) * clampf((3.4 - _held_time) * 3.0, 0.0, 1.0))
	for channel in _now:
		_now[channel] = lerpf(_now[channel], wanted[channel], 1.0 - exp(-(5.0 if channel == &"look" else FOLLOW) * delta))


func _aim_hand(side: String, goal: Vector3, delta: float) -> void:
	_hand[side] = goal if _hold[side] < 0.02 else _hand[side].lerp(goal, 1.0 - exp(-HAND_FOLLOW * delta))


func _held_hold(delta: float) -> float:
	if _putting_away:
		_aim_hand(_held_side, Vector3(0.0, -0.75, 0.3), delta)
		return 0.0
	if _held_time < TAKE_AT + 0.12:
		_aim_hand(_held_side, Vector3(-0.2, -0.22, 0.86), delta)
		return smoothstep(0.0, TAKE_AT * 0.8, _held_time)
	_aim_hand(_held_side, Vector3(-0.3, -0.42, 0.56), delta)
	return 1.0


func _key(keys: Array) -> float:
	if keys.is_empty():
		return 0.0
	for i in range(2, keys.size(), 2):
		if _time < keys[i]:
			return lerpf(keys[i - 1], keys[i + 1], smoothstep(keys[i - 2], keys[i], _time))
	return keys[-1]


func _update_held(delta: float) -> void:
	if _held == null:
		return
	_held_time += delta
	_held.visible = _held_time >= TAKE_AT
	for tool in _put_down:
		tool.visible = false
	if _putting_away and _hold[_held_side] < 0.12:
		_drop_held()


func _update_grip() -> void:
	if feel != null and feel.shape_hands(_hands):
		return
	for side: String in ["l", "r"]:
		var handle := _handle_in(side)
		if _open:
			_hands.hold(side, &"flat")
		elif _held != null and side == _held_side and _held_time > TAKE_AT - 0.1:
			_hands.grip(side, HELD_GIRTH)
		elif handle != null:
			_hands.grip(side, HANDLE, handle, handle.get_aabb().get_longest_axis_index())
		else:
			_hands.hold(side, &"relaxed")


## Flat palms on both sides, 0 gives the tools their grip back
func open_hands(amount := 1.0) -> void:
	_open = amount > 0.5
	_hands.set_process(true)
	_update_grip()


func _handle_in(side: String) -> MeshInstance3D:
	var into := _skeleton.get_bone_global_pose(_bones["lowerarm." + side]).affine_inverse()
	for handle in _handles:
		if not handle.is_visible_in_tree():
			continue
		var at := into * _skeleton.get_bone_global_pose((handle.get_parent() as BoneAttachment3D).bone_idx) * handle.transform
		var axis := handle.get_aabb().get_longest_axis_index()
		var way := at.basis[axis].normalized()
		way *= signf(way.z) if way.z != 0.0 else 1.0
		var bent := clampf(atan2(way.y, way.z), -MOST_BENT, MOST_BENT)
		var fist := Vector3(0.0, WRIST_AT + FIST_ON * cos(bent), -FIST_ON * sin(bent)) * _arm_length() * FOREARM
		var end := at.affine_inverse() * fist
		if (fist - at.origin).slide(way).length() < HANDLE_REACH and end[axis] > handle.get_aabb().position[axis] and end[axis] < handle.get_aabb().end[axis]:
			return handle
	return null


func _find_handles() -> void:
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.name in HANDLES and mesh.get_parent() is BoneAttachment3D:
			_handles.append(mesh)


func _drop_held() -> void:
	if _held != null:
		_held.queue_free()
	_held = null
	held_item = &""
	_putting_away = false
	for tool in _put_down:
		tool.visible = true
	_put_down.clear()


func _item_model(item_id: StringName) -> Node3D:
	var holder := Node3D.new()
	var item := Items.get_item(item_id)
	var setup: Dictionary = ITEMS.get(item_id, {})
	if setup.has("scene"):
		var model := (load(setup["scene"]) as PackedScene).instantiate() as Node3D
		model.rotation_degrees = setup.get("turn", Vector3.ZERO)
		holder.add_child(model)
		if setup.has("size"):
			_fit(model, setup["size"])
		model.position += setup.get("at", Vector3.ZERO)
	elif item != null and item.icon != null:
		var picture := Sprite3D.new()
		picture.texture = item.icon
		picture.pixel_size = ICON_SIZE / item.icon.get_height()
		picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		picture.shaded = true
		holder.add_child(picture)
	else:
		holder.free()
		return null
	return holder


func _fit(model: Node3D, size: float) -> void:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var inside := mesh.transform
		var up := mesh.get_parent()
		while up != model:
			inside = (up as Node3D).transform * inside
			up = up.get_parent()
		var part := inside * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var by := size / maxf(box.get_longest_axis_size(), 0.001)
	model.scale = Vector3.ONE * by
	model.position = -(model.basis * box.get_center())


func _process_modification_with_delta(delta: float) -> void:
	_watch(delta)
	_pose_body()
	_pose_head()
	var body := _skeleton.get_bone_global_pose(_bones[&"body"]) * _skeleton.get_bone_global_rest(_bones[&"body"]).affine_inverse()
	for side: String in ["l", "r"]:
		if _hold[side] > 0.005:
			_pose_arm(side, body.basis.orthonormalized())
	_place_held()
	_place_eyes()


func _pose_body() -> void:
	var at := _bones[&"body"]
	var pose := _skeleton.get_bone_global_pose(at)
	var legs: Array[Transform3D] = [_skeleton.get_bone_global_pose(_bones[&"upperleg.l"]), _skeleton.get_bone_global_pose(_bones[&"upperleg.r"])]
	pose.basis = Basis.from_euler(Vector3(deg_to_rad(_now[&"lean"]), deg_to_rad(_now[&"twist"] + CHEST * _look.y * _now[&"look"]), 0.0)) * pose.basis
	pose.origin.y += _now[&"rise"] * _arm_length() * 4.0
	_skeleton.set_bone_global_pose(at, pose)
	_skeleton.set_bone_global_pose(_bones[&"upperleg.l"], legs[0])
	_skeleton.set_bone_global_pose(_bones[&"upperleg.r"], legs[1])


func _watch(delta: float) -> void:
	var player := _npc.get_player()
	if player == null:
		return
	var to := _skeleton.global_transform.affine_inverse() * (player.global_position + Vector3.UP * 0.85) - _skeleton.get_bone_global_pose(_bones[&"head"]).origin
	var side := atan2(to.x, to.z)
	_aside = side
	if absf(side) > BEHIND and side * _look.y < 0.0:
		side = -side
	var goal := Vector2(clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.3), clampf(side, -NECK, NECK))
	_look = _look.lerp(goal, 1.0 - exp(-GLANCE * delta))


func _pose_head() -> void:
	var at := _bones[&"head"]
	var pose := _skeleton.get_bone_global_pose(at)
	var look := _look * _now[&"look"] * (1.0 - clampf(_now[&"lean"] / 20.0, 0.0, 1.0))
	var turn := Basis.from_euler(Vector3(look.x + deg_to_rad(_now[&"head"]), look.y + deg_to_rad(_now[&"turn"]), deg_to_rad(_now[&"tilt"])))
	pose.basis = turn * pose.basis
	_skeleton.set_bone_global_pose(at, pose)


func _arm_length() -> float:
	return _skeleton.get_bone_global_rest(_bones[&"upperarm.l"]).origin.distance_to(_skeleton.get_bone_global_rest(_bones[&"lowerarm.l"]).origin)


func _pose_arm(side: String, body: Basis) -> void:
	var out := 1.0 if side == "l" else -1.0
	var upper := _arm_length()
	var lower := upper * FOREARM
	var arm := _skeleton.get_bone_global_pose(_bones["upperarm." + side])
	var fore := _skeleton.get_bone_global_pose(_bones["lowerarm." + side])
	var wrist := fore.origin + fore.basis.y.normalized() * lower
	var goal := arm.origin + body * (_hand[side] * Vector3(out, 1.0, 1.0)) * (upper + lower)
	var weight := smoothstep(0.0, 1.0, _hold[side])
	var hand := wrist.lerp(goal, weight) - arm.origin
	hand += body.z * sin(weight * PI) * upper * 0.35
	var pole := (fore.origin - arm.origin).lerp(body * Vector3(out * 0.75, -0.7, -0.35) * upper, weight)
	var elbow := arm.origin + _elbow(hand, pole, upper, lower)
	if _npc.belly != Vector2.ZERO:
		for i in ROUND_BELLY:
			var from := elbow - arm.origin
			hand = hand.normalized() * minf(hand.length(), (upper + lower) * 0.995)
			for share: float in [0.0, 0.35, 0.7, 1.0]:
				var push := _off_belly(arm.origin + from.lerp(hand, share), body)
				pole += push * (1.0 - share)
				hand += push * share
			elbow = arm.origin + _elbow(hand, pole, upper, lower)
	var length := clampf(hand.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var along := hand.normalized()
	_point(_bones["upperarm." + side], elbow - arm.origin)
	_point(_bones["lowerarm." + side], arm.origin + along * length - elbow)


func _elbow(hand: Vector3, pole: Vector3, upper: float, lower: float) -> Vector3:
	var length := clampf(hand.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var along := hand.normalized()
	var ahead := (upper * upper - lower * lower + length * length) / (2.0 * length)
	return along * ahead + (pole - along * pole.dot(along)).normalized() * sqrt(maxf(upper * upper - ahead * ahead, 0.0))


## Way out of the belly, zero if clear of it
func _off_belly(point: Vector3, body: Basis) -> Vector3:
	var at := body.inverse() * (point - _skeleton.get_bone_global_pose(_bones[&"body"]).origin)
	var reach := _arm_length() * (1.0 + FOREARM)
	var below := _skeleton.get_bone_rest(_bones[&"upperarm.l"]).origin.y - at.y
	var wide := _npc.belly * reach * smoothstep(-0.25, 0.4, below / reach)
	var flat := Vector2(at.x, at.z - BELLY_AHEAD * reach)
	var share := Vector2(flat.x / maxf(wide.x, 0.001), flat.y / maxf(wide.y, 0.001)).length()
	if share >= 1.0:
		return Vector3.ZERO
	flat *= 1.0 / maxf(share, 0.05) - 1.0
	return body * Vector3(flat.x, 0.0, flat.y)


func _point(bone: int, way: Vector3) -> void:
	var pose := _skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	_skeleton.set_bone_global_pose(bone, pose)


func _palm(side: String) -> Vector3:
	var fore := _skeleton.get_bone_global_pose(_bones["lowerarm." + side])
	return fore.origin + fore.basis.y.normalized() * _arm_length() * FOREARM * 0.95


func _place_held() -> void:
	if _held == null or not _held.visible:
		return
	var hand := _palm(_held_side)
	var size := 1.0 / _skeleton.global_basis.get_scale().x
	if _putting_away:
		size *= clampf(_hold[_held_side] * 1.6 - 0.2, 0.01, 1.0)
	var girth: float = ITEMS.get(held_item, {}).get("girth", 0.0)
	var palm := _skeleton.get_bone_global_pose(_bones["lowerarm." + _held_side]).basis.x.normalized() * (1.0 if _held_side == "l" else -1.0)
	_held.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), hand + (palm * girth + Vector3(0.0, 0.02, 0.012)) * size)


func _find_eyes() -> void:
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", true, false):
		var eyes: Array[int] = []
		var skin: BaseMaterial3D = null
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null:
				continue
			if material.resource_name in ["eyes", "eye_white"]:
				eyes.append(surface)
			elif material.resource_name == "skin":
				skin = material
		if eyes.is_empty() or skin == null:
			continue
		var own := mesh.mesh.duplicate() as ArrayMesh
		var box := AABB()
		for surface in eyes:
			for point: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				box = AABB(point, Vector3.ZERO) if box == AABB() else box.expand(point)
			var lids := ShaderMaterial.new()
			lids.shader = EYELIDS
			lids.set_shader_parameter(&"lid_color", skin.get_meta(&"lid_color", skin.albedo_color))
			var eye := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			lids.set_shader_parameter(&"eye_color", eye.albedo_color)
			if eye.albedo_texture != null:
				lids.set_shader_parameter(&"eye_paint", eye.albedo_texture)
				var rows := Vector2(1.0, 0.0)
				for spot: Vector2 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]:
					rows = Vector2(minf(rows.x, spot.y), maxf(rows.y, spot.y))
				lids.set_shader_parameter(&"paint_rows", rows)
				lids.set_shader_parameter(&"reach", 0.9)
			own.surface_set_material(surface, lids)
			_eyes.append(lids)
		mesh.mesh = own
		var into := _skeleton.get_bone_global_rest(_bones[&"head"]).affine_inverse()
		_eye_low = into * Vector3(0.0, box.position.y, box.get_center().z)
		_eye_high = into * Vector3(0.0, box.end.y, box.get_center().z)
		return


func _set_lids(parameter: StringName, value: Variant) -> void:
	for lids in _eyes:
		lids.set_shader_parameter(parameter, value)


func _update_blink(delta: float) -> void:
	if _eyes.is_empty():
		return
	_blink_in -= delta
	if _blink_in < -BLINK:
		_blink_in = 0.12 if randf() < 0.15 else randf_range(1.8, 5.0)
	var shut := sin(clampf(-_blink_in / BLINK, 0.0, 1.0) * PI)
	_set_lids(&"lid_top", clampf(maxf(_now[&"lid"], shut * 1.3), 0.0, 1.0))
	_set_lids(&"lid_low", clampf(_now[&"smile"], 0.0, 1.0))


func _place_eyes() -> void:
	if _eyes.is_empty():
		return
	var head := _skeleton.get_global_transform_interpolated() * _skeleton.get_bone_global_pose(_bones[&"head"])
	var low := head * _eye_low
	var up := head * _eye_high - low
	_set_lids(&"eye_center", low)
	_set_lids(&"eye_up", up / maxf(up.length_squared(), 0.0000001))

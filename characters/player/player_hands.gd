## Closes the hero's hands round what he holds and opens them for what he does
extends "res://characters/hands.gd"

const CarryArm := preload("res://characters/player/carry_arm.gd")
const PrayHands := preload("res://characters/player/pray_hands.gd")
const PRAYERS: Array[StringName] = [&"pray", &"bow"]
const HANDLE_AT := Vector3(0.001, 0.0325, 0.0)
const FIST_AT := Vector3(0.0, 0.19, 0.0)
const HANDLE_REACH := 0.03
const SHIELD_GRIP := 0.0085
const BOTTLE_GIRTH := 0.043
const HANDLES: Dictionary[StringName, float] = {
	&"sword": 0.0125,
	&"tanto": 0.016,
	&"destiny_sword": 0.016,
	&"katana": 0.017,
	&"axe": 0.012,
	&"naginata": 0.014,
	&"oni_club": 0.0225,
	&"wooden_mallet": 0.015,
	&"twin_sickles": 0.015,
	&"rice_ball": 0.028,
	&"sushi": 0.038,
	&"mugwort_tonic": 0.042,
	&"ginger_tonic": 0.032,
	&"viper_tonic": 0.014,
}
const ON_PALM: Array[StringName] = [&"stew"]
const ACTS: Dictionary[StringName, StringName] = {
	&"rest": &"flat",
	&"pray": &"flat",
	&"bow": &"flat",
	&"seal": &"flat",
	&"chest": &"flat",
	&"lift": &"flat",
	&"give": &"cup",
	&"place": &"cup",
	&"pick": &"pinch",
	&"pet": &"flat",
	&"receive": &"flat",
	&"mallet": &"haft",
}
const CLOSED_ACTS: Dictionary[StringName, float] = {
	&"free": 0.012,
	&"uncork": 0.028,
	&"mallet_held": 0.015,
}

## What he is busy with, the name of the clip laid over him
var doing := &""
## A shape for one hand alone while he is busy
var sides: Dictionary = {}

var _player: Player
var _arm := CarryArm.new()
var _palms := PrayHands.new()


func _ready() -> void:
	handle_at = HANDLE_AT
	grips = Shapes.HERO_GRIPS
	super()
	_player = owner as Player
	_arm.name = "CarryArm"
	_palms.name = "PrayHands"
	_skeleton.add_child.call_deferred(_arm)
	_skeleton.add_child.call_deferred(_palms)


func _process(delta: float) -> void:
	_choose()
	super(delta)


func _choose() -> void:
	var gear := _player.equipment
	var food := _shown(gear.right_hand)
	var busy := doing != &"" or _player.is_holding()
	_arm.wanted = food != null and not busy and not _is_eating(food) and _player.is_alive()
	_palms.wanted = doing in PRAYERS
	if _palms.wanted and _palms.get_index() < _skeleton.get_child_count() - 1:
		_skeleton.move_child(_palms, -1)
	if busy and _acts():
		return
	var weapon := _shown(gear.weapon_grip)
	var held := weapon if weapon != null else food
	var fighting := weapon == null and food == null and (_player.is_blocking or _player.state_machine.current_state.name == &"Attack")
	if held == null:
		_empty("r", fighting)
	else:
		_close("r", held, weapon != null)
	var second := _shown(gear.left_weapon_grip)
	if second != null:
		_close("l", second, true)
	elif _shown(gear.left_hand) != null:
		grip("l", SHIELD_GRIP, _shown(gear.left_hand).get_child(0) as Node3D, Vector3.AXIS_X)
	elif weapon != null and _is_in_fist("l", weapon):
		_close("l", weapon, true)
	else:
		_empty("l", fighting)


func _acts() -> bool:
	for side: String in ["l", "r"]:
		if sides.has(side):
			hold(side, sides[side])
		elif doing == &"" or ACTS.has(doing):
			hold(side, ACTS.get(doing, &"flat"))
		elif CLOSED_ACTS.has(doing):
			grip(side, CLOSED_ACTS[doing])
		else:
			return false
	return true


func _close(side: String, held: Node3D, is_weapon: bool) -> void:
	var id := StringName(String(held.scene_file_path.get_file().get_basename()))
	if id in ON_PALM:
		_arm.palm_up = true
		hold(side, &"cup")
		return
	_arm.palm_up = false
	var girth: float = BOTTLE_GIRTH if _is_drinking(held) else HANDLES.get(id, HANDLES[&"axe"])
	grip(side, girth, held if is_weapon else null)


func _empty(side: String, closed: bool) -> void:
	if closed:
		fist(side)
	else:
		hold(side, &"relaxed")


func _shown(grip_node: Node3D) -> Node3D:
	if grip_node == null:
		return null
	for model in grip_node.get_children():
		if model is Node3D and (model as Node3D).is_visible_in_tree() and not model.is_queued_for_deletion():
			return model
	return null


func _is_drinking(held: Node3D) -> bool:
	var drinking: Variant = held.get(&"drinking")
	return drinking != null and drinking > 0.0


func _is_eating(food: Node3D) -> bool:
	return _is_drinking(food) or _player.anim_tree.get("parameters/Consume/active")


func _is_in_fist(side: String, handle: Node3D) -> bool:
	var fore := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("lowerarm." + side))
	return (fore * FIST_AT - handle.global_position).slide(handle.global_basis.y.normalized()).length() < HANDLE_REACH

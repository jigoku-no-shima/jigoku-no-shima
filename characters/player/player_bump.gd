class_name PlayerBump
extends NpcTurnSteps

const LEAD := 0.1
const AIR := 0.24
const ENDS := 0.6
const RISE := 0.16
const BOB := 0.05
const CLEAR := 0.03
const LEANS := deg_to_rad(24.0)
const ARMS := deg_to_rad(48.0)
const BACK := Vector2(0.15, 0.03)
const HOME := Vector2(0.32, 0.54)
const LETS_GO := 9.0
const GATHERS := 0.6
const STANDING: Array[StringName] = [&"Idle", &"Talk"]
const MOVING: Array[StringName] = [&"Walk", &"Run"]
const AWAY: Array[StringName] = [&"Dodge", &"Jump", &"Fall", &"Dead"]

@export var player: Player

var _since := INF
var _way := Vector3.BACK
var _high := 0.0
var _rise := 0.0
var _stands := 0.0
var _behind := "l"


func roll_under(way: Vector3, high: float) -> void:
	var state := player.state_machine.current_state.name
	if state in AWAY or not player.is_on_floor():
		return
	_since = 0.0
	_way = way
	_high = high
	_rise = RISE if state in STANDING or state in MOVING else BOB
	_stands = 1.0 if state in STANDING else 0.0
	_behind = ""


func is_bumped() -> bool:
	return _since < ENDS


func _process_modification_with_delta(delta: float) -> void:
	if _since >= ENDS or not player.is_alive():
		return
	var before := _since
	_since += delta
	if before < AIR and _since >= AIR and player.is_on_floor():
		player.play_plant_sound()
	if player.state_machine.current_state.name not in STANDING:
		_stands = move_toward(_stands, 0.0, LETS_GO * delta)
	var part := clampf(_since / AIR, 0.0, 1.0)
	var up := 4.0 * part * (1.0 - part)
	if up <= 0.0 and _stands <= 0.0:
		return
	var skeleton := get_skeleton()
	var world := skeleton.get_global_transform_interpolated()
	var inside := world.affine_inverse()
	var floor_at := player.get_global_transform_interpolated().origin.y
	var feet: Dictionary[String, Transform3D] = {}
	for side in SIDES:
		feet[side] = world * skeleton.get_bone_global_pose(_bones["foot." + side])
	if _behind == "":
		_behind = "l" if (feet["l"].origin - feet["r"].origin).dot(_way) > 0.0 else "r"
	var tips := smoothstep(0.02, 0.13, _since) * (1.0 - smoothstep(0.2, 0.52, _since)) * _stands
	var body := skeleton.get_bone_parent(_bones["upperleg.l"])
	var pose := skeleton.get_bone_global_pose(body)
	pose.basis = Basis((inside.basis * Vector3.UP.cross(_way)).normalized(), LEANS * tips) * pose.basis
	pose.origin += inside.basis * Vector3(0.0, up * _rise, 0.0)
	skeleton.set_bone_global_pose(body, pose)
	_throw_arms(tips)
	var stepped := smoothstep(0.05, 0.2, _since) * (1.0 - smoothstep(HOME.x, HOME.y, _since)) * _stands
	var returns := sin(PI * clampf(inverse_lerp(HOME.x, HOME.y, _since), 0.0, 1.0)) * LIFT * _stands
	for side in SIDES:
		var foot := feet[side]
		var sole := foot.origin.y - floor_at
		var hip := world * skeleton.get_bone_global_pose(_bones["upperleg." + side]).origin
		foot.origin += (hip - foot.origin) * Vector3(1.0, 0.0, 1.0) * GATHERS * up
		foot.origin.y = floor_at + maxf(sole + up * _rise, sole * (1.0 - up) + (_high + CLEAR + 0.043) * up)
		foot.origin += _way * stepped * (BACK.x if side == _behind else BACK.y)
		if side == _behind:
			foot.origin.y += returns
		_pose_leg(side, inside * foot)


func _throw_arms(tips: float) -> void:
	if tips <= 0.0 or player.equipment.get_equipped(&"both_hands") != null or player.is_holding():
		return
	var skeleton := get_skeleton()
	for side in SIDES:
		var arm := skeleton.find_bone("upperarm." + side)
		var pose := skeleton.get_bone_global_pose(arm)
		pose.basis = Basis(Vector3.BACK, ARMS * tips * (1.0 if side == "l" else -1.0)) * pose.basis
		skeleton.set_bone_global_pose(arm, pose)

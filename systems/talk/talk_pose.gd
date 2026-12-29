## The hero in a talk: what he holds is gone, he looks at the other, nods and moves a hand now and then
extends SkeletonModifier3D

const Gestures := preload("res://characters/npcs/gestures.gd")
const FOLLOW := 13.0
const GLANCE := 6.0
const NECK := deg_to_rad(58.0)
const UP_DOWN := deg_to_rad(24.0)
const SMALL: Array[StringName] = [&"nod", &"explain", &"nod", &"chest", &"nod", &"shrug"]
const FIRST := Vector2(1.3, 2.2)
const NEXT := Vector2(3.6, 6.5)
const DOING := &"talk"

var player: Player
var look_from: Callable
var listening := true
## An act moves his arms, so he only looks
var only_looks := false
var playing := &""

var _hides := true
var _bones: Dictionary[StringName, int] = {}
var _time := 0.0
var _wait := 1.5
var _step := 0
var _look := Vector2.ZERO
var _share := 0.0
var _now: Dictionary[StringName, float] = {&"head": 0.0, &"turn": 0.0, &"tilt": 0.0, &"lean": 0.0}
var _hold: Dictionary[String, float] = {"l": 0.0, "r": 0.0}
var _goal := Vector3.ZERO


static func on(who: Player, looks_at: Callable) -> SkeletonModifier3D:
	var skeleton := who.get_node(^"Armature/Skeleton3D") as Skeleton3D
	for child in skeleton.get_children():
		if child.has_meta(DOING):
			child.queue_free()
			child.call(&"give_back")
	var pose: SkeletonModifier3D = load("res://systems/talk/talk_pose.gd").new()
	pose.set_meta(DOING, true)
	pose.player = who
	pose.look_from = looks_at
	skeleton.add_child(pose)
	return pose


func _ready() -> void:
	var skeleton := get_skeleton()
	for bone: StringName in [&"body", &"head", &"upperarm.l", &"lowerarm.l", &"upperarm.r", &"lowerarm.r", &"upperleg.l", &"upperleg.r"]:
		_bones[bone] = skeleton.find_bone(bone)
	_wait = randf_range(FIRST.x, FIRST.y)
	player.equipment.set_hands_shown(false)
	if not player.is_holding():
		_blend_hold(0.0)


func _blend_hold(to: float) -> void:
	if player._hold_tween != null:
		player._hold_tween.kill()
	player._hold_tween = create_tween().set_parallel()
	for blend: String in ["Hold", "HoldShield"]:
		player._hold_tween.tween_property(player.anim_tree, "parameters/%s/blend_amount" % blend, to, 0.3)


func nod() -> void:
	_play(&"nod")


func _play(move: StringName) -> void:
	playing = move
	_time = 0.0
	_wait = randf_range(NEXT.x, NEXT.y)


## Looks away, has everything in his hands again and goes
func finish() -> void:
	listening = false
	playing = &""
	give_back()


func give_back() -> void:
	if not _hides:
		return
	_hides = false
	player.equipment.set_hands_shown(true)
	player._apply_weapon_profile()


func _process(delta: float) -> void:
	if not player.is_talking:
		give_back()
	if listening:
		_wait -= delta
		if _wait <= 0.0 and playing == &"":
			_play(SMALL[_step % SMALL.size()])
			_step += 1
	if playing != &"":
		_time += delta
		if _time >= (Gestures.MOVES[playing]["time"] as float):
			playing = &""
	_share = move_toward(_share, 1.0 if listening else 0.0, delta * 3.5)
	if not listening and _share <= 0.0 and not _hides and _hold["r"] < 0.02 and _hold["l"] < 0.02:
		queue_free()


func _key(keys: Array) -> float:
	if keys.is_empty():
		return 0.0
	for i in range(2, keys.size(), 2):
		if _time < keys[i]:
			return lerpf(keys[i - 1], keys[i + 1], smoothstep(keys[i - 2], keys[i], _time))
	return keys[-1]


func _is_acting() -> bool:
	return player.get_children().any(func(child: Node) -> bool: return child is HandAct)


func _process_modification_with_delta(delta: float) -> void:
	var move: Dictionary = Gestures.MOVES[playing] if playing != &"" else {}
	var ease := 1.0 - exp(-FOLLOW * delta)
	for part in _now:
		_now[part] = lerpf(_now[part], _key(move.get(String(part), [])), ease)
	_turn_head(delta)
	var free := (only_looks or not _is_acting()) and not player.is_holding()
	for side: String in ["r", "l"]:
		var hold := 0.0
		if free and not only_looks and move.has("hand") and (move.has("both") or side == "r"):
			hold = _key(move["hold"]) * 0.8
			_goal = move["hand"]
		_hold[side] = lerpf(_hold[side], hold, 1.0 - exp(-9.0 * delta))
		if _hold[side] > 0.005 and _goal != Vector3.ZERO:
			_reach(side, _goal, smoothstep(0.0, 1.0, _hold[side]))


func _turn_head(delta: float) -> void:
	var skeleton := get_skeleton()
	var at := _bones[&"head"]
	var pose := skeleton.get_bone_global_pose(at)
	if look_from.is_valid():
		var to := skeleton.global_transform.affine_inverse() * (look_from.call() as Vector3) - pose.origin
		var ahead := signf((skeleton.global_basis.inverse() * -player.armature.global_basis.z).z)
		var goal := Vector2(clampf(-atan2(to.y, Vector2(to.x, to.z).length()) * ahead, -UP_DOWN, UP_DOWN), clampf(atan2(to.x * ahead, to.z * ahead), -NECK, NECK))
		_look = _look.lerp(goal, 1.0 - exp(-GLANCE * delta))
	var share := smoothstep(0.0, 1.0, _share)
	var ahead_way := signf((skeleton.global_basis.inverse() * -player.armature.global_basis.z).z)
	var turn := Vector3(_look.x * share + deg_to_rad(_now[&"head"]) * ahead_way, _look.y * share + deg_to_rad(_now[&"turn"]), deg_to_rad(_now[&"tilt"]))
	pose.basis = Basis.from_euler(turn) * pose.basis
	skeleton.set_bone_global_pose(at, pose)


## hand is in arm lengths from the shoulder: outward, up, ahead
func _reach(side: String, hand: Vector3, weight: float) -> void:
	var skeleton := get_skeleton()
	var arm := skeleton.get_bone_global_pose(_bones["upperarm." + side])
	var fore := skeleton.get_bone_global_pose(_bones["lowerarm." + side])
	var upper := arm.origin.distance_to(fore.origin)
	var lower := upper * Gestures.FOREARM
	var ahead := (skeleton.global_basis.inverse() * -player.armature.global_basis.z).normalized()
	var up := (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	var other := skeleton.get_bone_global_pose(_bones["upperarm." + ("l" if side == "r" else "r")])
	var out := (arm.origin - other.origin).slide(up).normalized()
	var wrist := fore.origin + fore.basis.y.normalized() * lower
	var goal := arm.origin + (out * hand.x + up * hand.y + ahead * hand.z) * (upper + lower)
	var way := wrist.lerp(goal, weight) - arm.origin
	way += out * sin(weight * PI) * upper * 0.3
	var length := clampf(way.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var along := way.normalized()
	var pole := (fore.origin - arm.origin).lerp((out * 0.8 - up * 0.5 - ahead * 0.5) * upper, weight)
	pole = (pole - along * pole.dot(along)).normalized()
	var before := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var elbow := arm.origin + along * before + pole * sqrt(maxf(upper * upper - before * before, 0.0))
	_point(_bones["upperarm." + side], elbow - arm.origin)
	_point(_bones["lowerarm." + side], arm.origin + along * length - elbow)


func _point(bone: int, way: Vector3) -> void:
	var skeleton := get_skeleton()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)

## Both hands on what he carries: up from the ground, on the way, and down again. The thing goes where the hands are
extends "res://characters/player/two_hands.gd"

const LIFT_SECONDS := 0.62
const LET_GO_SECONDS := 0.16
const OPEN := 0.09
const LOW_ON_IT := 0.2
const BACK_ON_IT := 0.25
const HEAVE := 0.05
const LONGEST_WAIT := 3.0

var item: CarryItem
var lifted := 1.0
var open := 0.0
## Its place on the ground, seen from his armature
var ground := Transform3D.IDENTITY
## Set while a CarryAct moves lifted and share itself
var led := false

var _player: Player
var _hold: Transform3D
var _size := Vector3.ONE * 0.2
var _middle := Vector3.ZERO
var _leaves := false
## Stands in for a given item until the talk begins and he holds it out
var _double: Node3D
var _waits := 0.0
var _body_rest := 0.0
var _last: Transform3D


static func on(player: Player, thing: CarryItem) -> Node:
	var pose := new()
	pose._player = player
	pose.item = thing
	player.get_node(^"Armature/Skeleton3D").add_child(pose)
	return pose


func _ready() -> void:
	var skeleton := get_skeleton()
	_body_rest = skeleton.get_bone_global_rest(skeleton.find_bone("body")).origin.y
	for part: CollisionShape3D in item.find_children("*", "CollisionShape3D", true, false):
		if part.shape != null:
			var box := part.transform * part.shape.get_debug_mesh().get_aabb()
			_size = box.size
			_middle = box.get_center()
			break
	_hold = _player._hold_point.transform
	_last = item.global_transform


func start_lift() -> void:
	ground = _player.armature.global_transform.affine_inverse() * item.global_transform.orthonormalized()
	lifted = 0.0
	_hold.basis = _nearest_turn(ground.basis) if _is_cube() else Basis.IDENTITY


func let_go() -> void:
	_leaves = true


func keep_for_talk() -> void:
	_waits = LONGEST_WAIT
	lifted = 1.0
	_double = _player.HeldThing.make(item.item_id)
	_player._hold_point.add_child(_double)
	_double.scale = Vector3.ONE * _size[_size.max_axis_index()] / _player.HeldThing.PICTURE
	_double.global_position = item.global_position


func _exit_tree() -> void:
	if is_instance_valid(_double):
		_double.queue_free()


func _process(delta: float) -> void:
	if _double != null:
		_waits -= delta
		if _waits > 0.0 and _player._offered != &"":
			return
		_double.queue_free()
		_double = null
		_leaves = true
	if not is_instance_valid(item) or not item.is_held:
		if not led:
			_leaves = true
	elif not led:
		lifted = move_toward(lifted, 1.0, delta / LIFT_SECONDS)
		share = move_toward(share, 0.0 if _is_busy() else 1.0, delta / LET_GO_SECONDS)
		open = move_toward(open, 0.0, delta)
	if _leaves:
		open = move_toward(open, OPEN, delta * 0.6)
		share = move_toward(share, 0.0, delta / LET_GO_SECONDS)
		if share <= 0.0:
			queue_free()


func _is_busy() -> bool:
	return _player.get_node(^"Armature/Skeleton3D/Hands").doing not in [&"", &"lift"] or not item.visible


func _lead(_delta: float) -> void:
	if _double != null:
		_last = _player.armature.global_transform * place()
	elif is_instance_valid(item) and item.is_inside_tree():
		_last = item.global_transform.orthonormalized() if not item.is_held or _leaves else _player.armature.global_transform * place()
	var ahead := -_player.armature.global_basis.z.normalized()
	var across := _player.armature.global_basis.x.normalized()
	var spot := _last * _middle
	var half := _reach_along(across)
	for i in 2:
		var out := across * (-1.0 if i == 0 else 1.0)
		outs[i] = out
		palms[i] = spot + out * (half + open) + Vector3.DOWN * _size.y * LOW_ON_IT * 0.5 - ahead * _size.z * BACK_ON_IT * 0.5


func _follow() -> void:
	if _double != null:
		_double.global_position = _last.origin
		return
	if not is_instance_valid(item) or not item.is_held or _leaves:
		return
	var off := (palm(0) + palm(1) - palms[0] - palms[1]) * 0.5
	item.global_transform = Transform3D(_last.basis, _last.origin + off * share * minf(lifted * 6.0, 1.0))


func place() -> Transform3D:
	var up := smoothstep(0.0, 1.0, lifted)
	var at := ground.interpolate_with(_hold, up) if lifted < 1.0 else _hold
	var close := sin(up * PI)
	at.origin += Vector3(0.0, HEAVE * sin(up * PI) * 0.5, HEAVE * close)
	var skeleton := get_skeleton()
	at.origin.y += (skeleton.get_bone_global_pose(skeleton.find_bone("body")).origin.y - _body_rest) * up
	return at


func _reach_along(way: Vector3) -> float:
	var total := 0.0
	for axis in 3:
		total += absf(_last.basis[axis].dot(way)) * _size[axis] * 0.5
	return total


func _is_cube() -> bool:
	return is_equal_approx(_size.x, _size.y) and is_equal_approx(_size.y, _size.z)


## A cube looks the same after every quarter turn, so it only turns as far as it must
func _nearest_turn(from: Basis) -> Basis:
	var first := _main_axis(from.x, Vector3.ZERO)
	var second := _main_axis(from.y, first)
	return Basis(first, second, first.cross(second))


func _main_axis(way: Vector3, but_not: Vector3) -> Vector3:
	var free := way * (Vector3.ONE - but_not.abs())
	var out := Vector3.ZERO
	out[free.abs().max_axis_index()] = signf(free[free.abs().max_axis_index()])
	return out

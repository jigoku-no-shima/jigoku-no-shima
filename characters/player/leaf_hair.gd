extends BoneAttachment3D

const OPEN_HATS: Array[StringName] = [&"oni_mask", &"halo"]
const GOURD_OUT := Vector3(0.0, 0.0, -0.016)
const BESIDE_TORCH := Vector3(0.03, 0.0, 0.0)
const GOURD_KNOT := Vector3(-0.092, 0.119, -0.085)
const GOURD_FRONT := -0.08
const GOURD_HANGS := 0.13
const GOURD_LEANS := 0.24
const GOURD_GIVE := 0.9
const GOURD_PULL := 95.0
const GOURD_CALM := 5.0
const GOURD_MOST := Vector2(0.2, 0.45)
const THIGH := 0.064
const BLINK_TIME := 0.16
const LOOK_REACH := Vector2(0.2, 0.1)
const PULL := 0.006
const MOST := 0.045
const EASE := 10.0

@onready var _leaves: MeshInstance3D = $Model/leaf_hair

## Holds his eyes closed, 1 is shut
var shut := 0.0

var _player: Player
var _eyes: ShaderMaterial
var _wait := 2.0
var _blink := 0.0
var _glance := Vector2.ZERO
var _look := Vector2.ZERO
var _glance_left := 0.0
var _last := Vector3.ZERO
var _drag := Vector3.ZERO
var _room := 0.0
var _torch := 0.0
var _knot := Vector3.ZERO
var _knot_speed := Vector3.ZERO
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO


func _ready() -> void:
	_player = get_parent().owner as Player
	_eyes = (get_parent().get_node(^"Cube") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	if _player != null:
		(_player.get_node(^"EquipmentComponent") as EquipmentComponent).equipment_changed.connect(_on_equipment_changed)


func _on_equipment_changed(slot: StringName, item: EquipmentData) -> void:
	if slot == &"head":
		_leaves.visible = item == null or item.id in OPEN_HATS
		for hat: StringName in [&"oni_mask", &"halo"]:
			(_leaves.material_override as ShaderMaterial).set_shader_parameter(hat.trim_prefix("oni_"), 1.0 if item != null and item.id == hat else 0.0)
	elif slot == &"feet":
		_eyes.set_shader_parameter(&"hide_feet", item != null)
	elif slot in [&"chest", &"waist_right"]:
		var gear := _player.get_node(^"EquipmentComponent") as EquipmentComponent
		_eyes.set_shader_parameter(&"hide_cords", gear.get_equipped(&"chest") != null)
		_torch = 1.0 if gear.get_equipped(&"waist_right") != null else 0.0
		_room = 1.0 if gear.get_equipped(&"chest") != null or gear.get_equipped(&"waist_right") != null else 0.0


func _process(delta: float) -> void:
	var here := get_global_transform_interpolated()
	var moved := here.origin - _last
	_last = here.origin
	var pull := Vector3.ZERO
	if delta > 0.0 and moved.length() < 1.0:
		pull = -(here.basis.orthonormalized().inverse() * moved) / delta * PULL
	_drag = _drag.lerp(pull.limit_length(MOST), 1.0 - exp(-EASE * delta))
	(_leaves.material_override as ShaderMaterial).set_shader_parameter(&"drag", _drag)
	if _eyes != null:
		var skeleton := get_parent() as Skeleton3D
		var body := skeleton.find_bone("body")
		var turned := skeleton.get_bone_global_pose(body).basis * skeleton.get_bone_global_rest(body).basis.inverse()
		_hang(skeleton, body, delta)
		_eyes.set_shader_parameter(&"gourd_out", turned * (GOURD_OUT * _room + BESIDE_TORCH * _torch))
		_eyes.set_shader_parameter(&"gourd_swing", turned * Vector3(_swing.x, 0.0, -_swing.y))
		_move_eyes(delta)


func _hang(skeleton: Skeleton3D, body: int, delta: float) -> void:
	var hip := skeleton.get_bone_global_pose(body)
	var world := skeleton.get_global_transform_interpolated() * hip
	var knot := world * GOURD_KNOT
	if delta <= 0.0 or knot.distance_to(_knot) > 1.0:
		_knot = knot
		_knot_speed = Vector3.ZERO
		return
	var time := minf(delta, 0.033)
	var speed := (knot - _knot) / delta
	var push := world.basis.orthonormalized().inverse() * (_knot_speed - speed) * GOURD_GIVE
	_knot = knot
	_knot_speed = speed
	_swing_speed += Vector2(push.x, -push.z) - _swing * GOURD_PULL * time
	_swing_speed *= exp(-GOURD_CALM * time)
	_swing += _swing_speed * time
	var thigh := hip.affine_inverse() * skeleton.get_bone_global_pose(skeleton.find_bone("upperleg.r"))
	var low := GOURD_KNOT.y - GOURD_HANGS
	var down := clampf((low - thigh.origin.y) / minf(thigh.basis.y.y, -0.3), 0.0, 0.2)
	var least := maxf(_room * GOURD_LEANS, (GOURD_FRONT - (thigh.origin.z + thigh.basis.y.z * down - THIGH)) / GOURD_HANGS - _room * GOURD_LEANS * 0.5)
	var inside := Vector2(clampf(_swing.x, -GOURD_MOST.x * (1.0 - _torch), GOURD_MOST.x), clampf(_swing.y, least, maxf(GOURD_MOST.y, least)))
	if inside.x != _swing.x:
		_swing_speed.x = 0.0
	if inside.y != _swing.y:
		_swing_speed.y = 0.0
	_swing = inside


func _move_eyes(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_blink = BLINK_TIME
		_wait = randf_range(1.8, 5.5) if randf() > 0.2 else 0.3
	_blink = maxf(_blink - delta, 0.0)
	_glance_left -= delta
	if _glance_left <= 0.0:
		_glance_left = randf_range(1.2, 4.0)
		_glance = Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6)) if randf() < 0.55 else Vector2.ZERO
	var goal := _glance
	if _player != null and _player.lock_on.is_locked():
		var way := global_basis.orthonormalized().inverse() * (_player.lock_on.get_aim_point() - global_position)
		goal = Vector2(way.x, way.y).normalized() * clampf(Vector2(way.x, way.y).length() / maxf(absf(way.z), 0.1), 0.0, 1.0)
	_look = _look.lerp(goal * LOOK_REACH, 1.0 - exp(-14.0 * delta))
	_eyes.set_shader_parameter(&"look", _look)
	_eyes.set_shader_parameter(&"blink", maxf(shut, sin(_blink / BLINK_TIME * PI)))

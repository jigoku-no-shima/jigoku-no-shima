class_name Scarf
extends BoneAttachment3D

static var REST: Array[PackedVector3Array] = [
	PackedVector3Array([Vector3(0.0260, 0.3723, -0.0660), Vector3(0.0571, 0.3326, -0.1190), Vector3(0.0764, 0.2643, -0.1452), Vector3(0.0870, 0.1904, -0.1592), Vector3(0.0944, 0.1153, -0.1688), Vector3(0.1000, 0.0403, -0.1800)]),
	PackedVector3Array([Vector3(0.0120, 0.3723, -0.0660), Vector3(-0.0090, 0.3500, -0.1156), Vector3(-0.0164, 0.2977, -0.1435), Vector3(-0.0202, 0.2393, -0.1566), Vector3(-0.0220, 0.1798, -0.1641), Vector3(-0.0240, 0.1203, -0.1720)]),
	PackedVector3Array([Vector3(0.0140, 0.1323, -0.0985), Vector3(0.0145, 0.0932, -0.1045), Vector3(0.0150, 0.0537, -0.1065), Vector3(0.0160, 0.0141, -0.1055), Vector3(0.0170, -0.0254, -0.1040), Vector3(0.0180, -0.0649, -0.1020)]),
]
const LENGTHS: Array[float] = [0.3801, 0.3000, 0.1979]
const JOINTS := 6
const WAIST := 2
const SEAT := Vector2(-0.068, -0.101)
const SEAT_FROM := -0.01
const SEAT_TO := 0.055
const BESIDE_GOURD := -0.02
const LEGS: Dictionary[StringName, float] = {&"upperleg.l": 0.064, &"upperleg.r": 0.046}
const FALL := 9.8
const DRAG := 2.4
const LEAVE := 9.0
const CALM := 14.0
const HOME := 7.0
const STEADY := 9.0
const TRAIL := Vector3(0.0, 0.05, -0.12)
const WAIST_TRAIL := 0.25
const LIES_AT := 0.8
const BOWS_AT := 0.88
const HALF_WIDE := 0.055
const SEAT_LEANS := -0.01
const BENDS: Array[float] = [0.9, 0.9, 0.5]
const LIES_LAYERS := 0.35
const BOWS_LAYERS := 0.75
const GIVE := 0.7
const RUSH_SPEED := 7.0
const RUSH_EASE := 6.0
const STEP := 1.0 / 60.0
const LONGEST_FRAME := 0.05
const SETTLE_STEPS := 40
const JUMP := 0.5
const JUMP_SPEED := 40.0
const JUMP_TURN := 1.2
const LOW := 0.02
const HIGH := 0.36
const DEEP_LOW := 0.143
const DEEP_HIGH := 0.118
const WIDE := 1.2
const CLOTH := 0.008
const INNER_FIRST: Array[int] = [2, 1, 0]
const LAYER := 0.018
const APART := 60.0
const ARMOR_BACK := Vector3(0.0, 0.0, -0.024)
const FLASH_TIME := 0.08
const SEAL_BACK: Array[float] = [-0.118, -0.1135]
const SEAL_FOOT := 0.03
const STRAPS_FROM := 0.265
const STRAPS_PRESS := 0.19
const SEAL_LAYERS := 0.3
const SEAL_FREE := 0.12
const LOOSENS := 3.5

@onready var _tails: Array[MeshInstance3D] = [$Tails/tail_long, $Tails/tail_short, $Tails/waist_cloth]

var _spots: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _speeds: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _last := Transform3D.IDENTITY
var _fresh := true
var _ground: Player
var _flash := Color.TRANSPARENT
var _flash_left := 0.0
var _rush := 0.0
var _ticks := 0
var _waist := Vector3.ZERO
var pressed := false: set = _press
var _flat := 0.0

var _legs: Dictionary[StringName, Transform3D] = {}


func _ready() -> void:
	_ground = get_parent().owner as Player
	if _ground != null:
		(_ground.get_node(^"EquipmentComponent") as EquipmentComponent).equipment_changed.connect(_on_equipment_changed)


func _on_equipment_changed(slot: StringName, item: EquipmentData) -> void:
	if slot == &"chest":
		_waist = ARMOR_BACK if item != null else Vector3.ZERO


func _press(on: bool) -> void:
	pressed = on
	if on:
		_lie_flat(1.0)


func _lie_flat(amount: float) -> void:
	_flat = amount
	for tail in _tails:
		(tail.material_override as ShaderMaterial).set_shader_parameter(&"loose", 1.0 - amount)


func _process(delta: float) -> void:
	_take_flash(delta)
	if _ground != null and not get_tree().physics_interpolation:
		var ticks := Engine.get_physics_frames()
		delta = float(ticks - _ticks) / Engine.physics_ticks_per_second
		_ticks = ticks
		if delta == 0.0 and not _fresh:
			return
	if not pressed and _flat > 0.0:
		_lie_flat(move_toward(_flat, 0.0, LOOSENS * delta))
	var here := get_global_transform_interpolated()
	if not is_visible_in_tree() or here.basis.get_scale().x < 0.99:
		_fresh = true
		_show(REST, 0.0)
		return
	here = here.orthonormalized()
	_find_legs()
	var moved := here.origin.distance_to(_last.origin)
	if _fresh or (moved > JUMP and moved > JUMP_SPEED * delta) or here.basis.get_rotation_quaternion().angle_to(_last.basis.get_rotation_quaternion()) > JUMP_TURN:
		_settle(here)
	elif delta > 0.0:
		var time := minf(delta, LONGEST_FRAME)
		var steps := ceili(time / STEP - 0.1)
		for step in maxi(steps, 1):
			_move(_last.interpolate_with(here, float(step + 1) / maxi(steps, 1)), time / maxi(steps, 1))
		_rush = lerpf(_rush, clampf(moved / delta / RUSH_SPEED, 0.0, 1.0), 1.0 - exp(-RUSH_EASE * delta))
	_last = here
	var back := here.affine_inverse()
	var local: Array[PackedVector3Array] = [back * _spots[0], back * _spots[1], back * _spots[2]]
	_show(local, _rush)


func _take_flash(delta: float) -> void:
	_flash_left -= delta
	for tail in _tails:
		var over := tail.material_overlay as StandardMaterial3D
		if over != null:
			_flash = over.albedo_color
			_flash_left = FLASH_TIME
			tail.material_overlay = null
	for tail in _tails:
		(tail.material_override as ShaderMaterial).set_shader_parameter(&"flash", _flash if _flash_left > 0.0 else Color.TRANSPARENT)


func _settle(here: Transform3D) -> void:
	for tail in REST.size():
		_spots[tail] = here * REST[tail]
		_speeds[tail] = PackedVector3Array()
		_speeds[tail].resize(JOINTS)
	for step in SETTLE_STEPS:
		_move(here, STEP)
	_rush = 0.0
	_fresh = false


func _move(here: Transform3D, time: float) -> void:
	var slow := exp(-DRAG * time)
	var hold := 1.0 - exp(-LEAVE * time)
	var calm := 1.0 - exp(-CALM * time)
	var apart := 1.0 - exp(-APART * time)
	var prone := smoothstep(0.3, 0.7, -here.basis.z.normalized().y)
	var upright := maxf(smoothstep(0.75, 0.95, here.basis.y.normalized().y), prone)
	var home := (1.0 - exp(-HOME * time)) * upright
	var steady := (1.0 - exp(-STEADY * time)) * upright
	var back := here.affine_inverse()
	var layers := LAYER * maxf(smoothstep(0.3, 0.8, here.basis.y.normalized().y), prone)
	layers *= lerpf(1.0, SEAL_LAYERS, _flat)
	var bows := smoothstep(0.45, 0.7, here.basis.y.normalized().y)
	layers *= lerpf(1.0, lerpf(LIES_LAYERS, BOWS_LAYERS, bows), prone)
	var deep := lerpf(1.0, lerpf(LIES_AT, BOWS_AT, bows), prone)
	var leans := bows * (1.0 - smoothstep(0.75, 0.95, here.basis.y.normalized().y))
	var floor_at := _ground.get_global_transform_interpolated().origin.y + LOW if _ground != null else -INF
	for layer in INNER_FIRST.size():
		var tail := INNER_FIRST[layer]
		var unders: Array[PackedVector2Array] = []
		for under in layer:
			unders.append(_side_view(back * _spots[INNER_FIRST[under]]))
		var spots := _spots[tail]
		var speeds := _speeds[tail]
		var link := LENGTHS[tail] / (JOINTS - 1)
		var room := _waist if tail == WAIST else Vector3.ZERO
		var knot := here * (REST[tail][0] + room)
		speeds[0] = (knot - spots[0]) / time
		spots[0] = knot
		for joint in range(1, JOINTS):
			var old := spots[joint]
			var speed := (speeds[joint] + Vector3.DOWN * FALL * time) * slow
			speed = speed.lerp(speeds[joint - 1], calm)
			speed = speed.lerp(speeds[0], steady)
			var far := float(joint) / (JOINTS - 1)
			var spot := old + speed * time
			var hangs := REST[tail][joint] + room + TRAIL * _rush * far * (WAIST_TRAIL if tail == WAIST else 1.0)
			hangs.z = lerpf(hangs.z, (back * spot).z, prone)
			spot = spot.lerp(here * hangs, home)
			var wanted := spot
			if joint == 1:
				spot = spot.lerp(here * (REST[tail][1] * Vector3(1.0, 1.0, deep) + room), 1.0 if tail == WAIST else hold)
			var way := (spot - spots[joint - 1]).normalized()
			if joint > 1:
				var before := (spots[joint - 1] - spots[joint - 2]).normalized()
				var bend := before.angle_to(way)
				if bend > BENDS[tail]:
					way = before.slerp(way, BENDS[tail] / bend)
			spot = spots[joint - 1] + way * link
			var linked := spot
			var room_out := layers * layer * minf(joint * 0.5, 1.0)
			var inside := back * spot
			if layers > 0.0 and joint > 1:
				for under in unders:
					inside = inside.lerp(_over(inside, under, room_out / layer), apart)
			inside = _behind(inside, room, leans) if tail == WAIST else _outside(inside, room_out, deep, HALF_WIDE * leans)
			if _flat > 0.0 and tail != WAIST:
				inside.z = maxf(inside.z, SEAL_BACK[tail] - maxf(SEAL_FOOT - inside.y, 0.0) + maxf(inside.y - STRAPS_FROM, 0.0) * STRAPS_PRESS - SEAL_FREE * (1.0 - _flat))
			spot = here * inside
			spot.y = maxf(spot.y, floor_at + room_out * 0.5)
			spots[joint] = spot
			speeds[joint] = (spot - old) / time
			if joint > 1:
				speeds[joint - 1] -= (linked - wanted) / time * GIVE
		_spots[tail] = spots
		_speeds[tail] = speeds


func _outside(spot: Vector3, layers := 0.0, lies := 1.0, wide := 0.0) -> Vector3:
	spot.y = minf(spot.y, HIGH)
	var deep := remap(clampf(spot.y, LOW, HIGH), LOW, HIGH, DEEP_LOW, DEEP_HIGH) * lies + CLOTH + layers
	var part := Vector2(spot.x / (deep * WIDE), spot.z / deep).length()
	if part < 1.0 and part > 0.001:
		spot.x /= part
		spot.z /= part
	if wide > 0.0 and spot.z < 0.0:
		var inner := maxf(absf(spot.x) - wide, 0.0) / (deep * WIDE)
		spot.z = minf(spot.z, -deep * sqrt(maxf(1.0 - inner * inner, 0.0)))
	return spot


func _find_legs() -> void:
	var skeleton := get_parent() as Skeleton3D
	var body := skeleton.get_bone_global_pose(bone_idx).affine_inverse()
	for leg in LEGS:
		_legs[leg] = body * skeleton.get_bone_global_pose(skeleton.find_bone(leg))


func _behind(spot: Vector3, room: Vector3, leans := 0.0) -> Vector3:
	var further := (SEAT_LEANS + room.z * 0.6) * leans
	var back := lerpf(SEAT.x + further, SEAT.y + further, smoothstep(SEAT_FROM, SEAT_TO, spot.y))
	for leg in _legs:
		var way := _legs[leg].basis.y
		var down := clampf((spot.y - _legs[leg].origin.y) / minf(way.y, -0.3), 0.0, 0.2)
		back = minf(back, _legs[leg].origin.z + way.z * down - LEGS[leg])
	spot.z = minf(spot.z, back + room.z - CLOTH * 0.5)
	spot.x = maxf(spot.x, BESIDE_GOURD)
	return spot


func _over(spot: Vector3, under: PackedVector2Array, gap: float) -> Vector3:
	var flat := Vector2(spot.y, spot.z)
	var nearest := INF
	var at := 0
	for joint in JOINTS - 1:
		var far := flat.distance_squared_to((under[joint] + under[joint + 1]) * 0.5)
		if far < nearest:
			nearest = far
			at = joint
	var link := under[at + 1] - under[at]
	var part := clampf((flat - under[at]).dot(link) / maxf(link.length_squared(), 0.000001), 0.0, 2.0 if at == JOINTS - 2 else 1.0)
	var before := (under[at + 1] - under[maxi(at - 1, 0)]).normalized()
	var after := (under[mini(at + 2, JOINTS - 1)] - under[at]).normalized()
	var way := before.lerp(after, minf(part, 1.0)).normalized()
	var face := Vector2(-way.y, way.x)
	var push := face * maxf(gap - (flat - under[at] - link * part).dot(face), 0.0) * (1.0 - maxf(part - 1.0, 0.0))
	return spot + Vector3(0.0, push.x, push.y)


func _side_view(spots: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for spot in spots:
		flat.append(Vector2(spot.y, spot.z))
	return flat


func _show(spots: Array[PackedVector3Array], rush: float) -> void:
	for tail in _tails.size():
		var look := _tails[tail].material_override as ShaderMaterial
		look.set_shader_parameter(&"joints", spots[tail])
		look.set_shader_parameter(&"rush", rush)

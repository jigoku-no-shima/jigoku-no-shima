extends SkeletonModifier3D

const Page := preload("res://characters/enemies/enma/enma_page.gd")
const TIP := Vector3(0.0, 0.0, -0.4)
const POT := Vector3(-0.613, Page.HEIGHT + 0.06, 1.6)
const DIPS := {&"write": [Vector4(-1.0, -0.5, 0.4, 1.3), Vector4(14.0, 14.75, 16.0, 17.0)], &"entrance": [Vector4(3.38, 3.86, 4.1, 4.11)]}
const TAKES := Vector4(4.22, 4.4, 4.5, 4.72)
const LIFTS := Vector4(4.22, 4.4, 4.85, 5.2)
const ROUND_HANDLE := Vector4(3.98, 4.14, 4.26, 4.44)
const PULLS_BACK := 0.6
const LEAVES_BRUSH := 0.25
const PUSHES_UP := Vector4(0.36, 0.44, 0.71, 0.77)
const ON_LEFT_ARM := Vector3(0.835, 1.06, 0.12)
const ON_RIGHT_ARM := 0.025
const DIP_LEAN := 0.13
const BESIDE_STAMP := Vector2(-0.66, 0.65)
const OVER_ROLL := Vector2(0.3, 0.34)
const HITS := Vector4(5.64, 5.72, 6.3, 6.6)
const STANDS_IN: Array[StringName] = [&"sit", &"taps", &"pound", &"throw"]
const SETTLES := Vector2(0.24, 0.7)
const SETTLE_SPEED := 4.0
const LOOKS_UP := Vector4(12.4, 12.9, 13.4, 13.9)
const TURNS := 22.0
const TURN_SPEED := 2.2
const REACHES := 0.998
const HAIR := preload("res://characters/enemies/enma/enma_brush.gdshader")
const PRESSES := 0.8
const RESTS_ON := 0.012
const PRESS_SPEED := 16.0
const BENDS := 3.0
const TRAILS := 9.0
const STANDS := Vector3(0.07, 1.0, 0.125)
const FOLLOWS := 5.0
const LAGS_MOST := 0.12
const HANDLE := 1.0
const OVER_POT := 0.24
const WAITS := Vector4(10.5, 11.4, 13.7, 14.3)
const WAITS_AT := Vector3(-0.17, Page.HEIGHT + 0.12, 1.22)
const FAR_LEAN := 0.14
const FAR_ROW := Vector2(1.7, 1.93)
const OPENS_FOR := 0.2
const CARRIES_ON := 0.6
const CLOSES := 6.0
const SPINE: Array[StringName] = [&"Spine", &"Spine1", &"Spine2"]
const HAIR_FROM := -0.22
const BELOW_BAND := -0.255
const HAIR_SHAPE: Array[Vector2] = [Vector2(-0.22, 0.034), Vector2(-0.26, 0.05), Vector2(-0.3, 0.046), Vector2(-0.345, 0.029), Vector2(-0.38, 0.013), Vector2(-0.4, 0.002)]
const HAIR_RINGS := 18
const HAIR_SIDES := 24
const GRIPS := {
	&"RightHandThumb": [Quaternion(-0.4473, -0.7779, 0.4413, 0.0076), Quaternion(-0.2031, -0.249, 0.1251, 0.9386), Quaternion(-0.5575, 0.0253, -0.1631, 0.8136)],
	&"RightHandIndex": [Quaternion(-0.6232, -0.5, -0.244, 0.5496), Quaternion(-0.0446, -0.1129, 0.1132, 0.9861), Quaternion(-0.5062, 0.1227, 0.2959, 0.8007)],
	&"RightHandMiddle": [Quaternion(-0.4834, -0.3052, -0.4726, 0.6707), Quaternion(-0.0781, -0.0225, -0.0025, 0.9967), Quaternion(-0.2279, 0.0051, -0.086, 0.9699)],
	&"RightHandRing": [Quaternion(-0.3811, -0.2531, -0.4701, 0.7548), Quaternion(-0.0726, 0.1261, -0.0977, 0.9845), Quaternion(-0.2793, -0.0485, -0.352, 0.8921)],
	&"RightHandPinky": [Quaternion(-0.1212, 0.008, -0.3485, 0.9294), Quaternion(0.0782, 0.1764, -0.2027, 0.96), Quaternion(0.0434, -0.1101, -0.3537, 0.9278)],
	&"LeftHandThumb": [Quaternion(0.5691, -0.6759, 0.4678, 0.0209), Quaternion(-0.2084, 0.2556, -0.1623, 0.93), Quaternion(-0.637, -0.0678, 0.0308, 0.7673)],
	&"LeftHandIndex": [Quaternion(-0.5273, 0.6444, 0.2766, 0.4798), Quaternion(-0.0563, -0.0008, -0.0493, 0.9972), Quaternion(-0.6311, -0.0624, -0.238, 0.7356)],
	&"LeftHandMiddle": [Quaternion(-0.3978, 0.4739, 0.4515, 0.6429), Quaternion(-0.0766, 0.038, -0.0184, 0.9962), Quaternion(-0.6608, -0.0326, 0.1407, 0.7365)],
	&"LeftHandRing": [Quaternion(-0.3372, 0.4519, 0.4603, 0.6857), Quaternion(-0.0498, -0.1139, 0.054, 0.9908), Quaternion(-0.2803, 0.0384, 0.2159, 0.9345)],
	&"LeftHandPinky": [Quaternion(-0.1287, 0.3223, 0.3763, 0.859), Quaternion(-0.034, -0.1072, 0.0846, 0.9901), Quaternion(-0.2384, 0.0959, 0.4711, 0.8438)],
}

var page: Page
var brush: MeshInstance3D
var stamp: Node3D
var stamp_stands: Node3D
var stamp_hits := Vector3.ZERO
var enma: EnmaBoss
var miss := 0.0
var twist := 0.0

var _bones: Dictionary[StringName, int] = {}
var _turned := 0.0
var _settled := 0.0
var _brush_by := Vector3.ZERO
var _brush_turn := Basis.IDENTITY
var _guided: StringName = &""
var _guided_by := Vector3.ZERO
var _guides := false
var _carries := 1.0
var _carried := Vector3.ZERO
var _carried_turn := Basis.IDENTITY
var _carried_weight := 0.0
var _weight := 0.0
var _hair := ShaderMaterial.new()
var _trail := Vector3.ZERO
var _pressed := 0.0
var _rests_at := Vector3.INF
var _last_spot := Vector3.INF
var _grips: Dictionary[String, float] = {"Right": 1.0, "Left": 1.0}


func _ready() -> void:
	_hair.shader = HAIR
	brush.material_override = _hair
	brush.mesh = _with_fine_hair(brush.mesh)
	var skeleton := get_skeleton()
	for part: StringName in [&"RightArm", &"RightForeArm", &"RightHand", &"LeftArm", &"LeftForeArm", &"LeftHand", &"Neck", &"Head", &"Spine", &"Spine1", &"Spine2"]:
		_bones[part] = skeleton.find_bone("mixamorig_" + part)
	for finger: StringName in GRIPS:
		for joint in 3:
			var part := StringName(finger + str(joint + 1))
			_bones[part] = skeleton.find_bone("mixamorig_" + part)
	_bones[&"weapon"] = skeleton.find_bone(&"weapon")
	for bone in skeleton.get_bone_children(_bones[&"LeftHand"]):
		if skeleton.get_bone_name(bone).begins_with("scroll"):
			_bones[&"scroll"] = bone


func _process_modification_with_delta(delta: float) -> void:
	var player := enma.anim_player
	var clip := player.assigned_animation
	if clip == &"":
		return
	var at := player.current_animation_position if player.is_playing() else player.get_animation(clip).length
	_look_at_player(clip, at, delta)
	_twist_body()
	var writes := clip == &"talk" or DIPS.has(clip)
	_close_hand("Right", writes and brush.visible and (clip != &"entrance" or at < EnmaBoss.LAY_AT - OPENS_FOR), delta)
	_close_hand("Left", writes and page.holds_roll(), delta)
	if brush.visible and writes:
		_guide_brush(clip, at, delta)
		_bend_hair(delta)
		return
	_guides = false
	_guided = &""
	_rests_at = Vector3.INF
	if clip == &"entrance":
		_guide_stamp(at)
	if clip == &"stand_up":
		_push_up(_window(PUSHES_UP, at))
	var stands := STANDS_IN.has(clip) or (clip == &"entrance" and at > HITS.y)
	_settled = move_toward(_settled, 1.0 if stands else 0.0, delta * SETTLE_SPEED)
	if stamp.is_visible_in_tree() and _settled > 0.0:
		_settle_stamp()


func _twist_body() -> void:
	if is_zero_approx(twist):
		return
	var skeleton := get_skeleton()
	var stays := skeleton.get_bone_global_pose(_bones[&"RightHand"])
	for part in SPINE:
		var pose := skeleton.get_bone_global_pose(_bones[part])
		pose.basis = Basis(Vector3.UP, twist / SPINE.size()) * pose.basis
		skeleton.set_bone_global_pose(_bones[part], pose)
	var hand := skeleton.get_bone_global_pose(_bones[&"RightHand"])
	_reach(stays.origin - hand.origin, stays.basis * hand.basis.inverse())


func _close_hand(side: String, closed: bool, delta: float) -> void:
	_grips[side] = move_toward(_grips[side], 1.0 if closed else 0.0, CLOSES * delta)
	if _grips[side] <= 0.0:
		return
	var skeleton := get_skeleton()
	for finger: StringName in GRIPS:
		if not finger.begins_with(side):
			continue
		for joint in 3:
			var bone := _bones[StringName(finger + str(joint + 1))]
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(GRIPS[finger][joint], smoothstep(0.0, 1.0, _grips[side])))


static func _with_fine_hair(from: Mesh) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tints := {}
	for surface in from.get_surface_count():
		var parts := from.surface_get_arrays(surface)
		var at: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		for i in range(0, order.size(), 3):
			var hair := minf(at[order[i]].z, minf(at[order[i + 1]].z, at[order[i + 2]].z)) < BELOW_BAND
			for k in 3:
				var one := order[i + k]
				if hair:
					tints[roundi(at[one].z * 200.0)] = parts[Mesh.ARRAY_COLOR][one]
					continue
				made.set_color(parts[Mesh.ARRAY_COLOR][one])
				made.set_normal(parts[Mesh.ARRAY_NORMAL][one])
				made.add_vertex(at[one])
	var shape := Curve2D.new()
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array(HAIR_SHAPE.map(func(spot: Vector2) -> float: return inverse_lerp(HAIR_FROM, TIP.z, spot.x)))
	tint.colors = PackedColorArray(HAIR_SHAPE.map(func(spot: Vector2) -> Color: return tints[roundi(spot.x * 200.0)]))
	for i in HAIR_SHAPE.size():
		var way := (HAIR_SHAPE[mini(i + 1, HAIR_SHAPE.size() - 1)] - HAIR_SHAPE[maxi(i - 1, 0)]) / 6.0
		shape.add_point(HAIR_SHAPE[i], -way, way)
	var long := shape.get_baked_length()
	for ring in HAIR_RINGS:
		var ends := [shape.sample_baked(long * ring / HAIR_RINGS, true), shape.sample_baked(long * (ring + 1) / HAIR_RINGS, true)]
		var steep: Vector2 = (ends[1] - ends[0]).normalized()
		for side in HAIR_SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var spot: Vector2 = ends[corner.y]
				var way := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (side + corner.x) / HAIR_SIDES)
				made.set_color(tint.sample(inverse_lerp(HAIR_FROM, TIP.z, spot.x)))
				made.set_normal(way * -steep.x + Vector3(0.0, 0.0, steep.y))
				made.add_vertex(way * spot.y + Vector3(0.0, 0.0, spot.x))
	made.set_material(from.surface_get_material(0))
	return made.commit()


func _guide_brush(clip: StringName, at: float, delta: float) -> void:
	var skeleton := get_skeleton()
	var spot := page.brush_target()
	var target: Vector3 = spot["at"]
	var weight := 1.0 if DIPS.has(clip) else 0.0
	var wide: float = spot["wide"]
	_pressed = lerpf(_pressed, RESTS_ON + wide * PRESSES if wide > 0.0 else 0.0, 1.0 - exp(-PRESS_SPEED * delta))
	target.y -= _pressed
	if clip == &"write":
		target = target.lerp(WAITS_AT, _window(WAITS, at))
	var dipped := 0.0
	for dip: Vector4 in DIPS.get(clip, []):
		var in_pot := _window(dip, at)
		if in_pot > 0.0:
			dipped = in_pot
			target = target.lerp(POT, in_pot) + Vector3.UP * OVER_POT * sin(PI * in_pot)
	_rests_at = target if _rests_at == Vector3.INF else _rests_at.lerp(target, 1.0 - exp(-FOLLOWS * delta))
	var weapon := skeleton.get_bone_global_pose(_bones[&"weapon"])
	var tip := weapon * (brush.transform * TIP)
	var way := skeleton.global_transform.affine_inverse() * _desk() * target - tip
	if clip != _guided:
		_guided = clip
		_carried = _guided_by
		_carried_turn = _brush_turn
		_carried_weight = _weight
		_carries = 0.0 if _guides else 1.0
	_guides = true
	_carries = move_toward(_carries, 1.0, delta / CARRIES_ON)
	var share := smoothstep(0.0, 1.0, _carries)
	var own := weight
	weight = lerpf(_carried_weight, weight, share)
	_weight = weight
	var by := _carried.lerp(way * own, share)
	_guided_by = by
	var over := _desk().affine_inverse() * (skeleton.global_transform * (tip + by))
	var needs := OVER_ROLL.x * (1.0 - smoothstep(0.1, OVER_ROLL.y, absf(over.x - Page.ENDS.x))) * (1.0 - weight * weight)
	by.y += maxf(needs - maxf(over.y - Page.HEIGHT, 0.0), 0.0) / 2.0
	var inward := (skeleton.global_basis.inverse() * _desk().basis.x).normalized()
	by += inward * maxf(BESIDE_STAMP.x - over.x, 0.0) * (1.0 - smoothstep(BESIDE_STAMP.y, BESIDE_STAMP.y + 0.3, over.y - Page.HEIGHT)) / 2.0
	var lags := ((_rests_at - target) * Vector3(1.0, 0.0, 1.0)).limit_length(LAGS_MOST) / HANDLE * (1.0 - dipped)
	var stands := STANDS + lags + Vector3.FORWARD * FAR_LEAN * smoothstep(FAR_ROW.x, FAR_ROW.y, target.z) * (1.0 - dipped)
	stands = (skeleton.global_basis.inverse() * _desk().basis * stands).normalized() + inward * DIP_LEAN * dipped
	var handle := (weapon.basis * brush.basis.z).normalized()
	var turn := Basis(Quaternion(handle, handle.slerp(stands.normalized(), weight).normalized()))
	turn = Basis(Quaternion(_carried_turn).slerp(Quaternion(turn.orthonormalized()), share))
	var hand := skeleton.get_bone_global_pose(_bones[&"RightHand"]).origin
	var wanted := tip + by + turn * (hand - tip) - hand
	var moved := _reach(wanted, turn)
	weapon = Transform3D(turn * weapon.basis, tip + by + turn * (weapon.origin - tip) + moved - wanted)
	skeleton.set_bone_global_pose(_bones[&"weapon"], weapon)
	miss = (wanted - moved).length() * 2.0
	_brush_by = moved
	_brush_turn = turn


func _bend_hair(delta: float) -> void:
	var spot := _desk() * (page.brush_target()["at"] as Vector3)
	if _last_spot != Vector3.INF and delta > 0.0:
		_trail = _trail.lerp(((_last_spot - spot) / delta * BENDS * Vector3(1.0, 0.0, 1.0)).limit_length(1.0), 1.0 - exp(-TRAILS * delta))
	_last_spot = spot
	_hair.set_shader_parameter(&"paper", (_desk() * Vector3(0.0, Page.HEIGHT, 0.0)).y)
	_hair.set_shader_parameter(&"trail", _trail)


func _guide_stamp(at: float) -> void:
	var back := _window(ROUND_HANDLE, at)
	var leaves := 1.0 - smoothstep(0.0, LEAVES_BRUSH, at - EnmaBoss.LAY_AT)
	if back > 0.0 or leaves > 0.0:
		var pulled := get_skeleton().global_transform.affine_inverse().basis * _desk().basis.z * -PULLS_BACK * back
		_reach(pulled + _brush_by * leaves, Basis.IDENTITY.slerp(_brush_turn, leaves))
	var takes := _window(TAKES, at)
	var hits := _window(HITS, at)
	var lifts := _window(LIFTS, at)
	if lifts > 0.0:
		_put_stamp(stamp_stands.global_position, lifts, takes)
	elif hits > 0.0:
		_put_stamp(_desk() * stamp_hits, hits, hits)


func _settle_stamp() -> void:
	var held := get_skeleton().global_transform * get_skeleton().get_bone_global_pose(_bones[&"weapon"]) * stamp.transform.origin
	var gap := (_desk().affine_inverse() * held).y - stamp_hits.y
	var weight := (1.0 - smoothstep(SETTLES.x, SETTLES.y, gap)) * smoothstep(0.0, 1.0, _settled)
	if weight > 0.0:
		_put_stamp(held + Vector3.DOWN * gap, weight, weight)


func _push_up(weight: float) -> void:
	if weight <= 0.0:
		return
	var held := get_skeleton().get_bone_global_pose(_bones[&"scroll"]).origin
	_reach((ON_LEFT_ARM - held) * weight, Basis.IDENTITY, "Left")
	_reach(Vector3.DOWN * ON_RIGHT_ARM * weight)


func _put_stamp(at: Vector3, weight: float, down_weight: float) -> void:
	var skeleton := get_skeleton()
	var weapon := skeleton.get_bone_global_pose(_bones[&"weapon"])
	var way := (skeleton.global_transform.affine_inverse() * at - weapon * stamp.transform.origin) * Vector3(weight, down_weight, weight)
	var moved := _reach(way)
	var down := -(weapon.basis * stamp.transform.basis).z.normalized()
	var turn := Basis(Quaternion(down, down.slerp(Vector3.DOWN, weight).normalized()))
	var side := turn * weapon.basis * stamp.transform.basis.x
	turn = Basis(Vector3.UP, -wrapf(atan2(-side.z, side.x), -PI / 4.0, PI / 4.0) * weight) * turn
	var grip := weapon * stamp.transform.origin
	weapon.basis = turn * weapon.basis
	weapon.origin = grip + way - weapon.basis * stamp.transform.origin
	skeleton.set_bone_global_pose(_bones[&"weapon"], weapon)
	miss = (way - moved).length() * 2.0


func _desk() -> Transform3D:
	return (page.get_parent() as Node3D).global_transform


func _reach(by: Vector3, turn := Basis.IDENTITY, side := "Right") -> Vector3:
	var skeleton := get_skeleton()
	var arm := skeleton.get_bone_global_pose(_bones[StringName(side + "Arm")])
	var fore := skeleton.get_bone_global_pose(_bones[StringName(side + "ForeArm")])
	var hand := skeleton.get_bone_global_pose(_bones[StringName(side + "Hand")])
	var upper := arm.origin.distance_to(fore.origin)
	var lower := fore.origin.distance_to(hand.origin)
	var out := hand.origin + by - arm.origin
	var far := clampf(out.length(), absf(upper - lower) + 0.01, (upper + lower) * REACHES)
	out = out.normalized()
	var bend := fore.origin - arm.origin
	bend = (bend - out * bend.dot(out)).normalized()
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var elbow := arm.origin + out * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	var wrist := arm.origin + out * far
	var moved := wrist - hand.origin
	arm.basis = Basis(Quaternion((fore.origin - arm.origin).normalized(), (elbow - arm.origin).normalized())) * arm.basis
	fore.basis = Basis(Quaternion((hand.origin - fore.origin).normalized(), (wrist - elbow).normalized())) * fore.basis
	fore.origin = elbow
	hand.basis = turn * hand.basis
	hand.origin = wrist
	skeleton.set_bone_global_pose(_bones[StringName(side + "Arm")], arm)
	skeleton.set_bone_global_pose(_bones[StringName(side + "ForeArm")], fore)
	skeleton.set_bone_global_pose(_bones[StringName(side + "Hand")], hand)
	return moved


func _look_at_player(clip: StringName, at: float, delta: float) -> void:
	var wanted := 0.0
	var player := enma.get_player()
	if player != null and (clip == &"talk" or clip == &"write"):
		var to := enma.to_local(player.global_position)
		var most := deg_to_rad(TURNS)
		wanted = clampf(atan2(-to.x, -to.z), -most, most) * (1.0 if clip == &"talk" else _window(LOOKS_UP, at))
	_turned = lerpf(_turned, wanted, 1.0 - exp(-TURN_SPEED * 2.0 * delta))
	if absf(_turned) < 0.002:
		return
	var skeleton := get_skeleton()
	for part: Array in [[&"Neck", 0.4], [&"Head", 0.6]]:
		var pose := skeleton.get_bone_global_pose(_bones[part[0]])
		pose.basis = Basis(Vector3.UP, _turned * part[1]) * pose.basis
		skeleton.set_bone_global_pose(_bones[part[0]], pose)


func _window(span: Vector4, at: float) -> float:
	return smoothstep(span.x, span.y, at) * (1.0 - smoothstep(span.z, span.w, at))

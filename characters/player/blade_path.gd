## Where the weapon in the hero's hand will be during a swing, read from its clip
extends RefCounted

const HANDS: Array[Array] = [[&"lowerarm.r", ^"lowerarm_r"], [&"lowerarm.l", ^"lowerarm_l"]]
const ENDS := 70
const BETWEEN := 90
const GOLDEN := 2.39996
const FIST := 0.08

var _clip: Animation
var _skeleton: Skeleton3D
var _chains: Array[Array] = []
var _points: Array[PackedVector3Array] = []
var _grips: Array[Array] = []

static var _known: Dictionary[StringName, PackedVector3Array] = {}

func _init(player: Player) -> void:
	_clip = player.anim_player().get_animation(player._strike_clip(player.attack_step.anim))
	_skeleton = player.anim_player().get_node(player.anim_player().root_node).get_node(^"Armature/Skeleton3D")
	for side in 2:
		if player.attack_step.hand == ("left" if side == 0 else "right"):
			continue
		var model: Node3D = player.equipment.weapon_model(side == 1)
		var chain: Array = []
		var bone := _skeleton.find_bone(HANDS[side][0])
		while bone >= 0:
			var path := "Armature/Skeleton3D:" + _skeleton.get_bone_name(bone)
			chain.append([bone, _clip.find_track(path, Animation.TYPE_POSITION_3D), _clip.find_track(path, Animation.TYPE_ROTATION_3D)])
			bone = _skeleton.get_bone_parent(bone)
		_chains.append(chain)
		var gear: EquipmentComponent = player.equipment
		var grip: Node3D = gear.right_hand if side == 0 else gear.left_hand
		if model != null:
			grip = gear.weapon_grip if side == 0 else gear.left_weapon_grip
		var path := "Armature/Skeleton3D/%s/%s" % [grip.get_parent().name, grip.name]
		_grips.append([grip.transform, _clip.find_track(path, Animation.TYPE_POSITION_3D), _clip.find_track(path, Animation.TYPE_ROTATION_3D), model.transform if model != null else Transform3D.IDENTITY])
		_points.append(_points_of(model, player._weapon().id))

static func _points_of(model: Node3D, id: StringName) -> PackedVector3Array:
	if model == null:
		return [Vector3.ZERO, Vector3.UP * FIST, Vector3.DOWN * FIST, Vector3.LEFT * FIST, Vector3.RIGHT * FIST, Vector3.FORWARD * FIST, Vector3.BACK * FIST]
	if _known.has(id):
		return _known[id]
	var all: PackedVector3Array = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var to := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node != model:
			to = node.transform * to
			node = node.get_parent_node_3d()
		for surface in mesh.mesh.get_surface_count():
			all.append_array(to * (mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var some: PackedVector3Array = []
	var ends := {}
	for turn in ENDS:
		var high := 1.0 - 2.0 * (turn + 0.5) / ENDS
		var way := Vector3(sqrt(1.0 - high * high), high, 0.0).rotated(Vector3.UP, GOLDEN * turn)
		var best := 0
		for i in all.size():
			if all[i].dot(way) > all[best].dot(way):
				best = i
		ends[best] = true
	for i: int in ends:
		some.append(all[i])
	var step := maxi(all.size() / BETWEEN, 1)
	for i in range(0, all.size(), step):
		some.append(all[i])
	_known[id] = some
	return some

## Every point of the weapon in the world, so many seconds into the swing
func at(seconds: float) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for i in _chains.size():
		var pose := Transform3D.IDENTITY
		for link: Array in _chains[i]:
			var bone: int = link[0]
			var here := _skeleton.get_bone_pose_position(bone) if link[1] < 0 else _clip.position_track_interpolate(link[1], seconds)
			var turn := _skeleton.get_bone_pose_rotation(bone) if link[2] < 0 else _clip.rotation_track_interpolate(link[2], seconds)
			pose = Transform3D(Basis(turn), here) * pose
		var grip: Transform3D = _grips[i][0]
		if _grips[i][1] >= 0:
			grip.origin = _clip.position_track_interpolate(_grips[i][1], seconds)
		if _grips[i][2] >= 0:
			grip.basis = Basis(_clip.rotation_track_interpolate(_grips[i][2], seconds))
		found.append_array(_skeleton.global_transform * pose * grip * _grips[i][3] * _points[i])
	return found

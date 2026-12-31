extends GutTest

const MODEL := preload("res://characters/enemies/akaname/akaname.glb")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const MOVES := preload("res://characters/enemies/akaname/akaname_moves.res")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.glb")
const GIANT_SIZE := 2.2
const NOT_PLAYED: Array[StringName] = [&"roll_start", &"roll", &"roll_end"]
const OUT_OF_THE_FLOOR := 3.0
const JAW_FLOOR: Array[Vector2] = [Vector2(0.41, 0.952), Vector2(0.49, 0.934), Vector2(0.575, 0.92), Vector2(0.642, 0.921), Vector2(0.676, 0.93)]
const JAW_UNDER: Array[Vector2] = [Vector2(0.41, 0.905), Vector2(0.49, 0.895), Vector2(0.575, 0.887), Vector2(0.642, 0.893), Vector2(0.676, 0.922)]
const ROOF: Array[Vector2] = [Vector2(0.405, 1.028), Vector2(0.49, 1.036), Vector2(0.575, 1.014), Vector2(0.645, 0.992), Vector2(0.685, 0.984)]
const SNOUT: Array[Vector2] = [Vector2(0.405, 1.16), Vector2(0.49, 1.139), Vector2(0.575, 1.092), Vector2(0.645, 1.046), Vector2(0.685, 1.013)]
const LIP := 0.675
const HALF_WIDTH := 0.09
const FRAME := 1.0 / 30.0
const SHARPEST := 110.0
const JERK := 0.25
const PARTS: Dictionary[String, float] = {
	"spine>chest": 0.09, "chest>neck": 0.07, "neck>head": 0.05,
	"upperarm>lowerarm": 0.028, "lowerarm>hand": 0.02, "hand>finger1": 0.02, "finger1>finger2": 0.012,
	"upperleg>lowerleg": 0.04, "lowerleg>foot": 0.025, "foot>toe": 0.015,
}

var _skeleton: Skeleton3D
var _size := 1.0
var _faults: PackedStringArray = []


func _bone(title: String) -> Transform3D:
	return _small(_skeleton.get_bone_global_pose(_skeleton.find_bone(title)))


func _small(pose: Transform3D) -> Transform3D:
	return Transform3D(pose.basis, pose.origin / _size)


func _in_rest_of(title: String, point: Vector3) -> Vector3:
	return _small(_skeleton.get_bone_global_rest(_skeleton.find_bone(title))) * (_bone(title).affine_inverse() * point)


func _joints() -> PackedVector3Array:
	var found: PackedVector3Array = []
	for i in range(1, 13):
		found.append(_bone("tongue%02d" % i).origin)
	found.append(_bone("tongue12") * Vector3(0.0, 0.1, 0.0))
	return found


func _height(line: Array[Vector2], z: float) -> float:
	for i in line.size() - 1:
		if z <= line[i + 1].x:
			return remap(z, line[i].x, line[i + 1].x, line[i].y, line[i + 1].y)
	return line[-1].y


func _inside(point: Vector3, low: Array[Vector2], high: Array[Vector2]) -> bool:
	return absf(point.x) < HALF_WIDTH and point.z > low[0].x + 0.03 and point.z < low[-1].x and point.y > _height(low, point.z) and point.y < _height(high, point.z)


func _check(at: String, lifted: float = 0.0) -> void:
	var points := _joints()
	var root := _in_rest_of("jaw", points[0])
	if root.distance_to(Vector3(0.0, 0.973, 0.455)) > 0.03:
		_faults.append("%s: root not on the floor of the mouth" % at)
	var out := false
	for i in points.size() - 1:
		for part in 4:
			var point := points[i].lerp(points[i + 1], part / 4.0)
			if _inside(_in_rest_of("jaw", point), JAW_UNDER, JAW_FLOOR):
				_faults.append("%s: through the jaw at joint %d" % [at, i + 1])
			if _inside(_in_rest_of("head", point), ROOF, SNOUT):
				_faults.append("%s: through the head at joint %d" % [at, i + 1])
			for pair in PARTS:
				for side in ["", ".l", ".r"]:
					var ends := pair.split(">")
					if _skeleton.find_bone(ends[0] + side) < 0 or _skeleton.find_bone(ends[1] + side) < 0:
						continue
					var near := Geometry3D.get_closest_point_to_segment(point, _bone(ends[0] + side).origin, _bone(ends[1] + side).origin)
					if near.distance_to(point) < PARTS[pair] and i > 1:
						_faults.append("%s: through %s%s at joint %d" % [at, ends[0], side, i + 1])
		var from := _in_rest_of("jaw", points[i])
		var to := _in_rest_of("jaw", points[i + 1])
		if not out and to.z >= LIP:
			out = true
			var over := from.lerp(to, (LIP - from.z) / (to.z - from.z))
			if absf(over.x) > 0.045 or over.y < 0.95 or over.y > 1.0 + lifted:
				_faults.append("%s: does not leave over the lower lip (%.3f)" % [at, over.y])
		if i > 0 and rad_to_deg((points[i] - points[i - 1]).angle_to(points[i + 1] - points[i])) > SHARPEST:
			_faults.append("%s: folded at joint %d" % [at, i + 1])


func before_each() -> void:
	_size = 1.0


func test_the_tongue_never_goes_through_the_akaname() -> void:
	assert_eq(_check_clips(MODEL), 14)


func test_the_tongue_never_goes_through_the_akaname_in_his_newer_moves() -> void:
	assert_eq(_check_clips(MODEL, MOVES), 8)


func test_the_tongue_never_goes_through_the_giant() -> void:
	_size = GIANT_SIZE
	assert_eq(_check_clips(GIANT), 23)


func test_the_giant_strikes_where_it_did(case: Array = use_parameters([[&"tongue_whip", 34, Vector3(0.07, 0.23, 3.99)], [&"tongue_whip_double", 22, Vector3(0.56, 0.24, 3.95)], [&"tongue_whip_double", 41, Vector3(-0.55, 0.24, 3.95)], [&"tongue_sweep", 34, Vector3(-2.13, 0.20, -0.21)], [&"tongue_sweep", 38, Vector3(-1.43, 0.20, 2.13)], [&"tongue_sweep", 43, Vector3(2.15, 0.20, 1.01)]])) -> void:
	_size = GIANT_SIZE
	var model: Node3D = GIANT.instantiate()
	add_child_autofree(model)
	_skeleton = model.find_children("*", "Skeleton3D")[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer")[0]
	player.play(case[0], 0.0, 0.0)
	player.seek(int(case[1]) * FRAME, true)
	assert_lt(_bone("tongue12").origin.distance_to(case[2]), 0.12)


func _check_clips(scene: PackedScene, others: AnimationLibrary = null) -> int:
	var model: Node3D = scene.instantiate()
	add_child_autofree(model)
	_skeleton = model.find_children("*", "Skeleton3D")[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer")[0]
	var clips := 0
	if others != null:
		player.remove_animation_library(&"")
		player.add_animation_library(&"", others)
	for clip in player.get_animation_list():
		if clip == &"RESET" or clip in NOT_PLAYED:
			continue
		clips += 1
		_faults.clear()
		var last: Array[PackedVector3Array] = []
		var jerk := 0.0
		for frame in roundi(player.get_animation(clip).length / FRAME) + 1:
			player.play(clip, 0.0, 0.0)
			player.seek(minf(frame * FRAME, player.get_animation(clip).length - 0.0001), true)
			if clip != &"entrance" or frame * FRAME >= OUT_OF_THE_FLOOR:
				_check("%s frame %d" % [clip, frame])
			last.append(_joints())
			if last.size() > 2 and player.get_animation(clip).loop_mode != Animation.LOOP_NONE:
				for i in last[0].size():
					jerk = maxf(jerk, (last[-1][i] - 2.0 * last[-2][i] + last[-3][i]).length())
		assert_eq(_faults.size(), 0, "%s: %d faults, first: %s" % [clip, _faults.size(), _faults[0] if not _faults.is_empty() else ""])
		assert_lt(jerk, JERK, "%s moves without a jump" % clip)
	return clips


func test_the_whip_still_reaches_four_metres() -> void:
	var model: Node3D = MODEL.instantiate()
	add_child_autofree(model)
	_skeleton = model.find_children("*", "Skeleton3D")[0]
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer")[0]
	player.play(&"tongue_whip", 0.0, 0.0)
	player.seek(0.9, true)
	assert_almost_eq(_bone("tongue12").origin.z, 3.86, 0.12)


func test_it_stays_clean_on_a_slope(case: Array = use_parameters([[10.0, &"idle", 2.5], [10.0, &"stun", 0.9], [10.0, &"lick", 0.4], [10.0, &"tongue_whip", 1.3], [-10.0, &"tongue_whip", 1.3], [-10.0, &"stun", 0.9]])) -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2, 6)
	add_child_autofree(camera)
	camera.make_current()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60, 1, 60)
	body.add_child(shape)
	body.basis = Basis(Vector3.RIGHT, deg_to_rad(case[0]))
	body.position = body.basis * Vector3(0, -0.5, 0)
	add_child_autofree(body)
	var enemy: Enemy = AKANAME.instantiate()
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var ground: SkeletonModifier3D = enemy.find_children("TongueGround", "SkeletonModifier3D")[0]
	_skeleton = ground.get_skeleton()
	await wait_physics_frames(3)
	enemy.anim_player.play(case[1], 0.0, 0.0)
	enemy.anim_player.seek(case[2], true)
	await wait_process_frames(20)
	ground.modification_processed.connect(func() -> void:
		_faults.clear()
		_check(String(case[1]), 0.05))
	await wait_process_frames(3)
	assert_eq(_faults.size(), 0, ", ".join(_faults.slice(0, 3)))

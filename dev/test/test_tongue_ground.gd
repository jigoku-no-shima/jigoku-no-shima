extends GutTest

const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const PLAYER := preload("res://characters/player/character_1.tscn")
const WHIP := preload("res://characters/enemies/akaname/akaname_whip.tres")

var _root: Node3D
var _skeleton: Skeleton3D
var _tilt := 0.0
var _seen: PackedVector3Array = []


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2, 6)
	_root.add_child(camera)
	camera.make_current()


func _put(scene: PackedScene, tilt: float) -> Enemy:
	_tilt = tan(deg_to_rad(tilt))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60, 1, 60)
	body.add_child(shape)
	body.basis = Basis(Vector3.RIGHT, deg_to_rad(tilt))
	body.position = body.basis * Vector3(0, -0.5, 0)
	_root.add_child(body)
	var enemy: Enemy = scene.instantiate()
	_root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	var ground: SkeletonModifier3D = enemy.find_children("TongueGround", "SkeletonModifier3D")[0]
	_skeleton = ground.get_skeleton()
	ground.modification_processed.connect(func() -> void: _seen = _joints())
	await wait_physics_frames(3)
	return enemy


func _joints() -> PackedVector3Array:
	var found: PackedVector3Array = []
	for i in range(1, 13):
		found.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("tongue%02d" % i)).origin)
	return found


func _hold(enemy: Enemy, clip: StringName, at: float) -> void:
	enemy.anim_player.play(clip, 0.0, 0.0)
	enemy.anim_player.seek(at, true)
	await wait_process_frames(20)


func _gap(points: PackedVector3Array) -> float:
	var lowest := INF
	for point in points:
		lowest = minf(lowest, point.y + point.z * _tilt)
	return lowest


func _length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


func test_the_tongue_lies_on_a_slope(clip: Array = use_parameters([[&"stun", 0.9], [&"lick", 0.55], [&"tongue_whip", 1.3]])) -> void:
	var enemy := await _put(AKANAME, 10.0)
	await _hold(enemy, clip[0], clip[1])
	assert_lt(_gap(_joints()), -0.05, "the clip alone goes under")
	assert_gt(_gap(_seen), 0.0, "the drawn tongue stays above")
	assert_almost_eq(_length(_seen), _length(_joints()), 0.02, "neither stretched nor squashed")


func test_the_strike_is_drawn_where_it_hits(tilt: float = use_parameters([0.0, 6.0, -10.0])) -> void:
	var enemy := await _put(AKANAME, tilt)
	await _hold(enemy, &"tongue_whip", 0.9)
	var hits := _joints()
	for i in hits.size():
		assert_lt(_seen[i].distance_to(hits[i]), 0.02)


func test_the_giant_tongue_stays_on_the_floor_but_not_on_its_tub() -> void:
	var enemy := await _put(GIANT, 10.0)
	assert_gt(_gap(_seen), 0.05, "asleep in his tub, not under the floor")
	enemy.set(&"_risen", true)
	await _hold(enemy, &"stun", 0.9)
	assert_lt(_gap(_joints()), -0.05)
	assert_gt(_gap(_seen), 0.0)


func test_the_whip_hits_uphill_where_it_is_drawn(case: Array = use_parameters([[0.0, true, 1], [0.0, false, 1], [12.0, true, 1], [12.0, false, 0]])) -> void:
	var enemy := await _put(AKANAME, case[0]) as Prowler
	if not case[1]:
		enemy.tongue.ground = null
	var player: Player = PLAYER.instantiate()
	player.position = Vector3(0, 3.7 * _tilt + 0.02, -3.7)
	_root.add_child(player)
	(_root.get_child(0) as Camera3D).make_current()
	player.set_physics_process(false)
	var hits: Array[float] = []
	player.hurtbox.hit_received.connect(func(damage: float) -> void: hits.append(damage))
	await wait_physics_frames(3)
	enemy.aim_lead = 0.0
	enemy.use_attack(WHIP)
	enemy.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.state_machine.change_state(&"Attack")
	await wait_physics_frames(int(WHIP.hit_end * 60.0) + 5)
	assert_eq(hits.size(), case[2])

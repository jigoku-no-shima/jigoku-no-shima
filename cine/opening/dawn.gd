extends Node3D

const ClipPose := preload("res://levels/map/secrets/clip_pose.gd")
const LOOSENS := 0.45

const WAKES := 32.0
const SETTLED := 40.0
const GLIDE_FROM := 34.2
const START_TURN := -2.28
const START_REACH := 2.0
const START_RISE := 0.17
const START_LENS := 40.0
const LIFT := 1.5
const IN_SAND := 0.065
const PRESSED := 0.012
const HAND_LIGHTER := 0.007
const CLEAR_OF_FACE: Dictionary[String, float] = {"l": 1.9, "r": 0.0}
const HANDS_PUSH: Dictionary[String, Vector2] = {"l": Vector2(-0.17, -0.21), "r": Vector2(0.174, -0.226)}
const HANDS_LEAVE := 36.8
const JUMP := 0.5
const FINGERS_AHEAD := 0.5
const MOST_BEND := deg_to_rad(85.0)
const MOST_ROLL := deg_to_rad(75.0)
const ELBOW_OUT := Vector3(0.75, 0.15, -0.65)
const FINGERS_OUT := 0.4
const ARM_LENGTH := 0.3
const LAIN_UNTIL := 34.15
const CARRIES_AT := 35.0
const PUSHES_AT := 35.6
const SOLVES := 7
const SETTLES := 0.8
const OTHER_WAY := deg_to_rad(80.0)
const HAND_MIDDLE := Vector3(0.0, 0.19, 0.0)
const HAND: Array[Vector3] = [Vector3(-0.008, 0.007, -0.017), Vector3(-0.012, 0.007, 0.014), Vector3(0.019, 0.007, -0.004), Vector3(0.016, 0.028, -0.032), Vector3(0.013, 0.098, 0.035), Vector3(0.015, 0.110, 0.007), Vector3(0.004, 0.109, 0.009), Vector3(0.003, 0.087, -0.032), Vector3(0.012, 0.088, -0.034), Vector3(0.005, 0.016, 0.042), Vector3(-0.011, 0.020, 0.043), Vector3(-0.011, 0.056, 0.049)]
const ELBOW: Array[Vector3] = [Vector3(-0.025, 0.05, 0.0), Vector3(0.025, 0.05, 0.0), Vector3(0.0, 0.05, -0.028), Vector3(0.0, 0.05, 0.025)]
const ANKLE: Array[Vector3] = [Vector3(-0.017, 0.12, 0.0), Vector3(0.017, 0.12, 0.0), Vector3(0.0, 0.12, -0.011), Vector3(0.0, 0.12, 0.02)]
const FOOT: Array[Vector3] = [Vector3(-0.017, 0.07, -0.008), Vector3(0.017, 0.07, -0.008), Vector3(-0.017, 0.07, 0.008), Vector3(0.017, 0.07, 0.008), Vector3(-0.017, 0.085, 0.0), Vector3(0.017, 0.085, 0.0), Vector3(-0.02, 0.02, -0.032), Vector3(0.02, 0.02, -0.032), Vector3(-0.02, 0.02, 0.008), Vector3(0.02, 0.02, 0.008), Vector3(-0.017, 0.0, -0.046), Vector3(0.017, 0.0, -0.046)]
const FEET_LEAVE: Dictionary[String, float] = {"l": 36.2, "r": 37.9}
const EYES_OPEN := Vector2(32.6, 33.4)
const BLINKS: Array[float] = [33.6, 33.92, 36.9]
const BLINK_TIME := 0.2
const NEAR := 60.0
const WASH := Vector2(11.0, 9.0)
const WASH_CELL := 0.25
const DAWN_SUN := Vector3(0.62, 0.2, 1.0)
const DAWN_LIGHT := Color(1.0, 0.72, 0.46)
const DAWN_SUN_ENERGY := 1.7
const DAWN_ENERGY := 0.72
const DAWN_CLOCK := 612.0 / 720.0
const DAWN_FILL := {
	&"fill_top": Color(0.17, 0.26, 0.5),
	&"fill_low": Color(0.82, 0.58, 0.48),
	&"fill_ground": Color(0.6, 0.48, 0.58),
}

@export var clips: AnimationLibrary
@export var wash: ShaderMaterial

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _shore: MeshInstance3D = $Wash

var _player: Player
var _skeleton: Skeleton3D
var _ground: Object
var _moves: AnimationPlayer
var _hands: Node
var _face: Node
var _shown := 0.0
var _lain: Dictionary = {}
var _pushed: Dictionary = {}
var _day_night: Node3D
var _world: WorldEnvironment
var _rest_air: Environment
var _air: Environment
var _sky: ShaderMaterial
var _rest_fill: Dictionary[StringName, Vector3] = {}
var _rest_clock := 0.0
var _rest_energy := 1.0
var _rest_sun := 1.0
var _modes: Dictionary[Node, ProcessMode] = {}
var _rest_height := 0.0
var _home := Vector3.ZERO
var _goal := Transform3D.IDENTITY
var _goal_shift := 0.0
var _goal_lens := 75.0
var _running := false
var _loose := false
var _loose_from := 0.0
var _last_pose: ClipPose


func begin(player: Player) -> void:
	_player = player
	_skeleton = _player.get_node(^"Armature/Skeleton3D")
	var terrain := _player.get_parent().get_node_or_null(^"Terrain3D")
	if terrain != null:
		_ground = terrain.get(&"data")
	_player.move_and_collide(Vector3.DOWN * 4.0)
	_home = _player.global_position
	_player.camera.position = Vector3(0.0, 0.0, _player.spring_arm.spring_length)
	_player.settle_camera()
	_goal = _player.camera.global_transform
	_goal_shift = _player.camera.h_offset
	_goal_lens = _player.camera.fov


func enter() -> void:
	if _running:
		return
	_running = true
	_player.anim_tree.active = false
	_rest_height = _player.armature.position.y
	_moves = _player.get_node(^"AnimationPlayer")
	_moves.add_animation_library(&"cine", clips)
	_moves.play(&"cine/wake")
	_moves.speed_scale = 0.0
	_moves.pause()
	_hands = _skeleton.get_node(^"Hands")
	_face = _skeleton.get_node(^"LeafHair")
	_shown = 0.0
	_lain.clear()
	_camera.far = _player.camera.far
	_camera.current = true
	_wake_scene()
	_take_sky()


func seek(t: float) -> void:
	if _lain.is_empty() and _ground != null:
		_remember_arms()
	_moves.seek(clampf(t - WAKES, 0.0, 8.0), true)
	_hands.doing = &"rest" if t < HANDS_LEAVE else &""
	if absf(t - _shown) > JUMP:
		_hands.settle()
	_shown = t
	_player.armature.position.y = _rest_height - IN_SAND * (1.0 - smoothstep(34.2, 35.3, t))
	if _ground != null and t < SETTLED - 1.0:
		var held := 1.0 - smoothstep(36.3, 36.85, t)
		for side: String in FEET_LEAVE:
			_rest_arm(side, 1.0 if t < PUSHES_AT else 0.0, smoothstep(34.15, 34.95, t) * held, t)
			var stay := 1.0 - 0.45 * smoothstep(36.7, 37.0, t)
			_rest_foot(side, smoothstep(34.2, 34.8, t) * stay * (1.0 - smoothstep(FEET_LEAVE[side], FEET_LEAVE[side] + 0.3, t)))
	_face.shut = _shut(t)
	_show_camera(t)
	_show_sky(t)
	_show_wash(t)


func _remember_arms() -> void:
	for side: String in FEET_LEAVE:
		_moves.seek(LAIN_UNTIL - WAKES, true)
		_player.armature.position.y = _rest_height - IN_SAND
		_rest_arm(side, 1.0, 0.0, LAIN_UNTIL)
		_lain[side] = _turns(side)
		_moves.seek(CARRIES_AT - WAKES, true)
		_push_arm(side)
		_pushed[side] = _turns(side)


func _shut(t: float) -> float:
	var shut := 1.0 - smoothstep(EYES_OPEN.x, EYES_OPEN.y, t)
	for blink in BLINKS:
		shut = maxf(shut, sin(clampf((t - blink) / BLINK_TIME, 0.0, 1.0) * PI))
	return shut


func leave() -> void:
	_shore.hide()
	_sun.hide()
	if not _running:
		return
	_running = false
	if not _loose:
		_free_hero()
	_loose = false
	if is_instance_valid(_last_pose):
		_last_pose.queue_free()
	_player.camera.current = true
	for node in _modes:
		if is_instance_valid(node):
			node.process_mode = _modes[node]
	_modes.clear()
	if _world != null:
		_world.environment = _rest_air
		_day_night.sky_anchor.show()
		_day_night.sun_light.light_energy = _rest_sun


func let_go() -> void:
	_free_hero()
	_loose = true
	_loose_from = _shown
	_last_pose = ClipPose.new()
	_last_pose.clip = clips.get_animation(&"wake")
	_last_pose.time = _shown - WAKES
	_skeleton.add_child(_last_pose)
	_skeleton.move_child(_last_pose, 0)


func follow_hero(t: float) -> void:
	if is_instance_valid(_last_pose):
		_last_pose.time = minf(t - WAKES, 8.0)
		_last_pose.influence = 1.0 - smoothstep(0.0, LOOSENS, t - _loose_from)
		if _last_pose.influence <= 0.0:
			_last_pose.queue_free()
	_show_camera(t)
	var over := smoothstep(_loose_from, SETTLED, t)
	_camera.global_transform = _camera.global_transform.interpolate_with(_player.camera.global_transform, over)
	_camera.h_offset = lerpf(_camera.h_offset, _player.camera.h_offset, over)
	_camera.fov = lerpf(_camera.fov, _player.camera.fov, over)
	_camera.current = true
	_show_sky(t)
	_show_wash(t)


func _free_hero() -> void:
	_hands.doing = &""
	_face.shut = 0.0
	_moves.stop(true)
	_moves.remove_animation_library(&"cine")
	_moves.speed_scale = 1.0
	_player.armature.position.y = _rest_height
	_player.anim_tree.active = true
	_player.moves.leave_film()


func _bone(bone: String) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))


func _turn(bone: String, turn: Quaternion) -> void:
	var pose := _bone(bone)
	pose.basis = Basis(turn) * pose.basis
	_skeleton.set_bone_global_pose(_skeleton.find_bone(bone), _skeleton.global_transform.affine_inverse() * pose)


func _above_sand(bone: String, points: Array[Vector3]) -> float:
	var pose := _bone(bone)
	var lowest := INF
	for point in points:
		var spot := pose * point
		lowest = minf(lowest, spot.y - float(_ground.get_surface_height(spot)))
	return lowest + PRESSED


func _rest_arm(side: String, lying: float, pushing: float, t: float) -> void:
	var from: Array = _lain.get(side, []) if t > LAIN_UNTIL and t < PUSHES_AT else []
	if from.is_empty():
		_turn("lowerarm." + side, Quaternion(Vector3.UP, CLEAR_OF_FACE[side] * lying))
		_solve_arm(side, _bone("lowerarm." + side) * HAND_MIDDLE, Vector3.ZERO, lying)
		from = _turns(side)
	if pushing <= 0.0:
		return
	_push_arm(side)
	var to := _turns(side)
	var bones := _arm(side)
	var down := smoothstep(34.68, 34.95, t)
	for i in 3:
		var there: Quaternion = _pushed[side][i]
		_skeleton.set_bone_pose_rotation(bones[i], _rest_turn(bones[i]) * _like(from[i], there).slerpni(there.slerp(to[i], down), pushing))
	for i in 4:
		_lift_arm("upperarm." + side, minf(_above_sand("hand." + side, _hand_points(_back(side))) - HAND_LIGHTER, _above_sand("lowerarm." + side, ELBOW)))


func _push_arm(side: String) -> void:
	for bone in _arm(side):
		_skeleton.set_bone_pose_rotation(bone, _rest_turn(bone))
	var out := _skeleton.global_basis.orthonormalized() * (ELBOW_OUT * Vector3(-_back(side), 1.0, 1.0))
	_solve_arm(side, _home + Vector3(HANDS_PUSH[side].x, 0.0, HANDS_PUSH[side].y), out, 1.0)


func _arm(side: String) -> Array[int]:
	return [_skeleton.find_bone("upperarm." + side), _skeleton.find_bone("lowerarm." + side), _skeleton.find_bone("hand." + side)]


func _back(side: String) -> float:
	return 1.0 if side == "r" else -1.0


func _rest_turn(bone: int) -> Quaternion:
	return _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()


func _turns(side: String) -> Array:
	return _arm(side).map(func(bone: int) -> Quaternion: return (_rest_turn(bone).inverse() * _skeleton.get_bone_pose_rotation(bone)).normalized())


func _like(turn: Quaternion, other: Quaternion) -> Quaternion:
	return turn if turn.dot(other) >= 0.0 else -turn


func _hand_points(back: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for point in HAND:
		points.append(point * Vector3(back, 1.0, 1.0))
	return points


func _solve_arm(side: String, place: Vector3, out: Vector3, down: float) -> void:
	var upper := "upperarm." + side
	var lower := "lowerarm." + side
	var back := _back(side)
	var pushes := out != Vector3.ZERO
	var high := float(_ground.get_surface_height(place)) if pushes else place.y
	_roll_hand(upper, lower, _bone(lower).basis.y.normalized(), back, down, pushes)
	_lay_palm("hand." + side, back, down, pushes)
	for i in SOLVES:
		var gap := _above_sand("hand." + side, _hand_points(back)) - HAND_LIGHTER
		if i > 0:
			high += lerpf(maxf(0.0, -gap), -gap, down) * SETTLES
		var elbow_up := maxf(0.0, -_above_sand(lower, ELBOW))
		var shoulder := _bone(upper).origin
		var elbow := _bone(lower).origin
		var hand := _bone(lower) * HAND_MIDDLE
		var goal := Vector3(place.x, high, place.z)
		var a := shoulder.distance_to(elbow)
		var b := elbow.distance_to(hand)
		var way := shoulder.direction_to(goal)
		var far := clampf(shoulder.distance_to(goal), absf(a - b) + 0.001, a + b - 0.001)
		var along := (a * a - b * b + far * far) / (2.0 * far)
		var side_way := (out if pushes else elbow + Vector3.UP * elbow_up - shoulder).slide(way).normalized()
		var bent := shoulder + way * along + side_way * sqrt(maxf(0.0, a * a - along * along))
		_turn(upper, Quaternion(shoulder.direction_to(elbow), shoulder.direction_to(bent)))
		_roll_hand(upper, lower, bent.direction_to(shoulder + way * far), back, down, pushes)
		_lay_palm("hand." + side, back, down, pushes)


func _lift_arm(bone: String, gap: float) -> void:
	var way := _bone(bone).basis.y.normalized()
	if gap < 0.0:
		_turn(bone, Quaternion(way.cross(Vector3.UP).normalized(), minf(-gap / ARM_LENGTH, 0.2)))


## Points the forearm that way and turns it toward palm down, never further than an elbow allows
func _roll_hand(upper: String, bone: String, way: Vector3, back: float, down: float, pushes: bool) -> void:
	var straight := (_bone(upper).basis * _skeleton.get_bone_rest(_skeleton.find_bone(bone)).basis).orthonormalized()
	var own := Basis(Quaternion(straight.y, way)) * straight
	var across := (Vector3.UP + _skeleton.global_basis.z.normalized() * FINGERS_AHEAD).slide(way).normalized() * back
	var roll := atan2(way.dot(own.x.cross(across)), own.x.dot(across))
	var middle := OTHER_WAY * (-back if pushes else back)
	roll = wrapf(roll, middle - PI, middle + PI)
	var pose := _bone(bone)
	pose.basis = Basis(way, clampf(roll, -MOST_ROLL, MOST_ROLL) * smoothstep(0.0, 0.7, down)) * own
	_skeleton.set_bone_global_pose(_skeleton.find_bone(bone), _skeleton.global_transform.affine_inverse() * pose)


## Bends the wrist until the palm lies flat, fingers ahead when he pushes himself up
func _lay_palm(bone: String, back: float, down: float, pushes: bool) -> void:
	var hand := _skeleton.find_bone(bone)
	var fore := (_skeleton.global_basis * _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(hand)).basis).orthonormalized()
	var fingers := _skeleton.global_basis.orthonormalized() * Vector3(-back * FINGERS_OUT, 0.0, 1.0) if pushes else fore.y
	var along := fingers.slide(Vector3.UP).normalized()
	var flat := Basis(Vector3.UP * back, along, (Vector3.UP * back).cross(along))
	var rest := _skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
	var bend := rest.inverse() * (fore.inverse() * flat).get_rotation_quaternion()
	bend = Quaternion.IDENTITY.slerp(bend, minf(1.0, MOST_BEND / maxf(bend.get_angle(), 0.001)) * smoothstep(0.0, 0.7, down))
	_skeleton.set_bone_pose_rotation(hand, rest * bend)


func _rest_foot(side: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var shin := "lowerleg." + side
	var foot := "foot." + side
	var bones: Array[int] = [_skeleton.find_bone(shin), _skeleton.find_bone(foot)]
	var before := bones.map(_skeleton.get_bone_pose_rotation)
	for i in 4:
		_lower(shin, minf(_above_sand(shin, ANKLE), _above_sand(foot, FOOT)), 0.136)
	for i in 4:
		_lower(foot, _above_sand(foot, FOOT), 0.07)
	for i in 2:
		_skeleton.set_bone_pose_rotation(bones[i], (before[i] as Quaternion).slerp(_skeleton.get_bone_pose_rotation(bones[i]), amount))


func _lower(bone: String, gap: float, length: float) -> void:
	var way := _bone(bone).basis.y.normalized()
	var flat := Vector2(way.x, way.z).length()
	if gap > 0.0005 and flat > 0.1:
		_turn(bone, Quaternion(way.cross(Vector3.DOWN).normalized(), minf(gap / (length * flat), 0.3)))


func _wake(node: Node) -> void:
	_modes[node] = node.process_mode
	node.process_mode = PROCESS_MODE_ALWAYS


func _wake_scene() -> void:
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc != null and npc.global_position.distance_to(_home) < NEAR:
			for mixer in npc.find_children("*", "AnimationMixer", true, false):
				_wake(mixer)
	var terrain := _player.get_parent().get_node_or_null(^"Terrain3D")
	if terrain != null:
		_wake(terrain)


func _take_sky() -> void:
	_day_night = _player.get_node_or_null(^"../DayNight") as Node3D
	if _day_night == null:
		return
	_day_night.sky_anchor.hide()
	_rest_sun = _day_night.sun_light.light_energy
	_world = _day_night.get_node(^"WorldEnvironment") as WorldEnvironment
	_rest_air = _world.environment
	_air = _rest_air.duplicate()
	_air.sky = _rest_air.sky.duplicate()
	_sky = _rest_air.sky.sky_material.duplicate()
	_air.sky.sky_material = _sky
	_rest_clock = _day_night.clock()
	_rest_energy = _air.background_energy_multiplier
	for part: StringName in DAWN_FILL:
		_rest_fill[part] = _sky.get_shader_parameter(part)
	_world.environment = _air
	_sun.light_color = DAWN_LIGHT
	_sun.global_basis = Basis.looking_at(-DAWN_SUN.normalized())


func _show_camera(t: float) -> void:
	var u := clampf((t - GLIDE_FROM) / (SETTLED - GLIDE_FROM), 0.0, 1.0)
	var glide := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var drift := smoothstep(30.0, GLIDE_FROM + 1.0, t)
	var turn := lerpf(START_TURN + drift * 0.1, 0.0, glide)
	var end_reach := Vector2(_goal.origin.x - _home.x, _goal.origin.z - _home.z).length()
	var reach := lerpf(START_REACH - drift * 0.12, end_reach, glide)
	var high := pow(sin(PI * smoothstep(0.1, 1.0, u)), 2.0)
	var rise := lerpf(START_RISE + drift * 0.03, _goal.origin.y - _home.y, glide) + LIFT * high
	var spot := _home + Vector3(sin(turn) * reach, rise, cos(turn) * reach)
	var chest := Vector3(0.0, lerpf(0.2, 0.62, smoothstep(34.0, 38.8, t)), lerpf(-0.12, 0.0, glide)) + Vector3(0.0, remap(_goal_lens, 60.0, 100.0, 0.34, 0.72), -1.2) * high
	var watching := Basis.looking_at(_home + chest - spot)
	var settle := smoothstep(0.55, 1.0, u)
	var turned := Basis(watching.get_rotation_quaternion().slerp(_goal.basis.get_rotation_quaternion(), settle))
	_camera.global_transform = _goal if u >= 1.0 else Transform3D(turned, spot)
	_camera.h_offset = _goal_shift * settle
	_camera.fov = lerpf(START_LENS, _goal_lens, glide)


func _show_sky(t: float) -> void:
	if _world == null:
		return
	var day := smoothstep(33.6, SETTLED - 0.1, t)
	var energy := lerpf(DAWN_ENERGY, _rest_energy, day)
	_day_night.paint(_sky, lerpf(DAWN_CLOCK, _rest_clock + 1.0, day), energy)
	var sun: Vector3 = _sky.get_shader_parameter(&"sun_way")
	_sky.set_shader_parameter(&"sun_way", DAWN_SUN.normalized().slerp(sun, day))
	for part: StringName in DAWN_FILL:
		_sky.set_shader_parameter(part, _day_night.linear(DAWN_FILL[part]).lerp(_rest_fill[part], day))
	_air.background_energy_multiplier = energy
	_air.ambient_light_energy = energy
	_day_night.sun_light.light_energy = _rest_sun * day
	_sun.light_energy = DAWN_SUN_ENERGY * (1.0 - day)
	_sun.visible = day < 1.0


func lay_wash() -> void:
	var terrain := _player.get_parent().get_node_or_null(^"Terrain3D")
	_shore.visible = terrain != null
	if terrain == null:
		return
	var data: Object = terrain.get(&"data")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := int(WASH.x / WASH_CELL)
	var along := int(WASH.y / WASH_CELL)
	for z in along + 1:
		for x in across + 1:
			var at := Vector2((x / float(across) - 0.5) * WASH.x, (z / float(along)) * WASH.y - 1.8)
			var ground: float = data.get_surface_height(_home + Vector3(at.x, 0.0, at.y))
			tool.add_vertex(Vector3(at.x, ground - _home.y + 0.02, at.y))
	for z in along:
		for x in across:
			var a := z * (across + 1) + x
			for index: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(index)
	_shore.mesh = tool.commit()
	_shore.global_position = _home


func _show_wash(t: float) -> void:
	var reach := 6.2 - 6.9 * smoothstep(29.4, 31.7, t) + 7.2 * smoothstep(32.3, 36.2, t)
	wash.set_shader_parameter(&"clock", t)
	wash.set_shader_parameter(&"edge", reach)
	wash.set_shader_parameter(&"fade", 1.0 - smoothstep(36.0, 38.6, t))

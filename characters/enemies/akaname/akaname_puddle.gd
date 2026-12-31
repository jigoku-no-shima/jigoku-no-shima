extends MeshInstance3D

const LOOK := preload("res://characters/enemies/akaname/akaname_puddle.gdshader")
const MELT := preload("res://characters/enemies/akaname/akaname_melt.gdshader")
const SpotSound := preload("res://systems/audio/spot_sound.gd")
const WORLD := 1
const SPOKES := 12
const RINGS := 5
const REACH := 1.65
const OVER := 0.7
const UNDER := 1.0
const SKIM := 0.14
const LIFT := 0.03
const AFLOAT := 0.03
const STEEPEST := 1.3
const EDGE := 0.12
const GROWS := 1.5
const MELTS := 1.7
const EYES_SETTLE := Vector2(0.9, 1.6)
const EYES_SINK := Vector2(2.75, 3.15)
const EYE_UP := 0.055
const EYE_GROWS := 0.5
const EYE_DEEP := 0.26
const EYES_APART := 0.16
const DRIES := Vector2(3.9, 6.0)

var sink_sound: AudioStream
var size := 1.0
var rings := RINGS
var spokes := SPOKES
var melt_look: Shader = MELT
var grows := GROWS
var melts := MELTS
var eyes_settle := EYES_SETTLE
var eyes_sink := EYES_SINK
var eye_grows := EYE_GROWS
var eye_up := EYE_UP
var longest_half := 0.55
var dries := DRIES
var _age := 0.0
var _heights: PackedFloat32Array = []
var _shown: PackedFloat32Array = []
var _look := ShaderMaterial.new()
var _body: Node3D
var _skeleton: Skeleton3D
var _melting: ShaderMaterial
var _eye_bones: PackedInt32Array = []
var _eye_spots: PackedVector3Array = []
var _plopped := false
var _sea: Node3D


static func melting(skin: Material, with: Shader = MELT) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = with
	var painted := skin as ShaderMaterial
	if painted != null:
		for title: StringName in [&"picture", &"bump", &"wet_look", &"run_speed"]:
			look.set_shader_parameter(title, painted.get_shader_parameter(title))
	return look


func _init() -> void:
	top_level = true
	_look.shader = LOOK
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func pour(from: Vector3, to: Vector3, ignored: Array[RID]) -> void:
	var middle := (from + to) / 2.0
	middle.y = minf(from.y, to.y)
	global_position = middle
	scale = Vector3.ONE * size
	_measure(middle, ignored)
	global_position.y = _heights[0]
	var half := (to - from) * Vector3(0.5, 0.0, 0.5)
	half = half.limit_length(longest_half) / size
	_look.set_shader_parameter(&"half_way", Vector2(half.x, half.z))
	_look.set_shader_parameter(&"seed", randf() * 60.0)
	mesh = _sheet()
	_paint()


func swallow(body: Node3D, skin: MeshInstance3D, skeleton: Skeleton3D) -> void:
	_body = body
	_skeleton = skeleton
	_melting = melting(skin.get_active_material(0), melt_look)
	skin.set_surface_override_material(0, _melting)
	skin.material_overlay = null
	_melting.set_shader_parameter(&"ground", global_position)
	_melting.set_shader_parameter(&"up", _normal())
	for bone: String in ["eye.l", "eye.r"]:
		_eye_bones.append(skeleton.find_bone(bone))
	var eyes := [_eye(0), _eye(1)]
	var apart: Vector3 = (eyes[0].origin - eyes[1].origin) * Vector3(1.0, 0.0, 1.0)
	for i in 2:
		var spot: Vector3 = eyes[i].origin + (apart.normalized() if apart.length() > 0.05 else Vector3.RIGHT) * EYES_APART * size * (0.5 if i == 0 else -0.5)
		spot.y = height_at(spot) + eye_up * size
		_eye_spots.append(spot)
	_paint()


func height_at(point: Vector3) -> float:
	var way := Vector2(point.x - global_position.x, point.z - global_position.z)
	var ring := clampf(way.length() / (REACH * size) * rings, 0.0, rings - 0.001)
	var spoke := fposmod(way.angle() / TAU * spokes, spokes)
	var near := lerpf(_height(int(ring), int(spoke)), _height(int(ring), int(spoke) + 1), fmod(spoke, 1.0))
	return lerpf(near, lerpf(_height(int(ring) + 1, int(spoke)), _height(int(ring) + 1, int(spoke) + 1), fmod(spoke, 1.0)), fmod(ring, 1.0))


func _process(delta: float) -> void:
	_age += delta
	if _sea != null:
		_drift(_sea.surface(global_position) + AFLOAT - global_position.y)
	_paint()
	if _age >= dries.y:
		queue_free()


func _drift(rise: float) -> void:
	global_position.y += rise
	for i in _eye_spots.size():
		_eye_spots[i].y += rise
	if _melting != null:
		_melting.set_shader_parameter(&"ground", global_position)


func _exit_tree() -> void:
	if is_instance_valid(_body) and not _body.is_queued_for_deletion() and is_queued_for_deletion():
		_body.queue_free()


func _paint() -> void:
	_look.set_shader_parameter(&"grown", ease(clampf(_age / grows, 0.0, 1.0), 0.45))
	_look.set_shader_parameter(&"dry", smoothstep(dries.x, dries.y, _age))
	if not is_instance_valid(_body) or _melting == null:
		return
	_melting.set_shader_parameter(&"melt", clampf(_age / melts, 0.0, 1.0))
	var float_up := smoothstep(eyes_settle.x, eyes_settle.y, _age)
	_melting.set_shader_parameter(&"eye_size", 1.0 + eye_grows * float_up)
	var sunk := smoothstep(eyes_sink.x, eyes_sink.y, _age)
	var camera := get_viewport().get_camera_3d()
	for i in 2:
		var eye := _eye(i)
		var spot := _eye_spots[i] + Vector3.UP * (sin(_age * 3.1 + i * 1.7) * 0.007 * size - EYE_DEEP * size * clampf(sunk * 1.35 - i * 0.35, 0.0, 1.0))
		var turn := Basis.IDENTITY
		if camera != null:
			var seen := (camera.global_position - spot).normalized()
			seen = (seen + Vector3.UP * 0.35).normalized()
			turn = Basis(Quaternion.IDENTITY.slerp(Quaternion(eye.basis.y.normalized(), seen), float_up))
		_melting.set_shader_parameter(&"eye_%d" % i, eye.origin)
		_melting.set_shader_parameter(&"eye_spot_%d" % i, eye.origin.lerp(spot, float_up))
		_melting.set_shader_parameter(&"eye_turn_%d" % i, turn)
	if not _plopped and _age >= eyes_sink.x:
		_plopped = true
		if sink_sound != null:
			SpotSound.play_at(get_parent(), sink_sound, global_position, 18.0, -8.0, 0.8)
	if _age >= eyes_sink.y:
		_swallowed()


func _swallowed() -> void:
	_body.queue_free()
	_body = null


func _eye(side: int) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_eye_bones[side])


func _measure(middle: Vector3, ignored: Array[RID]) -> void:
	_heights.clear()
	_shown.clear()
	_heights.resize(1 + rings * spokes)
	_shown.resize(_heights.size())
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = WORLD
	ray.exclude = ignored
	var first := _ground(space, ray, middle, middle.y)
	_heights[0] = first if first > -INF else middle.y
	var sea := get_tree().get_first_node_in_group(&"sea_water") as Node3D
	_sea = sea if sea != null and absf(sea.surface(middle) + AFLOAT - _heights[0]) < 0.001 else null
	_shown[0] = 1.0 if first > -INF else 0.0
	var step := REACH * size / rings
	for spoke in spokes:
		var way := Vector3(cos(TAU * spoke / spokes), 0.0, sin(TAU * spoke / spokes))
		var last := _heights[0]
		var free := 1.0
		for ring in range(1, rings + 1):
			var at := middle + way * step * ring
			var high := -INF
			if free > 0.0:
				var from := Vector3(at.x, last + SKIM, at.z) - way * step
				ray.from = from
				ray.to = from + way * step + Vector3.UP * step
				if not _hit(space, ray).is_empty():
					free = 0.0
				else:
					high = _ground(space, ray, at, last)
					if absf(high - last) > step * STEEPEST:
						free = 0.0
					elif absf(high - last) > EDGE:
						var half := _ground(space, ray, at - way * step / 2.0, last)
						if absf(half - (high + last) / 2.0) > absf(high - last) * 0.3:
							free = 0.0
			if free > 0.0:
				last = high
			_heights[1 + (ring - 1) * spokes + spoke] = last
			_shown[1 + (ring - 1) * spokes + spoke] = free


func _ground(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, at: Vector3, near: float) -> float:
	ray.from = Vector3(at.x, near + OVER, at.z)
	ray.to = Vector3(at.x, near - UNDER, at.z)
	var hit := _hit(space, ray)
	var ground: float = hit.position.y + LIFT if not hit.is_empty() else -INF
	var point := Vector3(at.x, near, at.z)
	var fresh := get_tree().get_first_node_in_group(&"fresh_water")
	var sea := get_tree().get_first_node_in_group(&"sea_water")
	var water := maxf(fresh.level_at(point) if fresh != null else -INF, sea.surface(point) if sea != null else -INF)
	return water + AFLOAT if water > ground and water < near + OVER else ground


func _hit(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D) -> Dictionary:
	var hit := space.intersect_ray(ray)
	while not hit.is_empty() and hit.collider is CharacterBody3D:
		ray.exclude += [hit.rid]
		hit = space.intersect_ray(ray)
	return hit


func _height(ring: int, spoke: int) -> float:
	return _heights[0] if ring == 0 else _heights[1 + (ring - 1) * spokes + spoke % spokes]


func _normal() -> Vector3:
	var quarter := spokes / 4
	var across := Vector3(REACH * size / rings * 4.0, _height(2, 0) - _height(2, quarter * 2), 0.0)
	var along := Vector3(0.0, _height(2, quarter) - _height(2, quarter * 3), REACH * size / rings * 4.0)
	return along.cross(across).normalized()


func _sheet() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var circles := rings * 2
	var rays := spokes * 2
	for ring in circles + 1:
		for spoke in rays + 1:
			var way := Vector2.from_angle(TAU * spoke / rays) * REACH * ring / circles
			var low := floori(ring / 2.0)
			var side := spoke / 2
			var high := (_height(low, side) + _height(low, side + spoke % 2) + _height(low + ring % 2, side) + _height(low + ring % 2, side + spoke % 2)) / 4.0
			var seen := minf(_seen(low + ring % 2, side), _seen(low + ring % 2, side + spoke % 2))
			tool.set_uv(way)
			tool.set_color(Color(seen, 0.0, 0.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(way.x, (high - global_position.y) / size, way.y))
	for ring in circles:
		for spoke in rays:
			var a := ring * (rays + 1) + spoke
			var b := a + rays + 1
			for corner: int in [a, b, b + 1, a, b + 1, a + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


func _seen(ring: int, spoke: int) -> float:
	return _shown[0] if ring == 0 else _shown[1 + (ring - 1) * spokes + spoke % spokes]

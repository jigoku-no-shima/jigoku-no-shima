## Thick sap that wells out of one place, runs down in a rope with a heavy drop at its end, then lets go
extends MeshInstance3D

const LOOK := preload("res://characters/enemies/cedar/sap_ooze.gdshader")
const ROWS := 28
const SIDES := 10
const BREAKS := 0.22

static var _rope: ArrayMesh

var _holder: Node3D
var _place := Vector3.ZERO
var _to: Node3D
var _to_place := Vector3.ZERO
var _look := ShaderMaterial.new()
var _length := 0.0
var _fallen := 0.0
var _sag := 0.0
var _gone_from := Vector3.INF


static func run(parent: Node, holder: Node3D, place: Vector3, length: float, seconds: float, stays: float, thick: float) -> void:
	var rope := new()
	rope._begin(parent, holder, place, thick)
	var tween := rope.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(rope, ^"_length", length, minf(seconds, stays)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(maxf(stays - seconds, 0.0))
	tween.tween_property(rope, ^"_fallen", 2.4, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(rope._thin.bind(thick), 1.0, 0.0, 0.7)
	tween.tween_callback(rope.queue_free)


## A sticky thread between two things that part: it sags, gets thin in the middle and breaks there
static func thread(parent: Node, holder: Node3D, place: Vector3, to: Node3D, to_place: Vector3, seconds: float, thick: float, sag: float) -> void:
	var rope := new()
	rope._to = to
	rope._to_place = to_place
	rope._begin(parent, holder, place, thick)
	rope._look.set_shader_parameter(&"bulb", thick)
	var tween := rope.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(rope._stretch.bind(thick, sag), 0.0, 1.0, seconds)
	tween.tween_method(rope._break, 0.0, 1.0, BREAKS)
	tween.tween_callback(rope.queue_free)


func _begin(parent: Node, holder: Node3D, place: Vector3, thick: float) -> void:
	_holder = holder
	_place = place
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 800
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	mesh = _shape()
	_look.shader = LOOK
	material_override = _look
	custom_aabb = AABB(Vector3(-1.0, -2.0, -1.0), Vector3(2.0, 3.0, 2.0))
	_look.set_shader_parameter(&"bulb", thick * 1.15)
	_thin(1.0, thick)
	parent.add_child(self)
	_process(0.0)


func _thin(left: float, thick: float) -> void:
	_look.set_shader_parameter(&"thick", thick * left)
	if left < 1.0:
		_look.set_shader_parameter(&"bulb", maxf(thick * left, 0.001))


func _stretch(done: float, thick: float, sag: float) -> void:
	_sag = sag * (0.25 + 0.75 * done)
	_look.set_shader_parameter(&"thick", thick * lerpf(1.0, 0.6, done))
	_look.set_shader_parameter(&"waist", 0.75 * done)


func _break(done: float) -> void:
	_look.set_shader_parameter(&"broken", done)


func _process(_delta: float) -> void:
	if not is_instance_valid(_holder):
		queue_free()
		return
	var from := _now(_holder) * _place
	if is_instance_valid(_to):
		var way := _now(_to) * _to_place - from
		_length = maxf(way.length(), 0.001)
		var down := -way / _length
		var side := down.cross(Vector3.RIGHT if absf(down.x) < 0.9 else Vector3.FORWARD).normalized()
		global_transform = Transform3D(Basis(side, down, side.cross(down)), from)
		_look.set_shader_parameter(&"droop", global_basis.inverse() * Vector3.DOWN * _sag * minf(_length, 0.5) * 2.0)
	else:
		if _fallen > 0.0 and _gone_from == Vector3.INF:
			_gone_from = from
		global_transform = Transform3D(Basis(), (from if _gone_from == Vector3.INF else _gone_from) + Vector3.DOWN * _fallen)
	_look.set_shader_parameter(&"len", _length)


## Where a thing on a bone is in this very frame, not where it was drawn last
func _now(thing: Node3D) -> Transform3D:
	var holder := (thing if thing is BoneAttachment3D else thing.get_parent()) as BoneAttachment3D
	if holder == null:
		return thing.global_transform
	var bones := holder.get_parent() as Skeleton3D
	var place := bones.global_transform * bones.get_bone_global_pose(bones.find_bone(holder.bone_name))
	return place if thing == holder else place * thing.transform


static func _shape() -> ArrayMesh:
	if _rope != null:
		return _rope
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		for side in SIDES:
			var way := Vector3(cos(TAU * side / SIDES), 0.0, sin(TAU * side / SIDES))
			build.set_normal(way)
			build.add_vertex(way * 0.01 + Vector3.UP * (float(row) / ROWS))
	for row in ROWS:
		for side in SIDES:
			var a := row * SIDES + side
			var b := row * SIDES + (side + 1) % SIDES
			for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				build.add_index(index)
	_rope = build.commit()
	return _rope

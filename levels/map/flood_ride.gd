extends Node3D

const COUNT := 20
const LEAVES := 9
const FARTHEST := 6.5
const LEAF_COLORS: Array[Color] = [Color(0.34, 0.23, 0.08), Color(0.42, 0.16, 0.07), Color(0.25, 0.28, 0.08)]
const WOOD := Color(0.33, 0.24, 0.15)
const LIP := preload("res://assets/rice/foam_lip.gdshader")
const NOISE := preload("res://levels/map/sea_noise.png")
const LIP_CELLS := Vector2i(56, 32)
const LIP_RISES := 2.6
const LIP_FALLS := 12.0
const SETTLE_SECONDS := 0.8
const STREAM_FIRST := -100.0
const CREST_NEXT := -4.0

var fields: Node3D
var _riders: Array[Dictionary] = []
var _time := 0.0
var _lip: MeshInstance3D
var _power := 0.0
var _settling := false


func _ready() -> void:
	_lip = _make_lip()
	_lip.sorting_offset = CREST_NEXT
	add_child(_lip)
	_sort_streams(STREAM_FIRST)
	tree_exiting.connect(_sort_streams.bind(0.0))
	for i in COUNT:
		var rider := MeshInstance3D.new()
		var look := StandardMaterial3D.new()
		look.roughness = 0.6
		if i < LEAVES:
			look.albedo_color = LEAF_COLORS.pick_random()
			rider.mesh = GroundBurst.Debris.pick(GroundBurst.Debris.Kind.CHIP, Vector3(0.17, 0.26, 0.012))
			rider.scale = Vector3.ONE * randf_range(0.8, 1.4)
		else:
			look.albedo_color = WOOD * randf_range(0.8, 1.3)
			var kind := GroundBurst.Debris.Kind.SPLINTER if i % 2 == 0 else GroundBurst.Debris.Kind.BOARD
			rider.mesh = GroundBurst.Debris.pick(kind, Vector3(0.1, 0.6, 0.04))
			rider.scale = Vector3(randf_range(0.6, 1.4), randf_range(0.5, 1.6), 1.0)
		rider.material_override = look
		rider.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rider)
		_riders.append({"node": rider, "behind": 0.5 + FARTHEST * pow(randf(), 1.6), "side": randf_range(-1.2, 1.2), "phase": randf() * TAU, "turn": randf_range(-2.5, 2.5)})


func _sort_streams(offset: float) -> void:
	if fields == null:
		return
	for course: Path3D in fields.courses:
		(course.get_node(^"Water") as GeometryInstance3D).sorting_offset = offset


func settle() -> void:
	_settling = true
	var rest := create_tween()
	rest.tween_interval(SETTLE_SECONDS)
	rest.tween_callback(queue_free)


func _make_lip() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in LIP_CELLS.y + 1:
		for column in LIP_CELLS.x + 1:
			var at := Vector2(column * 2.0 / LIP_CELLS.x - 1.0, float(row) / LIP_CELLS.y)
			tool.set_uv(at)
			tool.add_vertex(Vector3(at.x * 2.0, 0.0, at.y))
	var wide := LIP_CELLS.x + 1
	for row in LIP_CELLS.y:
		for column in LIP_CELLS.x:
			var corner := row * wide + column
			for index: int in [corner, corner + wide, corner + 1, corner + 1, corner + wide, corner + wide + 1]:
				tool.add_index(index)
	var look := ShaderMaterial.new()
	look.shader = LIP
	look.set_shader_parameter(&"sea_noise", NOISE)
	var lip := MeshInstance3D.new()
	lip.mesh = tool.commit()
	lip.material_override = look
	lip.extra_cull_margin = 4.0
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lip


func _roll(delta: float) -> void:
	var reach: float = fields.reach()
	var hidden: bool = _settling or fields.is_underground(reach) or get_parent().is_covered(reach)
	_power = move_toward(_power, 0.0 if hidden else 1.0, delta * (LIP_FALLS if hidden and not _settling else LIP_RISES if not hidden else 1.0 / SETTLE_SECONDS))
	_lip.visible = _power > 0.02 and not fields.is_underground(reach)
	if not _lip.visible:
		return
	var at: Vector3 = fields.point_at(reach)
	var way: Vector3 = fields.point_at(reach + 0.5) - fields.point_at(maxf(reach - 0.9, 0.0))
	_lip.global_transform = Transform3D(Basis.looking_at(way * Vector3(1.0, 0.0, 1.0)), at)
	_lip.set_instance_shader_parameter(&"power", _power)
	_lip.set_instance_shader_parameter(&"along", reach)


func _process(delta: float) -> void:
	_time += delta
	_roll(delta)
	for rider in _riders:
		var phase: float = rider["phase"]
		var behind: float = rider["behind"] + 0.5 * sin(_time * 1.3 + phase)
		var reach: float = fields.reach() - behind
		var node: Node3D = rider["node"]
		node.visible = reach > 0.0 and not fields.is_underground(reach) and not get_parent().is_covered(reach)
		if not node.visible:
			continue
		var at: Vector3 = fields.point_at(reach)
		var way: Vector3 = fields.point_at(reach + 0.4) - at
		var across := Vector3(-way.z, 0.0, way.x).normalized()
		var side: float = rider["side"]
		var from_front := behind - 0.3 * side * side
		var lift := 0.24 * smoothstep(-0.15, 0.55, from_front) * exp(-maxf(from_front - 1.0, 0.0) * 0.17)
		node.global_position = at + across * (side + 0.12 * sin(_time * 2.1 + phase)) + Vector3.UP * (lift + 0.02 + 0.03 * sin(_time * 9.0 + phase))
		node.rotation = Vector3(PI * 0.5 + 0.3 * sin(_time * 5.0 + phase), phase + _time * float(rider["turn"]), 0.25 * sin(_time * 6.0 + phase))

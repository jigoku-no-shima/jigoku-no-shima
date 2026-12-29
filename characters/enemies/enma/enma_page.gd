extends Node3D

signal stroke_began

const LOOK := preload("res://characters/enemies/enma/enma_page.gdshader")
const Written := preload("res://characters/enemies/enma/enma_script.gd")
const DESK_TOP := 1.842
const THICK := 0.012
const LAYER := 0.0145
const HEIGHT := DESK_TOP + THICK
const COLUMN_X := -0.03
const ENDS := Vector2(-0.312, 1.0)
const BENDS := Vector2(0.42, 0.72)
const FEED_ROLL := Vector2(0.079, 0.045)
const HELD_ROLL := Vector2(0.11, 0.074)
const FEED_ROD := Vector3(0.95, 0.95, 1.85)
const ROD := Vector2(0.036, 0.215)
const IN_HAND := 0.5
const FIGHT_WIDE := 1.7
const FIGHT_SIZE := FIGHT_WIDE / Written.DEEP
const FIGHT_GRIP := -0.1
const ROLL_STEPS := 28
const PAPER := Color(0.4, 0.25, 0.15)
const RISES := Vector2(1.15, 0.1)
const PAST_FINGERS := deg_to_rad(27.0)
const PULL := Vector2(13.4, 14.1)
const NAME_PULL := Vector2(3.45, 3.95)
const SKIP := 0.5
const STARTS_WITH := 4
const FALLS := 0.3
const HEATS := 0.35
const COOLS := 1.6

static var _rods: Dictionary[Vector2, ArrayMesh] = {}
static var _ribbons: Dictionary[Vector2i, ArrayMesh] = {}

var column := STARTS_WITH

var _look := ShaderMaterial.new()
var _wound := ShaderMaterial.new()
var _wound_held := ShaderMaterial.new()
var _sheet := MeshInstance3D.new()
var _feed := MeshInstance3D.new()
var _feed_paper := MeshInstance3D.new()
var _held := MeshInstance3D.new()
var _held_paper := MeshInstance3D.new()
var _moved := 0.0
var _clip: StringName = &""
var _at := 0.0
var _behind := 0.0
var _rested := 0.0
var _torn := false
var _tween: Tween


func make(roll: Mesh, layers: int) -> void:
	for look: ShaderMaterial in [_look, _wound, _wound_held]:
		look.shader = LOOK
		look.set_shader_parameter(&"ink", Written.ink())
		look.set_shader_parameter(&"order", Written.order())
		look.set_shader_parameter(&"rolled", look != _look)
		for part: Array in [[&"ends", ENDS], [&"height", HEIGHT], [&"thick", THICK], [&"wraps_at", HELD_ROLL.x - THICK], [&"back", Written.TOP + Written.MARGIN], [&"deep", Written.DEEP], [&"pitch", Written.PITCH], [&"column_x", COLUMN_X], [&"columns", float(Written.COLUMNS)], [&"seconds", Written.SECONDS], [&"name_seconds", Written.NAME_SECONDS]]:
			look.set_shader_parameter(part[0], part[1])
	_wound.set_shader_parameter(&"starts", ENDS.x)
	_wound_held.set_shader_parameter(&"starts", ENDS.y)
	_sheet.mesh = ribbon(72, 16)
	_sheet.material_override = _look
	_sheet.custom_aabb = AABB(Vector3(-1.0, 1.6, 0.6), Vector3(2.8, 1.6, 1.8))
	add_child(_sheet)
	var rod := _rod(roll)
	for part: Array in [[_feed, rod, null], [_feed_paper, _wound_paper(FEED_ROLL), _wound], [_held, rod, null], [_held_paper, _wound_paper(HELD_ROLL), _wound_held]]:
		var thing: MeshInstance3D = part[0]
		thing.mesh = part[1]
		thing.material_override = part[2]
	add_child(_feed)
	_feed.add_child(_feed_paper)
	add_child(_held)
	add_child(_held_paper)
	_held.layers = layers
	_held_paper.layers = layers
	fresh()


static func ribbon(along: int, across: int) -> ArrayMesh:
	var key := Vector2i(along, across)
	if not _ribbons.has(key):
		_ribbons[key] = _ribbon(along, across)
	return _ribbons[key]


static func _ribbon(along: int, across: int) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	made.set_normal(Vector3.UP)
	for layer in 2:
		for i in along:
			for j in across:
				_square(made, [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)].map(func(at: Vector2) -> Array: return [at / Vector2(along, across), Vector2(layer, 0.0)]))
	for side in 2:
		for i in along:
			_square(made, [[Vector2(i / float(along), side), Vector2(0.0, 1.0)], [Vector2((i + 1) / float(along), side), Vector2(0.0, 1.0)], [Vector2((i + 1) / float(along), side), Vector2(1.0, 1.0)], [Vector2(i / float(along), side), Vector2(1.0, 1.0)]])
	for j in across:
		_square(made, [[Vector2(1.0, j / float(across)), Vector2(0.0, 2.0)], [Vector2(1.0, (j + 1) / float(across)), Vector2(0.0, 2.0)], [Vector2(1.0, (j + 1) / float(across)), Vector2(1.0, 2.0)], [Vector2(1.0, j / float(across)), Vector2(1.0, 2.0)]])
	made.index()
	return made.commit()


static func _square(made: SurfaceTool, corners: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		made.set_uv(corners[i][0])
		made.set_uv2(corners[i][1])
		made.add_vertex(Vector3.ZERO)


static func _wound_paper(size: Vector2) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int((size.x - size.y) / LAYER * ROLL_STEPS)
	var gone := 0.0
	for i in steps:
		var turns := [i / float(ROLL_STEPS), (i + 1) / float(ROLL_STEPS)]
		var ways := turns.map(func(turn: float) -> Vector3: return Vector3(sin(turn * TAU), -cos(turn * TAU), 0.0))
		var outs := turns.map(func(turn: float) -> float: return size.x - LAYER * turn)
		var arcs := [gone, gone + outs[0] * TAU / ROLL_STEPS]
		gone = arcs[1]
		for side: float in [-0.5, 0.5]:
			var end := Vector3(0.0, 0.0, side * Written.DEEP)
			made.set_normal(Vector3(0.0, 0.0, signf(side)))
			var corners: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 0)]
			if side > 0.0:
				corners.reverse()
			for corner in corners:
				made.set_uv(Vector2(arcs[corner.x], side * Written.DEEP))
				made.set_uv2(Vector2(corner.y, 1.0))
				made.set_color(PAPER * (1.15 - 0.75 * corner.y))
				made.add_vertex(ways[corner.x] * (outs[corner.x] - THICK * (1 - corner.y)) + end)
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var wide := (corner.y - 0.5) * Written.DEEP
			made.set_normal(ways[corner.x])
			made.set_uv(Vector2(arcs[corner.x], wide))
			made.set_uv2(Vector2(1.0, 0.0))
			made.set_color(PAPER)
			made.add_vertex(ways[corner.x] * outs[corner.x] + Vector3(0.0, 0.0, wide))
	return made.commit()


static func long_rod(roll: Mesh, half: float, aside := 0.0) -> ArrayMesh:
	var key := Vector2(half, aside)
	if not _rods.has(key):
		_rods[key] = _rod(roll, half, aside)
	return _rods[key]


static func wound_look() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"ink", Written.ink())
	look.set_shader_parameter(&"order", Written.order())
	look.set_shader_parameter(&"rolled", true)
	return look


static func _rod(roll: Mesh, half := ROD.y, aside := 0.0) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color.BLACK
	for surface in roll.get_surface_count():
		var parts := roll.surface_get_arrays(surface)
		var at: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
		for i in range(0, order.size(), 3):
			if absf((at[order[i]].z + at[order[i + 1]].z + at[order[i + 2]].z) / 3.0) < ROD.y:
				continue
			for k in 3:
				wood = parts[Mesh.ARRAY_COLOR][order[i + k]]
				made.set_color(wood)
				made.set_normal(parts[Mesh.ARRAY_NORMAL][order[i + k]])
				var spot := at[order[i + k]]
				made.add_vertex(spot + Vector3(0.0, 0.0, signf(spot.z) * (half - ROD.y) + aside))
	made.set_color(wood)
	for i in 14:
		for corner: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1)]:
			var way := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + corner.x) / 14.0)
			made.set_normal(way)
			made.add_vertex(way * ROD.x + Vector3(0.0, 0.0, corner.y * (half + 0.01) + aside))
	made.set_material(roll.surface_get_material(0))
	return made.commit()


func fresh() -> void:
	if _tween != null:
		_tween.kill()
	_torn = false
	_held.show()
	_held_paper.show()
	_feed.show()
	burn_feed(null)
	_clip = &""
	_at = 0.0
	_behind = 0.0
	column = STARTS_WITH
	for part: Array in [[&"named", -1.0], [&"cut", -1.0], [&"held", 1.0], [&"heat", 0.0]]:
		_look.set_shader_parameter(part[0], part[1])
	_show()


func follow(clip: StringName, at: float, delta: float) -> void:
	if clip != &"write" and clip != &"entrance":
		_rested += delta
		_clip = clip
		_show()
		return
	if clip != _clip:
		_begin(clip)
	elif at < _at - Written.SECONDS / 2.0:
		column += 1
	var before := _at if clip == _clip and at > _at else -1.0
	_clip = clip
	_at = at
	_rested = 0.0
	if before >= 0.0 and _starts_between(before, at):
		stroke_began.emit()
	_behind = move_toward(_behind, 0.0, delta / SKIP)
	_show()


func _begin(clip: StringName) -> void:
	if _at > Written.SEATS[0].x and not _is_named():
		_look.set_shader_parameter(&"cut", float(column))
		_look.set_shader_parameter(&"cut_at", _at)
		_behind = 1.0 - _pulled(_at)
		column += 1
	if clip == &"entrance":
		_look.set_shader_parameter(&"named", float(column))


func _pulled(at: float) -> float:
	var span := NAME_PULL if _is_named() else PULL
	return smoothstep(span.x, span.y, at)


func _is_named() -> bool:
	return _look.get_shader_parameter(&"named") == float(column)


func _show() -> void:
	var moved := column - smoothstep(0.0, 1.0, _behind) + _pulled(_at)
	_look.set_shader_parameter(&"column", float(column))
	_look.set_shader_parameter(&"now", _at)
	_look.set_shader_parameter(&"rested", _rested)
	for look: ShaderMaterial in [_look, _wound, _wound_held]:
		look.set_shader_parameter(&"moved", moved)
	_look.set_shader_parameter(&"bend", lerpf(BENDS.x, BENDS.y, _pulled(_at)) if _is_named() else BENDS.x)
	_moved = moved
	if _torn:
		return
	var middle := Vector3(ENDS.x, DESK_TOP + FEED_ROLL.x, Written.TOP + Written.MARGIN - Written.DEEP / 2.0)
	_feed.transform = Transform3D(Basis(Vector3.BACK, -moved * Written.PITCH / FEED_ROLL.x) * Basis.from_scale(FEED_ROD), middle)
	_feed_paper.transform = _feed.transform.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), middle)


func hold(roll: Node3D, fingers: Vector3) -> void:
	var place := (get_parent() as Node3D).global_transform.affine_inverse() * roll.global_transform
	var way := place.basis.z.normalized() * signf(place.basis.z.z)
	_held.transform = place * Transform3D(Basis(Vector3.BACK, signf(place.basis.z.z) * _moved * Written.PITCH / HELD_ROLL.x), Vector3.ZERO)
	var rises := atan2(place.origin.y - HEIGHT, place.origin.x - BENDS.x) * RISES.x + RISES.y
	var tips := (get_parent() as Node3D).global_transform.affine_inverse() * fingers - place.origin
	rises = minf(rises, atan2(tips.x, -tips.y) - PAST_FINGERS)
	var turn := Vector3(cos(rises), sin(rises), 0.0)
	turn = (turn - way * turn.dot(way)).normalized()
	_held_paper.transform = Transform3D(Basis(turn, way.cross(turn), way), place.origin)
	if not _torn:
		for part: Array in [[&"roll", place.origin], [&"roll_way", way], [&"rises", rises]]:
			_look.set_shader_parameter(part[0], part[1])


func holds_roll() -> bool:
	return _held.visible


func let_go_roll() -> void:
	_held.hide()
	_held_paper.hide()


func burn_feed(look: Material) -> void:
	_feed.material_override = look
	_feed_paper.material_override = _wound if look == null else look


func _starts_between(before: float, after: float) -> bool:
	return Written.strokes(_picture()).any(func(stroke: Dictionary) -> bool: return stroke["from"] > before and stroke["from"] <= after)


func _picture() -> int:
	return Written.NAMED if _clip == &"entrance" else column % Written.NAMED


func brush_target() -> Dictionary:
	var spot := Written.brush_at(_picture(), _at)
	spot["at"] = Vector3(COLUMN_X, HEIGHT, 0.0) + spot["at"]
	return spot


func feed_roll() -> MeshInstance3D:
	return _feed


func tear() -> void:
	if _torn:
		return
	_torn = true
	_tween = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_method(_set_look.bind(&"held"), 1.0, 0.0, FALLS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func glow(from: Vector2) -> void:
	_look.set_shader_parameter(&"heat_from", from)
	_look.set_shader_parameter(&"heat", 1.0)
	var fire := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fire.tween_method(_set_look.bind(&"heat_reach"), 0.2, 2.2, HEATS)
	fire.tween_method(_set_look.bind(&"heat"), 1.0, 0.0, COOLS)


func _set_look(amount: float, part: StringName) -> void:
	_look.set_shader_parameter(part, amount)

## Red area on the ground showing where a boss attack is about to land.
## Appears when the attack starts, fills outward and brightens until the hit,
## then fades once the hit window ends. Unblockable attacks show in a deeper crimson.
## Drawn as a sheet laid over the ground point by point, so it is flat on uneven terrain and paints nothing
## that stands in it. Where the ground jumps up (a rock, a wall) the sheet goes on flat underneath.
## Bosses get one as a child (Boss.marker) and call show_attack / show_strip / show_circle
## when an attack starts, and hide_marker when it ends early.
class_name DangerMarker
extends Node3D

const COLOR := Color(1.0, 0.07, 0.03)
const UNBLOCKABLE_COLOR := Color(0.82, 0.0, 0.09)
## Brightness of the whole area when the attack starts, and when the hit lands
const BASE_ALPHA_START := 0.5
const BASE_ALPHA_HIT := 0.7
## Brightness of the part that fills outward as the hit gets close
const FILL_ALPHA := 0.85
const GLOW := 1.0
## Seconds it takes to fade out after the hit window
const FADE_TIME := 0.15
const LOOK := preload("res://systems/combat/danger_marker.gdshader")
const CELL := 0.45
const MOST_CELLS := 24
const LIFT := 0.03
const SEARCH := 2.6
const STEP_SEARCH := 1.2
const STEEPEST := 1.1
const BUMP := 0.1
const MOVED := 0.01
const TEXTURE_SIZE := 256
## Brighter rim, as a fraction of the texture
const RIM := 0.045
const INSIDE_ALPHA := 0.3
const GLIDE_TIME := 0.5
const GLIDE_SPEED := 3.0
const STEP_SPEED := 8.0
const BLINK_BEFORE := 0.16
const BLINK_TIME := 0.09
const BLINK := Color(1.0, 0.45, 0.3)

static var _marks: Dictionary[Vector2i, Texture2D] = {}
static var _orders: Dictionary[Vector4i, Array] = {}

var _base: Part
var _fill: Part
var _sheet: MeshInstance3D
var _look: ShaderMaterial
var _laid: Array = []
var _skip: Array[RID] = []
var _circle: bool = false
var _half: bool = false
## Strip: width and length. Circle: radius in x
var _size: Vector2 = Vector2.ZERO
## Metres ahead of the boss the area starts (strip) or is centred (circle)
var _ahead: float = 0.0
var _step: float = 0.0
var _step_goal: float = 0.0
var _stepped := false
var _glide := Vector3.ZERO
var _hit_start: float = 0.0
var _hit_end: float = 0.0
var _elapsed: float = 0.0
var _showing: bool = false
var _color: Color = COLOR

class Part extends Node3D:
	var texture_albedo: Texture2D
	var size := Vector3.ONE
	var modulate := Color.WHITE

func _ready() -> void:
	_base = Part.new()
	_fill = Part.new()
	add_child(_base)
	add_child(_fill)
	_look = ShaderMaterial.new()
	_look.shader = LOOK
	_look.render_priority = 1
	_sheet = MeshInstance3D.new()
	_sheet.mesh = ArrayMesh.new()
	_sheet.material_override = _look
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.top_level = true
	_sheet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sheet)
	visible = false

## Shows the area the attack's hitbox will cover, timed to its hit window.
## follow false leaves the marker where it is now, for attacks that move the boss (a charge)
## rate speeds the timing up on top of the attack's own speed (a boss enraged at low health)
func show_attack(attack: BossAttack, follow: bool = true, rate: float = 1.0) -> void:
	var pace := attack.speed * rate
	var hit_start := attack.hit_start / pace
	var hit_end := attack.hit_end / pace
	show_area(attack, hit_start, hit_end, follow)

## Same area, with its own times in seconds from now
func show_area(attack: BossAttack, hit_start: float, hit_end: float, follow: bool = true) -> void:
	if attack.area != BossAttack.Area.STRIP:
		_half = attack.area == BossAttack.Area.HALF
		show_circle(attack.center_ahead, attack.radius, hit_start, hit_end, follow, attack.unblockable)
		_half = false
	else:
		show_strip(attack.width, attack.near_edge, attack.length, hit_start, hit_end, follow, attack.unblockable)

## Rectangle straight ahead of the boss, from near_edge out to near_edge + length
func show_strip(width: float, near_edge: float, length: float, hit_start: float, hit_end: float, follow: bool = true, unblockable: bool = false) -> void:
	_circle = false
	_size = Vector2(width, length)
	_ahead = near_edge
	_begin(hit_start, hit_end, follow, unblockable)

## Disc of radius, centred center_ahead metres in front of the boss
func show_circle(center_ahead: float, radius: float, hit_start: float, hit_end: float, follow: bool = true, unblockable: bool = false) -> void:
	_circle = true
	_size = Vector2(radius, radius)
	_ahead = center_ahead
	_begin(hit_start, hit_end, follow, unblockable)

## Strip covering a box hitbox exactly as it sits on the boss now
func show_box_shape(shape: CollisionShape3D, hit_start: float, hit_end: float, follow: bool = true, unblockable: bool = false) -> void:
	var box := shape.shape as BoxShape3D
	var owner_node := get_parent() as Node3D
	if box == null or owner_node == null:
		return
	var local := owner_node.global_transform.affine_inverse() * shape.global_transform
	var depth := box.size.z * local.basis.z.length()
	var width := box.size.x * local.basis.x.length()
	show_strip(width, -local.origin.z - depth / 2.0, depth, hit_start, hit_end, follow, unblockable)

func set_step(step: float) -> void:
	_step_goal = step
	if not _stepped:
		_stepped = true
		_step = step
	_place(_base, 1.0)

func glide_to(spot: Vector3, delta: float, fastest := GLIDE_SPEED) -> Vector3:
	var pull := 2.0 / GLIDE_TIME
	var gap := (global_position - spot).limit_length(fastest * GLIDE_TIME)
	var push := (_glide + gap * pull) * delta
	var keep := exp(-pull * delta)
	var goal := global_position - gap
	_glide = (_glide - push * pull) * keep
	global_position = goal + (gap + push) * keep
	return global_position

func pin(step: float = 0.0) -> void:
	if not _showing or top_level:
		return
	var at := global_transform
	top_level = true
	global_transform = at
	set_step(step)
	_update_look()

func cover(length: float) -> void:
	_look.set_shader_parameter(&"covered", length)

func hide_marker() -> void:
	if _showing and _elapsed < _hit_end:
		_hit_end = _elapsed

func vanish() -> void:
	_showing = false
	visible = false

func is_showing() -> bool:
	return _showing

func _begin(hit_start: float, hit_end: float, follow: bool, unblockable: bool) -> void:
	_hit_start = maxf(hit_start, 0.0)
	_hit_end = maxf(hit_end, _hit_start)
	_elapsed = 0.0
	_step = 0.0
	_step_goal = 0.0
	_stepped = false
	_glide = Vector3.ZERO
	_showing = true
	_color = UNBLOCKABLE_COLOR if unblockable else COLOR
	var owner_node := get_parent() as Node3D
	top_level = not follow
	if follow or owner_node == null:
		transform = Transform3D.IDENTITY
	else:
		global_transform = owner_node.global_transform
	for part: Part in [_base, _fill]:
		part.texture_albedo = _disc() if _circle else _box()
	_look.set_shader_parameter(&"area", _base.texture_albedo)
	cover(0.0)
	_look.set_shader_parameter(&"from", Vector2(0.5, 0.5) if _circle else Vector2(0.5, 0.0))
	_skip = _bodies()
	_laid = []
	_sheet.visible = false
	_place(_base, 1.0)
	_place(_fill, 0.0)
	visible = true
	_update_look()

func _physics_process(delta: float) -> void:
	if not _showing:
		return
	_elapsed += delta
	if _elapsed >= _hit_end + FADE_TIME:
		_showing = false
		visible = false
		return
	_step = move_toward(_step, _step_goal, STEP_SPEED * delta)
	_place(_base, 1.0)
	_update_look()
	_lay_sheet()

func _update_look() -> void:
	var progress := 1.0 if _hit_start <= 0.0 else clampf(_elapsed / _hit_start, 0.0, 1.0)
	var fade := 1.0
	if _elapsed > _hit_end:
		fade = 1.0 - clampf((_elapsed - _hit_end) / FADE_TIME, 0.0, 1.0)
	_place(_fill, maxf(progress, 0.02))
	var blink := clampf(1.0 - absf(_hit_start - BLINK_BEFORE - _elapsed) / BLINK_TIME, 0.0, 1.0)
	var color := _color.lerp(BLINK, blink * 0.45)
	_base.modulate = Color(color, lerpf(BASE_ALPHA_START, BASE_ALPHA_HIT, progress) * fade)
	_fill.modulate = Color(color, FILL_ALPHA * fade)
	_paint_sheet()

## Sizes a part to cover a fraction of the area: a smaller disc, or the strip's near part
func _place(part: Part, fraction: float) -> void:
	if _circle:
		var diameter := _size.x * 2.0 * fraction
		part.size = Vector3(diameter, 1.0, diameter)
		part.position = Vector3(0.0, 0.0, -(_ahead + _step))
	else:
		var length := (_size.y + _step) * fraction
		part.size = Vector3(_size.x, 1.0, length)
		part.position = Vector3(0.0, 0.0, -(_ahead + length / 2.0))

func _paint_sheet() -> void:
	_look.set_shader_parameter(&"base", Color(_base.modulate * GLOW, _base.modulate.a))
	_look.set_shader_parameter(&"fill", Color(_fill.modulate * GLOW, _fill.modulate.a))
	_look.set_shader_parameter(&"lane", Vector2.ZERO if _circle else Vector2(_base.size.x, _base.size.z))
	_look.set_shader_parameter(&"filled", Vector2(_fill.size.x / _base.size.x, _fill.size.z / maxf(_base.size.z, 0.01)))

func _lay_sheet() -> void:
	var place := _base.global_transform
	var now := [place.origin, place.basis.z, _base.size]
	if not _laid.is_empty() and place.origin.distance_to(_laid[0]) < MOVED and place.basis.z.distance_to(_laid[1]) < MOVED * 0.2 and (_base.size - (_laid[2] as Vector3)).length() < MOVED:
		return
	_laid = now
	_sheet.visible = true
	_sheet.global_transform = Transform3D.IDENTITY
	var across := clampi(ceili(_base.size.x / CELL), 2, MOST_CELLS)
	var along := clampi(ceili(_base.size.z / CELL), 2, MOST_CELLS)
	var points := PackedVector3Array()
	points.resize((across + 1) * (along + 1))
	var spots := PackedVector2Array()
	spots.resize(points.size())
	var space := get_world_3d().direct_space_state
	var first := Vector2i(across / 2, along / 2 if _circle else along)
	var cell := maxf(_base.size.x / across, _base.size.z / along)
	for at: Vector2i in _outward(across, along, first):
		var spot := Vector2(float(at.x) / across, float(at.y) / along)
		var point := place * Vector3((spot.x - 0.5) * _base.size.x, 0.0, (spot.y - 0.5) * _base.size.z)
		var index := at.y * (across + 1) + at.x
		var level := global_position.y
		if at != first:
			var before := at - Vector2i(signi(at.x - first.x), signi(at.y - first.y))
			level = points[before.y * (across + 1) + before.x].y - LIFT
		point.y = _ground(space, Vector3(point.x, level, point.z), SEARCH if at == first else STEP_SEARCH, INF if at == first else cell * 1.42 * STEEPEST + BUMP) + LIFT
		points[index] = point
		spots[index] = Vector2(spot.x, 1.0 - spot.y) if not _circle else spot
	var corners := PackedInt32Array()
	for j in along:
		for i in across:
			var a := j * (across + 1) + i
			corners.append_array([a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_TEX_UV] = spots
	parts[Mesh.ARRAY_INDEX] = corners
	var sheet := _sheet.mesh as ArrayMesh
	sheet.clear_surfaces()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)

static func _outward(across: int, along: int, first: Vector2i) -> Array:
	var key := Vector4i(across, along, first.x, first.y)
	if not _orders.has(key):
		var order: Array[Vector2i] = []
		for j in along + 1:
			for i in across + 1:
				order.append(Vector2i(i, j))
		order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - first).length_squared() < (b - first).length_squared())
		_orders[key] = order
	return _orders[key]

func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, search: float, most: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * search, at + Vector3.DOWN * search, 1, _skip))
	return hit.position.y if not hit.is_empty() and absf(hit.position.y - at.y) <= most else at.y

func _bodies() -> Array[RID]:
	var bodies: Array[RID] = []
	for group: StringName in [&"player", Enemy.TARGET_GROUP, LockOnComponent.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			if node is CollisionObject3D:
				bodies.append((node as CollisionObject3D).get_rid())
	return bodies

func _disc() -> Texture2D:
	return mark_texture(true, _half)

func _box() -> Texture2D:
	return mark_texture(false)

static func mark_texture(disc: bool, front_half: bool = false) -> Texture2D:
	var key := Vector2i(int(disc), int(front_half))
	if not _marks.has(key):
		_marks[key] = _paint(disc, front_half)
	return _marks[key]

## White area with a brighter rim; the marker's shader reads only the alpha and colors it
static func _paint(disc: bool, front_half: bool = false) -> Texture2D:
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := TEXTURE_SIZE / 2.0
	for y in TEXTURE_SIZE:
		Save.keep_drawing()
		for x in TEXTURE_SIZE:
			var inside: float
			if disc:
				var from_center := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
				inside = 1.0 - from_center
				if front_half:
					inside = minf(inside, (half - y - 0.5) / half)
			else:
				inside = minf(minf(x + 0.5, TEXTURE_SIZE - x - 0.5), minf(y + 0.5, TEXTURE_SIZE - y - 0.5)) / half
			var alpha := 0.0
			var soft := clampf(inside * half / 2.0, 0.0, 1.0)
			if inside > 0.0:
				alpha = lerpf(INSIDE_ALPHA, 1.0, clampf((RIM - inside) * half / 2.0 + 0.5, 0.0, 1.0))
				# Soft outer edge
				alpha *= soft
			image.set_pixel(x, y, Color(soft, soft, soft, alpha))
	return ImageTexture.create_from_image(image)

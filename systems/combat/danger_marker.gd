## Red area on the ground showing where a boss attack is about to land.
## Appears when the attack starts, fills outward and brightens until the hit,
## then fades once the hit window ends. Unblockable attacks show in a deeper crimson.
## Drawn with decals, so it lies on uneven terrain and never shows through walls.
## Its projection box stays shallow around the boss's feet so it can't paint a cave ceiling,
## and it fades out on steep faces so it doesn't climb walls or legs.
## Bosses get one as a child (Boss.marker) and call show_attack / show_strip / show_circle
## when an attack starts, and hide_marker when it ends early.
class_name DangerMarker
extends Node3D

const COLOR := Color(1.0, 0.07, 0.03)
const UNBLOCKABLE_COLOR := Color(0.8, 0.0, 0.3)
## Brightness of the whole area when the attack starts, and when the hit lands
const BASE_ALPHA_START := 0.3
const BASE_ALPHA_HIT := 0.6
## Brightness of the part that fills outward as the hit gets close
const FILL_ALPHA := 0.85
const EMISSION := 1.2
## Seconds it takes to fade out after the hit window
const FADE_TIME := 0.15
## Metres above and below the boss's feet the marker reaches, so it follows slopes
## but stays under ceilings
const MIN_DEPTH := 1.5
const MAX_DEPTH := 3.0
## Hides the marker on faces steeper than about 50 degrees
const NORMAL_FADE := 0.65
const TEXTURE_SIZE := 96
## Brighter rim, as a fraction of the texture
const RIM := 0.06
const INSIDE_ALPHA := 0.45

var _disc_texture: Texture2D
var _box_texture: Texture2D
var _base: Decal
var _fill: Decal
var _circle: bool = false
## Strip: width and length. Circle: radius in x
var _size: Vector2 = Vector2.ZERO
## Metres ahead of the boss the area starts (strip) or is centred (circle)
var _ahead: float = 0.0
var _step: float = 0.0
var _hit_start: float = 0.0
var _hit_end: float = 0.0
var _elapsed: float = 0.0
var _showing: bool = false
var _color: Color = COLOR

func _ready() -> void:
	_base = _make_decal()
	_fill = _make_decal()
	visible = false

## Shows the area the attack's hitbox will cover, timed to its hit window.
## follow false leaves the marker where it is now, for attacks that move the boss (a charge)
## rate speeds the timing up on top of the attack's own speed (a boss enraged at low health)
func show_attack(attack: BossAttack, follow: bool = true, rate: float = 1.0) -> void:
	var pace := attack.speed * rate
	var hit_start := attack.hit_start / pace
	var hit_end := attack.hit_end / pace
	if attack.area == BossAttack.Area.CIRCLE:
		show_circle(attack.center_ahead, attack.radius, hit_start, hit_end, follow, attack.unblockable)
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
	_step = step
	_place(_base, 1.0)

func pin(step: float = 0.0) -> void:
	if not _showing or top_level:
		return
	var at := global_transform
	top_level = true
	global_transform = at
	set_step(step)
	_update_look()

func hide_marker() -> void:
	if _showing and _elapsed < _hit_end:
		_hit_end = _elapsed

func is_showing() -> bool:
	return _showing

func _begin(hit_start: float, hit_end: float, follow: bool, unblockable: bool) -> void:
	_hit_start = maxf(hit_start, 0.0)
	_hit_end = maxf(hit_end, _hit_start)
	_elapsed = 0.0
	_step = 0.0
	_showing = true
	_color = UNBLOCKABLE_COLOR if unblockable else COLOR
	var owner_node := get_parent() as Node3D
	top_level = not follow
	if follow or owner_node == null:
		transform = Transform3D.IDENTITY
	else:
		global_transform = owner_node.global_transform
	var reach := _size.x if _circle else maxf(_size.x, _size.y)
	var depth := clampf(reach * 0.4, MIN_DEPTH, MAX_DEPTH)
	for decal in [_base, _fill]:
		decal.texture_albedo = _disc() if _circle else _box()
		decal.texture_emission = decal.texture_albedo
		decal.size.y = depth * 2.0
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
	_update_look()

func _update_look() -> void:
	var progress := 1.0 if _hit_start <= 0.0 else clampf(_elapsed / _hit_start, 0.0, 1.0)
	var fade := 1.0
	if _elapsed > _hit_end:
		fade = 1.0 - clampf((_elapsed - _hit_end) / FADE_TIME, 0.0, 1.0)
	_place(_fill, maxf(progress, 0.02))
	_base.modulate = Color(_color, lerpf(BASE_ALPHA_START, BASE_ALPHA_HIT, progress) * fade)
	_fill.modulate = Color(_color, FILL_ALPHA * fade)

## Sizes a decal to cover a fraction of the area: a smaller disc, or the strip's near part
func _place(decal: Decal, fraction: float) -> void:
	if _circle:
		var diameter := _size.x * 2.0 * fraction
		decal.size = Vector3(diameter, decal.size.y, diameter)
		decal.position = Vector3(0.0, 0.0, -(_ahead + _step))
	else:
		var length := (_size.y + _step) * fraction
		decal.size = Vector3(_size.x, decal.size.y, length)
		decal.position = Vector3(0.0, 0.0, -(_ahead + length / 2.0))

func _make_decal() -> Decal:
	var decal := Decal.new()
	decal.albedo_mix = 1.0
	decal.emission_energy = EMISSION
	decal.normal_fade = NORMAL_FADE
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	add_child(decal)
	return decal

func _disc() -> Texture2D:
	if _disc_texture == null:
		_disc_texture = _paint(true)
	return _disc_texture

func _box() -> Texture2D:
	if _box_texture == null:
		_box_texture = _paint(false)
	return _box_texture

## White area with a brighter rim; the decal's modulate makes it red
static func _paint(disc: bool) -> Texture2D:
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := TEXTURE_SIZE / 2.0
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var inside: float
			if disc:
				var from_center := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
				inside = 1.0 - from_center
			else:
				inside = minf(minf(x + 0.5, TEXTURE_SIZE - x - 0.5), minf(y + 0.5, TEXTURE_SIZE - y - 0.5)) / half
			var alpha := 0.0
			var soft := clampf(inside * half, 0.0, 1.0)
			if inside > 0.0:
				alpha = 1.0 if inside < RIM else INSIDE_ALPHA
				# Soft outer edge
				alpha *= soft
			image.set_pixel(x, y, Color(soft, soft, soft, alpha))
	return ImageTexture.create_from_image(image)

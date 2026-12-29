extends DangerMarker

const RING_TEXTURE := 256
const EDGE := 0.02

static var _rings: Dictionary[float, Texture2D] = {}

var _inner: float = 0.0
var _outer: float = 1.0
var _ring_texture: Texture2D

func show_ring(inner: float, outer: float, hit_start: float, hit_end: float) -> void:
	_inner = inner
	_outer = outer
	_ring_texture = ring_texture(inner / outer)
	show_circle(0.0, outer, hit_start, hit_end, true, true)

func _disc() -> Texture2D:
	return _ring_texture

func _place(part: Part, fraction: float) -> void:
	super._place(part, 1.0 if part == _base else lerpf(_inner / _outer, 1.0, fraction))

func _update_look() -> void:
	super._update_look()
	_fill.modulate.a *= clampf(_elapsed / maxf(_hit_start, 0.01), 0.0, 1.0) * 0.6
	_paint_sheet()

static func ring_texture(inner: float) -> Texture2D:
	inner = snappedf(inner, 0.0001)
	if not _rings.has(inner):
		_rings[inner] = _paint_ring(inner)
	return _rings[inner]

static func _paint_ring(inner: float) -> Texture2D:
	var image := Image.create(RING_TEXTURE, RING_TEXTURE, false, Image.FORMAT_RGBA8)
	var half := RING_TEXTURE / 2.0
	for y in RING_TEXTURE:
		Save.keep_drawing()
		for x in RING_TEXTURE:
			var away := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var inside := minf(1.0 - away, away - inner if inner > 0.0 else 1.0)
			var soft := clampf(inside * half, 0.0, 1.0)
			var alpha := lerpf(INSIDE_ALPHA, 1.0, clampf((EDGE - inside) * half / 2.0 + 0.5, 0.0, 1.0)) * soft
			image.set_pixel(x, y, Color(soft, soft, soft, alpha))
	return ImageTexture.create_from_image(image)

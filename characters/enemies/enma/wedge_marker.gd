extends "res://characters/enemies/cedar/ring_marker.gd"

const SOFT := 0.012

static var _wedges: Dictionary[Vector2, Texture2D] = {}

var _half_angle := PI / 8.0

func show_wedges(inner: float, outer: float, half_angle: float, seconds: float, linger: float) -> void:
	_inner = inner
	_outer = outer
	_half_angle = half_angle
	_ring_texture = wedge_texture(inner / outer, half_angle)
	show_circle(0.0, outer, seconds, seconds + linger, true, true)

static func wedge_texture(inner: float, half_angle: float) -> Texture2D:
	var key := Vector2(inner, half_angle)
	if not _wedges.has(key):
		_wedges[key] = _paint_wedges(inner, half_angle)
	return _wedges[key]

static func _paint_wedges(inner: float, half_angle: float) -> Texture2D:
	var image := Image.create(RING_TEXTURE, RING_TEXTURE, false, Image.FORMAT_RGBA8)
	var half := RING_TEXTURE / 2.0
	for y in RING_TEXTURE:
		Save.keep_drawing()
		for x in RING_TEXTURE:
			var at := Vector2(x + 0.5 - half, y + 0.5 - half) / half
			var away := at.length()
			var off := absf(atan2(at.x, absf(at.y)))
			var inside := minf(minf(1.0 - away, away - inner), sin(clampf(half_angle - off, -PI / 2.0, PI / 2.0)) * away)
			var soft := clampf(inside * half, 0.0, 1.0)
			var alpha := lerpf(INSIDE_ALPHA, 1.0, clampf((EDGE - inside) * half / 2.0 + 0.5, 0.0, 1.0)) * soft
			image.set_pixel(x, y, Color(soft, soft, soft, alpha))
	return ImageTexture.create_from_image(image)

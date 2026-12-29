extends Control

const INK := Color(0.035, 0.035, 0.045)
const CUT := 3.0
const DIAMOND := 6.5
const RIM := 2.0
const BURST := 0.6
const BURST_SIZE := 22.0

var borders: PackedFloat32Array = []
var drawn := 1.0:
	set(value):
		drawn = value
		queue_redraw()
var _bursts: Dictionary[int, float] = {}
var _health := 1.0


func set_health(fraction: float) -> void:
	for i in borders.size():
		if _health > borders[i] and fraction <= borders[i] and fraction > 0.0:
			_burst(i)
	if fraction != _health:
		_health = fraction
		queue_redraw()


func _burst(which: int) -> void:
	create_tween().tween_method(func(at: float) -> void:
		_bursts[which] = at
		queue_redraw(), 0.0, 1.0, BURST)


func _draw() -> void:
	for i in borders.size():
		if borders[i] > drawn:
			continue
		var x := roundf(size.x * borders[i])
		draw_rect(Rect2(x - CUT / 2.0, 0.0, CUT, size.y), INK)
		var at := Vector2(x, size.y)
		if _health > borders[i]:
			_diamond(at, DIAMOND + RIM, INK)
			_diamond(at, DIAMOND, Color.WHITE)
		elif _bursts.get(i, 1.0) < 1.0:
			var gone := ease(_bursts[i], 0.35)
			_diamond(at, lerpf(DIAMOND, BURST_SIZE, gone), Color(1.0, 1.0, 1.0, 1.0 - gone))


func _diamond(at: Vector2, reach: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2.UP * reach, at + Vector2.RIGHT * reach, at + Vector2.DOWN * reach, at + Vector2.LEFT * reach]), color)

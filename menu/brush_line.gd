## Thin brush stroke in place of a ruled line. Runs along its longer side and thins out at both ends
class_name BrushLine
extends Control

const THICK := 3.0
const STEP := 9.0

@export var color := Color(1, 1, 1, 0.3)

func _draw() -> void:
	var upright := size.y > size.x
	var length := maxf(size.x, size.y)
	var count := maxi(int(length / STEP), 4)
	var points := PackedVector2Array()
	for side: float in [-1.0, 1.0]:
		for i in count + 1:
			var part := float(i) / count if side < 0.0 else 1.0 - float(i) / count
			var along := part * length
			var thick := THICK * sqrt(sin(PI * clampf(part, 0.004, 0.996))) * (0.76 + 0.24 * sin(along * 0.071) * sin(along * 0.023 + side))
			points.append(Vector2(along - length / 2.0, side * thick / 2.0 + sin(along * 0.017) * 0.8))
	draw_set_transform(size / 2.0, PI / 2.0 if upright else 0.0)
	draw_colored_polygon(points, color)

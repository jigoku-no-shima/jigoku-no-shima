## Diamond with a line running left from it, for the mission tracker. Shadowed to read over the world
class_name TrackerMark
extends Control

const RADIUS := 4.0
## Space between the line's end and the diamond
const LINE_GAP := 6.0
const LINE_COLOR := Color(1, 1, 1, 0.85)
## Thickest part of the line, a brush stroke that thins out to the left
const BRUSH := 3.0
const SHADOW := Color(0, 0, 0, 0.5)
## How far a ring spreads, in diamond sizes
const RING_SPREAD := 3.4

## Full length of the line left of the diamond. 0 draws only the diamond
@export var line_length := 0.0:
	set(value):
		line_length = value
		queue_redraw()
## Part of the line drawn so far, 0 to 1
@export_range(0.0, 1.0) var grow := 1.0:
	set(value):
		grow = value
		queue_redraw()
## 0 is a hollow diamond, 1 a solid one
@export_range(0.0, 1.0) var fill := 0.0:
	set(value):
		fill = value
		queue_redraw()
## A ring spreading out and fading as this goes 0 to 1. Drawn only between
@export_range(0.0, 1.0) var ring := 0.0:
	set(value):
		ring = value
		queue_redraw()

func _draw() -> void:
	var center := Vector2(size.x - RADIUS - 1.0, size.y / 2)
	var length := line_length * grow
	if length >= 1.0:
		var right := center.x - RADIUS - LINE_GAP
		stroke(self, Vector2(right, center.y + 1.0), length, BRUSH + 1.5, SHADOW)
		stroke(self, Vector2(right, center.y), length, BRUSH, LINE_COLOR)
	draw_colored_polygon(StepMarker.diamond(center + Vector2(0, 1), RADIUS + 1.5), SHADOW)
	var points := StepMarker.diamond(center, RADIUS)
	if fill > 0.0:
		draw_colored_polygon(points, Color(1, 1, 1, fill))
	draw_polyline(points, Color.WHITE, 1.25, true)
	if ring > 0.0 and ring < 1.0:
		var spread := RADIUS * lerpf(1.0, RING_SPREAD, ease(ring, 0.4))
		draw_polyline(StepMarker.diamond(center, spread), Color(1, 1, 1, 0.85 * (1.0 - ring)), 1.5, true)

## Brush line running left from a point, thinning out
static func stroke(canvas: CanvasItem, from: Vector2, length: float, thick: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([from + Vector2(0, -thick * 0.2), from + Vector2(-length * 0.12, -thick * 0.5), from + Vector2(-length * 0.55, -thick * 0.28), from + Vector2(-length, 0), from + Vector2(-length * 0.6, thick * 0.3), from + Vector2(-length * 0.08, thick * 0.5)]), color)

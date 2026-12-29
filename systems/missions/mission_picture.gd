## Piece of the island painting around the place a mission is about, with a spirit light on it
extends Control

const ISLAND := preload("res://ui/travel/island.png")
const Island := preload("res://ui/travel/island_painting.gd")
const PLACES: Dictionary[StringName, Vector2] = {
	&"where_am_i": Vector2(196, 347),
	&"seek_the_elder": Vector2(268, 299),
	&"lost_kairi": Vector2(157, 225),
	&"kairis_flower": Vector2(157, 225),
	&"field_work": Vector2(328, 303),
	&"shore_pests": Vector2(76, 318),
	&"foul_water": Vector2(134, 313),
	&"sticky_situation": Vector2(157, 225),
	&"broken_twig": Vector2(268, 299),
	&"splinter": Vector2(238, 325),
	&"smithing_cube": Vector2(427, 204),
	&"find_joen": Vector2(330, 235),
	&"tetsus_charm": Vector2(330, 235),
	&"the_seal": Vector2(330, 235),
	&"warden": Vector2(427, 204),
	&"caged_spirits": Vector2(427, 204),
	&"the_summit": Vector2(347, 78),
	&"jigoku_no_shima": Vector2(347, 78),
	&"the_truth": Vector2(268, 299),
	&"lantern_night": Vector2(196, 347),
	&"the_boat": Vector2(200, 372),
}

@export var wide := 300.0

@onready var _painting: Control = $Painting

var _place := Island.PAINTED / 2.0

func _ready() -> void:
	_painting.draw.connect(_draw_painting)
	resized.connect(_fit)
	_fit()

func show_place(mission: StringName, clouds: PackedVector4Array) -> void:
	visible = PLACES.has(mission)
	_place = PLACES.get(mission, _place)
	var paint := _painting.material as ShaderMaterial
	paint.set_shader_parameter(&"here", _place)
	paint.set_shader_parameter(&"cloud_count", clouds.size())
	clouds.resize(Island.MAX_CLOUDS)
	paint.set_shader_parameter(&"clouds", clouds)
	_painting.queue_redraw()

func _fit() -> void:
	(material as ShaderMaterial).set_shader_parameter(&"size", size)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

func _draw_painting() -> void:
	var seen := Vector2(wide, wide * size.y / size.x)
	var corner := (_place - Vector2(seen.x * 0.62, seen.y * 0.5)).clamp(Vector2.ZERO, Island.PAINTED - seen)
	var texels := ISLAND.get_size() / Island.PAINTED
	_painting.draw_texture_rect_region(ISLAND, Rect2(Vector2.ZERO, size), Rect2(corner * texels, seen * texels))

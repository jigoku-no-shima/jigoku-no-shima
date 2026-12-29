extends Node3D

const SIGHT := 100.0
const NEAREST := 14.0
const FARTHEST := 32.0
const FADE := 0.12

@export var stock: ShopStock


func _ready() -> void:
	for part: GeometryInstance3D in find_children("*", "MeshInstance3D", true, false):
		var reach := clampf(part.get_aabb().get_longest_axis_size() * SIGHT, NEAREST, FARTHEST)
		part.visibility_range_end = reach
		part.visibility_range_end_margin = reach * FADE
		part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if to_local(part.global_position).z < 0.0:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Missions.changed.connect(_show_unlocked)
	_show_unlocked()


func _show_unlocked() -> void:
	var sold := stock.sell_rows().map(func(row: Dictionary) -> StringName: return row["item"].id)
	for good: Node3D in get_children():
		good.visible = StringName(String(good.name).to_snake_case()) in sold

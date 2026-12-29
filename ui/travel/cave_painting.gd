extends "res://ui/travel/island_painting.gd"

const CELLS := preload("res://ui/travel/cave_cells.png")
const CORNER := Vector2(195, 135)
const SCALE := 2.64
const RISE := 0.5
const FLOOR := 49.0
const ORIGIN := Vector2(186.7, 113.0)
const STRETCHES: Array[String] = ["mouth", "hall", "hall_way", "shrine", "shrine_steps", "columns", "crystal_way", "crystals", "prison_way", "prison", "long_steps", "gallery", "gallery_way", "hub", "hub_steps", "round_room", "garden", "gozu_steps", "gozu", "gozu_way", "fire_way", "way_out"]

@onready var exits: Control = $Exits

var _cells: Image = CELLS.get_image()
var _known: Array[String] = []
var _seen: Array[String] = []


static func cave_point(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z - (at.y - FLOOR) * RISE) - ORIGIN) * SCALE


func spot(at: Vector3) -> Vector2:
	return cave_point(at) * size / PAINTED


func explore(at: Vector3) -> void:
	var stretch := stretch_at(at)
	if stretch not in _known:
		_known.append(stretch)


func explore_all() -> void:
	_known.assign(STRETCHES)
	settle()


func stretch_at(at: Vector3) -> String:
	return _stretch(Vector2i((Vector2(at.x, at.z) - CORNER).floor()))


func knows(at: Vector3) -> bool:
	return stretch_at(at) in _known


func has_news() -> bool:
	return _seen.size() < _known.size()


func settle() -> void:
	_seen.assign(_known)


func show_known() -> void:
	paint.set_shader_parameter(&"seen", _shares(_seen))
	paint.set_shader_parameter(&"known", _shares(_known))
	for exit: Label in exits.get_children():
		exit.visible = _stretch(exit.get_meta(&"cell")) in _known


func pack() -> Array[String]:
	return _known.duplicate()


func unpack(saved: Variant) -> void:
	_known.clear()
	if saved is Array:
		for stretch in STRETCHES:
			if stretch in saved:
				_known.append(stretch)
	elif saved is String and not saved.is_empty():
		_unpack_cells(saved)
	settle()


func _unpack_cells(text: String) -> void:
	var count := _cells.get_width() * _cells.get_height()
	var size_wanted := ceili(count / 8.0)
	var bits := Marshalls.base64_to_raw(text).decompress(size_wanted, FileAccess.COMPRESSION_DEFLATE)
	if bits.size() != size_wanted:
		return
	for i in count:
		if bits[i >> 3] & (1 << (i & 7)):
			var stretch := _stretch(Vector2i(i % _cells.get_width(), floori(float(i) / _cells.get_width())))
			if stretch not in _known:
				_known.append(stretch)


func _stretch(cell: Vector2i) -> String:
	return STRETCHES[_cells.get_pixelv(cell.clamp(Vector2i.ZERO, _cells.get_size() - Vector2i.ONE)).r8]


func _shares(stretches: Array[String]) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	for stretch in STRETCHES:
		shares.append(1.0 if stretch in stretches else 0.0)
	return shares

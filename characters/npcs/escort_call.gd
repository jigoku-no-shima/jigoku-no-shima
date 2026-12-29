## Words of somebody far behind: at the edge of the screen while a bubble over the head cannot be read
class_name EscortCall
extends CanvasLayer

const CLOSE := 8.0
const EDGE := Vector2(130.0, 90.0)
const ABOVE_HOTBAR := 200.0
const FADE := 0.2
const FONT_SIZE := 22
const OUTLINE := 7

var npc: EscortNPC

var _label := Label.new()
var _left := 0.0


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", OUTLINE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.hide()
	add_child(_label)


func say(line: String, seconds: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or (npc.distance_to_player() < CLOSE and camera.is_position_in_frustum(npc.bubble.global_position)):
		_left = 0.0
		_label.hide()
		npc.bubble.say(line, seconds)
		return
	npc.bubble.hide_now()
	_label.text = line
	_label.reset_size()
	_label.modulate.a = 0.0
	_left = seconds


func is_showing() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	var player := npc.get_player() as Player
	var camera := get_viewport().get_camera_3d()
	if Dialogue.active or not npc.is_escorting() or player == null or camera != player.camera:
		_left = 0.0
	elif not get_tree().paused:
		_left -= delta
		_label.modulate.a = clampf(minf(_label.modulate.a + delta / FADE, _left / FADE), 0.0, 1.0)
		_label.position = _spot(camera, npc.bubble.global_position) - _label.size * 0.5
	_label.visible = _left > 0.0 and not get_tree().paused


func _spot(camera: Camera3D, at: Vector3) -> Vector2:
	var screen := _label.get_viewport_rect()
	var room := screen.grow_individual(-EDGE.x, -EDGE.y, -EDGE.x, -ABOVE_HOTBAR)
	if not camera.is_position_behind(at):
		return camera.unproject_position(at).clamp(room.position, room.end)
	var local := camera.global_transform.affine_inverse() * at
	return Vector2(room.get_center().x + clampf(local.x / maxf(local.z, 0.1), -1.0, 1.0) * room.size.x * 0.5, room.end.y)

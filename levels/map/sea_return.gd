## Going into the sea fades to black and puts the player back at their respawn point:
## the last shrine they prayed at, or where the game started if they haven't prayed at one
extends Node

@export var deep_below: float = 0.5
@export var fade_out_time: float = 0.25
@export var fade_in_time: float = 0.35

var _player: Player
var _returning := false
var _cover: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_cover = ColorRect.new()
	_cover.color = Color(0.0, 0.0, 0.0, 0.0)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_cover)


func _physics_process(_delta: float) -> void:
	if _returning:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	if not _player.is_alive():
		return
	var sea_level := (get_parent() as Node3D).global_position.y
	var at := _player.global_position
	if at.y < sea_level - deep_below:
		_send_back()


func _send_back() -> void:
	_returning = true
	var fade := create_tween()
	fade.tween_property(_cover, "color:a", 1.0, fade_out_time)
	fade.tween_callback(_move_player)
	fade.tween_property(_cover, "color:a", 0.0, fade_in_time)
	fade.tween_callback(func() -> void: _returning = false)


func _move_player() -> void:
	if not is_instance_valid(_player):
		return
	_player.velocity = Vector3.ZERO
	_player.global_position = _player.respawn_position()

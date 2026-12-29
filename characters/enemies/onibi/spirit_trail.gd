extends Node3D

const Ribbon := preload("res://assets/cave/spirit_ribbon.gd")
const LIFE := 0.5

var target: Node3D

var _ribbon: Ribbon

func _ready() -> void:
	_ribbon = Ribbon.new()
	_ribbon.life = LIFE
	_ribbon.width = 0.24
	_ribbon.step = 0.12
	_ribbon.redraw = 0.03
	add_child(_ribbon)

func _process(_delta: float) -> void:
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		global_position = target.global_position
		_ribbon.add_spot(global_position)
		return
	set_process(false)
	var tween := create_tween()
	tween.tween_interval(LIFE)
	tween.tween_callback(queue_free)

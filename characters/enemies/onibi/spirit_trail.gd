extends Node3D

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const COUNT := 26
const LIFE := 0.55

var target: Node3D

var _wisps: GPUParticles3D

func _ready() -> void:
	_wisps = Fx.wisps(COUNT, LIFE, 0.34, 0.1)
	add_child(_wisps)

func _process(_delta: float) -> void:
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		global_position = target.global_position
		return
	set_process(false)
	_wisps.emitting = false
	var tween := create_tween()
	tween.tween_interval(LIFE)
	tween.tween_callback(queue_free)

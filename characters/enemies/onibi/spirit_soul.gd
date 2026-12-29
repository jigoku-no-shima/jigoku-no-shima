extends Node3D

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const CLIMB := 1.9
const CLIMB_SECONDS := 1.3
const SWIRL := 0.22
const TRAIL_LIFE := 0.6

var source: Node3D
var delay := 0.5

var _start := Vector3.ZERO
var _look: ShaderMaterial
var _flame: MultiMeshInstance3D
var _trail: GPUParticles3D

func _ready() -> void:
	_look = Fx.flame_material(0.3, -0.27, 1.25)
	_look.set_shader_parameter(&"heat", 1.0)
	_look.set_shader_parameter(&"halo_radius", 0.5)
	_flame = Fx.cards(Fx.flame_quad(Vector2(1.3, 1.9), 0.45), _look, [Transform3D.IDENTITY])
	_flame.visible = false
	add_child(_flame)
	_trail = Fx.wisps(18, TRAIL_LIFE, 0.2, 0.06)
	add_child(_trail)
	_trail.emitting = false
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_break_free)
	tween.tween_method(_climb, 0.0, 1.0, CLIMB_SECONDS)
	tween.tween_callback(_trail.set_emitting.bind(false))
	tween.tween_interval(TRAIL_LIFE)
	tween.tween_callback(queue_free)

func _process(_delta: float) -> void:
	if is_instance_valid(source):
		global_position = source.global_position
	else:
		set_process(false)

func _break_free() -> void:
	set_process(false)
	_start = global_position
	_flame.visible = true
	_trail.emitting = true
	Fx.burst(get_parent(), _start, 1.1, 0.5, 4.0)

func _climb(progress: float) -> void:
	var up := 1.0 - (1.0 - progress) * (1.0 - progress)
	var angle := progress * TAU * 1.5
	global_position = _start + Vector3(sin(angle) * SWIRL * progress, up * CLIMB, (cos(angle) - 1.0) * SWIRL * progress)
	_flame.scale = Vector3.ONE * lerpf(1.0, 0.45, progress)
	_look.set_shader_parameter(&"strength", 1.0 - progress * progress)

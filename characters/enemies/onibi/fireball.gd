extends HitboxComponent

const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const Trail := preload("res://characters/enemies/onibi/spirit_trail.gd")
const SPARK := Color(0.6, 0.95, 1.0)
const SPARK_END := Color(0.15, 0.4, 1.0, 0.0)

@export var lifetime: float = 4.0
@export var world_mask: int = 1

var _velocity := Vector3.ZERO
var _ignore: Array[RID] = []
var _done := false

func launch(from: Vector3, velocity: Vector3, ignore: Array[RID]) -> void:
	global_position = from
	_velocity = velocity
	_ignore = ignore
	if velocity.length_squared() > 0.0001 and absf(velocity.normalized().y) < 0.99:
		look_at(from + velocity)
	var trail := Trail.new()
	trail.target = self
	get_parent().add_child(trail)
	trail.global_position = from

func _ready() -> void:
	super._ready()
	hit_landed.connect(_pop.unbind(2))
	hit_parried.connect(_pop.unbind(1))
	_dress()
	activate()

func _dress() -> void:
	for ball: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		ball.material_override = Fx.body_material(-0.15, 0.437)
	var tail := _flame(1.5, Vector2(1.3, 2.3), 0.45, -1)
	tail.set_shader_parameter(&"along_z", true)
	_flame(0.95, Vector2(1.6, 1.6), 0.15, 1)

func _flame(tall: float, size: Vector2, middle: float, end_on: int) -> ShaderMaterial:
	var look := Fx.flame_material(0.32, tall * -0.25 - 0.02, tall)
	look.set_shader_parameter(&"end_on", end_on)
	look.set_shader_parameter(&"push", 0.12)
	look.set_shader_parameter(&"halo", 0.25)
	look.set_shader_parameter(&"halo_radius", 0.6)
	look.set_shader_parameter(&"heat", 0.5)
	add_child(Fx.cards(Fx.flame_quad(size, middle), look, [Transform3D.IDENTITY]))
	return look

func _physics_process(delta: float) -> void:
	if _done:
		return
	lifetime -= delta
	var step := _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step, world_mask, _ignore)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		_pop()
		return
	if lifetime <= 0.0:
		_pop()
		return
	global_position += step

func _pop() -> void:
	if _done:
		return
	_done = true
	set_physics_process(false)
	deactivate()
	Sparks.burst(get_parent(), global_position, 24, 0.6, SPARK, SPARK_END, Vector3.ONE * 0.1, 2.0, 4.5, Vector3(0.0, -3.0, 0.0))
	Fx.burst(get_parent(), global_position, 0.7, 0.4, 3.0)
	queue_free()

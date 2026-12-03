extends HitboxComponent

const SPARK := Color(0.6, 0.95, 1.0)
const SPARK_END := Color(0.15, 0.4, 1.0, 0.0)

@export var lifetime: float = 4.0
@export var world_mask: int = 1

var _velocity := Vector3.ZERO
var _ignore: Array[RID] = []
var _done := false

func launch(from: Vector3, velocity: Vector3, shooter_stats: CharacterStats, ignore: Array[RID]) -> void:
	global_position = from
	_velocity = velocity
	_ignore = ignore
	(get_node(^"Stats") as StatsComponent).base_stats = shooter_stats
	if velocity.length_squared() > 0.0001 and absf(velocity.normalized().y) < 0.99:
		look_at(from + velocity)

func _ready() -> void:
	super._ready()
	hit_landed.connect(_pop.unbind(2))
	hit_parried.connect(_pop.unbind(1))
	activate()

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
	queue_free()

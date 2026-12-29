## Roots bursting up out of the ground in a ring, with dust and bits of earth flying,
## then sinking back and freeing themselves. Visual only.
## Cedar's own attacks grow their roots with RootField, which extends this.
class_name RootBurst
extends Node3D

const BARK := preload("res://assets/forest/cedar_spirit_cedar_spirit_bark.png")
const Spot := preload("res://systems/audio/spot_sound.gd")
const SOUND := preload("res://assets/sfx/enemies/roots_burst.wav")
const RootShape := preload("res://characters/enemies/cedar/root_shape.gd")
const WIDTH := 0.14
const ROOT_TINT := Color(1.0, 0.82, 0.66)
const GROUND_MASK := 1
## Metres above the ring the ground check starts, and how far down it looks
const PROBE_UP := 4.0
const PROBE_DOWN := 8.0
## Metres between roots around the ring
const SPACING := 2.8
const RISE_TIME := 0.14
const HOLD_TIME := 0.7
const SINK_TIME := 0.9

var radius: float = 8.0
var _exclude: Array[RID] = []
var _roots: Array[Node3D] = []

static func spawn(parent: Node, at: Vector3, ring_radius: float, exclude: Array[RID] = []) -> RootBurst:
	var burst := RootBurst.new()
	burst.radius = ring_radius
	burst._exclude = exclude
	parent.add_child(burst)
	burst.global_position = at
	burst._grow()
	Spot.play_at(parent, SOUND, at)
	return burst

static func bark() -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.albedo_texture = BARK
	look.albedo_color = ROOT_TINT
	look.uv1_scale = Vector3(1.0, 2.0, 1.0)
	look.roughness = 1.0
	return look

func _grow() -> void:
	var look := bark()
	var count := clampi(roundi(TAU * radius / SPACING), 8, 28)
	var turn := randf() * TAU
	for i in count:
		var angle := turn + TAU * i / count + randf_range(-0.12, 0.12)
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var spot := _ground_at(global_position + out * radius * randf_range(0.88, 1.04))
		_add_root(spot, out, look, randf_range(1.6, 2.6), randf_range(0.22, 0.36))
		if randi() % 2 == 0:
			_add_root(spot + out.rotated(Vector3.UP, PI / 2.0) * 0.35, out, look, randf_range(0.8, 1.3), randf_range(0.12, 0.18))
		GroundBurst.spawn(get_parent(), spot, 0.5, 0.0, 0.8)
	GroundBurst.spawn(get_parent(), global_position, radius * 0.35, radius * 0.25, 1.0)
	_rise()

func _rise() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	for root in _roots:
		var spike := root.get_child(0) as Node3D
		var height: float = spike.get_meta(&"height")
		tween.tween_property(spike, "position:y", height / 2.0, RISE_TIME).set_delay(randf() * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	tween.tween_interval(HOLD_TIME)
	tween.set_parallel(true)
	tween.chain()
	for root in _roots:
		var spike := root.get_child(0) as Node3D
		var height: float = spike.get_meta(&"height")
		tween.tween_property(spike, "position:y", -height / 2.0, SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.set_parallel(false)
	tween.tween_callback(queue_free)

## Tilted, tapering root that starts buried with its tip at the ground
func _add_root(spot: Vector3, out: Vector3, look: Material, height: float, thickness: float) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = spot
	var side := out.cross(Vector3.UP).normalized()
	# Leans the tip outward, away from the spirit
	pivot.global_basis = Basis(side, -deg_to_rad(randf_range(18.0, 38.0)))
	var spike := MeshInstance3D.new()
	spike.mesh = RootShape.pick()
	spike.scale = Vector3(thickness / WIDTH, height, thickness / WIDTH)
	spike.material_override = look
	spike.visibility_range_begin = 2.2
	spike.visibility_range_begin_margin = 0.5
	spike.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	spike.position.y = -height / 2.0
	spike.rotation.y = randf_range(-0.6, 0.6)
	spike.set_meta(&"height", height)
	pivot.add_child(spike)
	_roots.append(pivot)

func _ground_at(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * PROBE_UP, point + Vector3.DOWN * PROBE_DOWN, GROUND_MASK, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else point

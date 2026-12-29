extends State

const Puddle := preload("res://characters/enemies/akaname/akaname_puddle.gd")
const SpotSound := preload("res://systems/audio/spot_sound.gd")
const WORLD := 1
const ROOM := 1.35
const LOW := 0.45
const RIM := 0.15
const KNOCK := 3.4
const KNOCK_FRICTION := 7.0
const LANDS_AT := 0.62
const MELTS_AT := 1.05
const MELTS_LATER := 0.35
const PACES := Vector2(0.92, 1.1)
const LEVELS := 7.0
const LONGEST_FALL := 6.0

@export var thud_sound: AudioStream
@export var melt_sound: AudioStream
@export var sink_sound: AudioStream

var _age := 0.0
var _fallen := 0.0
var _melts_at := MELTS_AT
var _down := false
var _pace := 1.0
var _thudded := false
var _clip := &"moves/fall_back"
var _puddle: Puddle


func enter(_previous_state: State) -> void:
	actor.remove_from_group(LockOnComponent.GROUP)
	actor.set_deferred(&"collision_layer", 0)
	actor.hurtbox.set_deferred(&"monitorable", false)
	actor.hitbox.deactivate()
	actor.play_death_sounds()
	(actor.get_node(^"Head") as BoneShapes).active = false
	(actor.get_node(^"Mouth/Drool") as GPUParticles3D).emitting = false
	var player: Node3D = actor.get_player()
	var away: Vector3 = (actor.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0) if player != null else actor.global_basis.z
	away = away.normalized()
	_clip = &"moves/fall_back" if away.dot(actor.global_basis.z) >= 0.0 else &"moves/fall_front"
	actor.velocity = away * KNOCK + Vector3.UP * minf(actor.velocity.y, 0.0)
	if not actor.can_step_toward(away):
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
	if actor.is_on_floor():
		_fall(0.0)
	else:
		actor.play_anim(&"moves/flail")


func physics_update(delta: float) -> void:
	if _puddle != null:
		return
	actor.apply_gravity(delta)
	var keep := exp(-KNOCK_FRICTION * delta) if actor.is_on_floor() else 1.0
	actor.velocity.x *= keep
	actor.velocity.z *= keep
	actor.move_and_slide()
	_fallen = 0.0 if actor.is_on_floor() else _fallen + delta
	if _fallen > LONGEST_FALL:
		actor.queue_free()
		return
	if not _down:
		if actor.is_on_floor():
			_fall(LANDS_AT)
		return
	_age += delta * _pace
	_lie_on_ground(delta)
	if not _thudded and _age >= LANDS_AT and actor.is_on_floor():
		_thudded = true
		SpotSound.play_at(actor.get_parent(), thud_sound, actor.global_position, 30.0, -6.0, randf_range(1.15, 1.3))
	if _age >= _melts_at and actor.is_on_floor():
		_melt()


func _fall(from: float) -> void:
	_down = true
	_melts_at = MELTS_AT + randf() * MELTS_LATER
	_age = from
	if _in_tub():
		_age = LANDS_AT
		_melts_at = LANDS_AT + 0.1
		actor.velocity = Vector3.ZERO
		actor.play_anim(&"moves/crouch")
		return
	var ways := {&"moves/fall_back": actor.global_basis.z, &"moves/fall_front": -actor.global_basis.z}
	var other := &"moves/fall_front" if _clip == &"moves/fall_back" else &"moves/fall_back"
	if _room(ways[_clip]) < ROOM and _room(ways[other]) > _room(ways[_clip]):
		_clip = other
	_pace = randf_range(PACES.x, PACES.y)
	actor.play_anim(_clip, 0.15, _pace)
	actor.anim_player.seek(from)


func _in_tub() -> bool:
	return [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT].all(func(way: Vector3) -> bool: return _room(way, RIM) < ROOM)


func _room(way: Vector3, high := LOW) -> float:
	var from: Vector3 = actor.global_position + Vector3.UP * high
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * ROOM, WORLD, [actor.get_rid()])
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	return ROOM if hit.is_empty() or hit.collider is CharacterBody3D else from.distance_to(hit.position)


func _lie_on_ground(delta: float) -> void:
	if not actor.is_on_floor():
		return
	var model: Node3D = actor.get_node(^"akaname")
	var up: Vector3 = actor.global_basis.inverse() * actor.get_floor_normal()
	var goal := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, PI)
	model.basis = model.basis.orthonormalized().slerp(goal, 1.0 - exp(-LEVELS * delta))


func _melt() -> void:
	var skeleton: Skeleton3D = actor.get_node(^"akaname/Armature/Skeleton3D")
	_puddle = Puddle.new()
	actor.get_parent().add_child(_puddle)
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hips")).origin
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin
	_puddle.pour(hips, head, [actor.get_rid()])
	_puddle.swallow(actor, actor.eyes, skeleton)
	_puddle.sink_sound = sink_sound
	SpotSound.play_at(actor.get_parent(), melt_sound, actor.global_position, 25.0, -7.0, randf_range(0.62, 0.72))

## Takes the player out of a boss's scene and sets him down at a safe spot for when the fight goes on.
## He is hidden, stands idle, cannot be hurt and keeps all he holds and wears. However the scene ends he comes back:
## at the latest once no scene plays any more
extends Node

const GAPS: Array[float] = [6.0, 5.2, 6.8, 4.5]
const NEAREST := 4.0
const TURN := 20.0
const MERCY := 1.2
const LONGEST := 30.0
const HEAD := 1.0
const EYE := 1.5
const VIEW := 3.6
const ROOM := 0.3
const LIFT := 0.12
const STEEPEST := 0.85
const MOST_CLIMB := 2.5
const STILL: Array[String] = ["Attack", "Block", "Go", "Fly"]

var boss: Boss
var player: Player
var _cutscene: Cutscene
var _shown := false
var _time := 0.0


## Call it in the scene's first moment, just before the picture leaves the player's view.
## fits(spot: Vector3) -> bool refuses spots only this boss knows to be bad. Null without a living player
static func take(of: Boss, middle: Vector3, reach: float, fits := Callable()) -> Node:
	var who := of.get_player() as Player
	if who == null or not who.is_alive():
		return null
	var stage := new()
	stage.boss = of
	stage.player = who
	stage.process_mode = Node.PROCESS_MODE_ALWAYS
	stage._cutscene = of.get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	who.add_child(stage)
	stage._calm()
	who.global_position = find_spot(of, who, middle, reach, fits)
	stage.face_boss()
	who.hide()
	return stage


## From the boss toward the middle of his arena, so there is always room behind. Turns away from what stands there
static func find_spot(of: Boss, who: Player, middle: Vector3, reach: float, fits := Callable()) -> Vector3:
	var flat := Vector3(1.0, 0.0, 1.0)
	var way := (middle - of.global_position) * flat
	way = way.normalized() if way.length() > 1.0 else -of.global_basis.z
	for with_view: bool in [true, false]:
		for gap in GAPS:
			for i in 18:
				var turned := way.rotated(Vector3.UP, deg_to_rad(TURN * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0)))
				var spot := _ground(of, who, of.global_position + turned * gap)
				if spot == Vector3.INF or ((spot - middle) * flat).length() > reach or (fits.is_valid() and not fits.call(spot)):
					continue
				if _is_free(of, who, spot) and (not with_view or _has_view(of, who, spot, turned)):
					return spot
	var here := _ground(of, who, who.global_position)
	return here if here != Vector3.INF else who.global_position


static func _ground(of: Boss, who: Player, at: Vector3) -> Vector3:
	var hit := _ray(of, who, at + Vector3.UP * MOST_CLIMB, at + Vector3.DOWN * MOST_CLIMB)
	return hit.position + Vector3.UP * 0.05 if not hit.is_empty() and hit.normal.y > STEEPEST else Vector3.INF


static func _ray(of: Boss, who: Player, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, who.collision_mask, [of.get_rid(), who.get_rid()])
	return who.get_world_3d().direct_space_state.intersect_ray(query)


static func _is_free(of: Boss, who: Player, spot: Vector3) -> bool:
	if of.horizontal_distance_to(spot) < NEAREST:
		return false
	var body := who.get_node(^"CollisionShape3D") as CollisionShape3D
	var shape := (body.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	shape.radius += ROOM
	shape.height = maxf(shape.height, shape.radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = who.collision_mask
	query.exclude = [of.get_rid(), who.get_rid()]
	query.transform.origin = spot + Vector3.UP * (shape.height / 2.0 + LIFT)
	return who.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _has_view(of: Boss, who: Player, spot: Vector3, away: Vector3) -> bool:
	return _ray(of, who, spot + Vector3.UP * HEAD, of.global_position + Vector3.UP * HEAD).is_empty() \
			and _ray(of, who, spot + Vector3.UP * HEAD, spot + Vector3.UP * EYE + away * VIEW).is_empty()


func _calm() -> void:
	player.velocity = Vector3.ZERO
	player.state_machine.change_state(&"Idle")
	player.forget()
	player.hurtbox.spare(MERCY)
	for blend in STILL:
		player.anim_tree.set("parameters/%s/blend_amount" % blend, 0.0)
	player.anim_tree.set("parameters/Hurt/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_run_on(Node.PROCESS_MODE_ALWAYS)


## His body goes on moving in the pause, so he does not come back in the middle of a blow
func _run_on(mode: Node.ProcessMode) -> void:
	for part: Node in [player.anim_tree, player.moves, player.get_node(^"Armature/Skeleton3D")]:
		part.process_mode = mode


## He looks at the boss and the camera stands behind him
func face_boss() -> void:
	var toward := boss.global_position - player.global_position
	player.armature.rotation.y = player.yaw_toward(boss.global_position)
	player.spring_arm_pivot.rotation.y = atan2(-toward.x, -toward.z)
	player.spring_arm.rotation.x = player._spawn_facing.z
	player.reset_physics_interpolation()
	player.settle_camera()


## Call it just before Cutscene.cross_home. He stays unhurt until MERCY seconds after the pause ends
func bring_back() -> void:
	if _shown:
		return
	_shown = true
	if is_instance_valid(boss):
		face_boss()
	player.show()


func _process(delta: float) -> void:
	_time += delta
	player.hurtbox.spare(MERCY)
	if not _shown and (_time > LONGEST or _cutscene == null or not _cutscene.is_playing()):
		bring_back()
	if _shown and not get_tree().paused:
		queue_free()


func _exit_tree() -> void:
	player.show()
	_run_on(Node.PROCESS_MODE_INHERIT)

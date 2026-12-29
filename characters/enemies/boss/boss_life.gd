extends SkeletonModifier3D

const Steps := preload("res://characters/enemies/boss/boss_steps.gd")
const MIXAMO := {
	&"back": [&"mixamorig_Spine", &"mixamorig_Spine1", &"mixamorig_Spine2"],
	&"head": [&"mixamorig_Neck", &"mixamorig_Head"],
	&"hips": &"mixamorig_Hips",
	&"legs": [&"mixamorig_LeftUpLeg", &"mixamorig_LeftLeg", &"mixamorig_RightUpLeg", &"mixamorig_RightLeg"],
}
const LONGEST_STEP := 0.05
const EASE := 5.0
const SPRING := 8.5
const DAMP := 5.5
const INERTIA := 0.4
const MOST_LEAN := deg_to_rad(9.0)
const BLOW := 1.5
const FLINCH := 1.6
const FLINCH_REST := 0.35
const FULL_DAMAGE := 25.0
const LEANS_IN := 0.035
const TURN_EASE := 7.0
const LOOK_YAW := deg_to_rad(36.0)
const LOOK_DOWN := deg_to_rad(20.0)
const LOOK_EASE := 3.4
const NECK := 0.4
const BREATH := 3.3
const BREATHES := deg_to_rad(1.3)
const TIRED_BREATHES := deg_to_rad(3.2)
const SWAY := 5.3
const SHIFTS := 0.03
const TILTS := deg_to_rad(1.6)
const LOOMS_FROM := 3.6
const TO_IDLE := 0.35
const HERO_HEAD := 0.6

var boss: CharacterBody3D
var bend := Transform3D.IDENTITY
var strength := 1.0
var looms := 0.0
var looks := true
var _bones := {}
var _share := 0.0
var _lean := Vector2.ZERO
var _speed := Vector2.ZERO
var _moved := Vector3.ZERO
var _yaw := 0.0
var _turning := 0.0
var _look := Vector2.ZERO
var _breath := 0.0
var _clock := 0.0
var _striking := false
var _near := 0.0
var _flinch_in := 0.0


static func on(who: CharacterBody3D, skeleton: Skeleton3D, names := MIXAMO, first := false, how_much := 1.0) -> SkeletonModifier3D:
	var life := new()
	life.boss = who
	life.strength = how_much
	for part: StringName in names:
		var bones: Variant = names[part]
		life._bones[part] = bones.map(func(bone: StringName) -> int: return skeleton.find_bone(bone)) if bones is Array else skeleton.find_bone(bones)
	skeleton.add_child(life)
	if first:
		skeleton.move_child(life, 0)
	life.boss.stats.damaged.connect(life._on_damaged)
	return life


func _physics_process(delta: float) -> void:
	var state: StringName = boss.state_machine.current_state.name
	var free: bool = boss.is_alive() and boss.is_fighting() and not _in_scene()
	if free and state == &"Attack" and not boss.anim_player.is_playing():
		boss.play_anim(&"idle", TO_IDLE)
	var rests: bool = state in [&"Chase", &"Stunned"] or (state == &"Attack" and boss.anim_player.current_animation in [&"idle", &"idle3", &"idle_drag"])
	_share = lerpf(_share, 1.0 if free and rests else 0.0, 1.0 - exp(-EASE * delta))
	_flinch_in -= delta
	var moved := boss.get_real_velocity() * Vector3(1.0, 0.0, 1.0)
	var jerk := boss.global_basis.inverse() * (moved - _moved)
	_moved = moved
	var strikes: bool = boss.hitbox.monitoring
	if free and not strikes:
		_speed += Vector2(jerk.z, -jerk.x) * INERTIA
	var turned := angle_difference(_yaw, boss.global_rotation.y) / delta
	_yaw = boss.global_rotation.y
	_turning = lerpf(_turning, clampf(turned, -6.0, 6.0) if free else 0.0, 1.0 - exp(-TURN_EASE * delta))
	if _striking and not strikes and free:
		_speed.x += BLOW
	_striking = strikes
	_near = lerpf(_near, _share * (1.0 - smoothstep(LOOMS_FROM, LOOMS_FROM * 1.8, boss.distance_to_player())), 1.0 - exp(-LOOK_EASE * delta))
	_look = _look.lerp(_wanted_look() if free and state != &"Stunned" else Vector2.ZERO, 1.0 - exp(-LOOK_EASE * delta))


func _in_scene() -> bool:
	var scene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	return boss.is_changing() or (scene != null and scene.is_playing())


func _on_damaged(amount: float) -> void:
	if _flinch_in > 0.0:
		return
	_flinch_in = FLINCH_REST
	var away: Vector3 = boss.global_basis.inverse() * (boss.global_position - boss.hurtbox.last_hit_from)
	var push := Vector2(-away.z, away.x).normalized() * FLINCH * clampf(amount / FULL_DAMAGE, 0.35, 1.0)
	_speed += push


func _wanted_look() -> Vector2:
	var hero: Node3D = boss.get_player()
	if hero == null:
		return Vector2.ZERO
	var skeleton := get_skeleton()
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(_bones[&"head"][-1]).origin
	var way := boss.global_basis.inverse() * (hero.global_position + Vector3.UP * HERO_HEAD - head)
	var flat := Vector2(way.x, way.z).length()
	return Vector2(clampf(atan2(-way.x, -way.z), -LOOK_YAW, LOOK_YAW) if looks else 0.0, clampf(atan2(-way.y, flat), -LOOK_DOWN, LOOK_DOWN))


func _process_modification_with_delta(delta: float) -> void:
	delta = minf(delta, LONGEST_STEP)
	_clock += delta
	_speed -= (_lean * SPRING * SPRING + _speed * DAMP) * delta
	_lean = (_lean + _speed * delta).limit_length(MOST_LEAN)
	var skeleton := get_skeleton()
	var into := skeleton.global_basis.orthonormalized().inverse() * boss.global_basis
	var tired: float = 1.0 - boss.stats.current_health / boss.stats.get_stat(StatNames.MAX_HEALTH)
	_breath += delta * TAU / (BREATH * (1.0 - 0.35 * tired))
	var still := _share * (1.0 - clampf(_moved.length(), 0.0, 1.0))
	var sway := sin(_clock * TAU / SWAY) * 0.7 + sin(_clock * TAU / SWAY * 0.43 + 1.0) * 0.3
	var back: Array = _bones[&"back"]
	var top: int = back[-1]
	var was := skeleton.get_bone_global_pose(top)
	if _bones.has(&"legs"):
		_shift_weight(skeleton, into, sway * SHIFTS * still)
	var pitch := _lean.x + looms * _near + lerpf(BREATHES, TIRED_BREATHES, tired) * sin(_breath) * _share
	var roll := _lean.y + (-sway * TILTS * still - clampf(_turning * LEANS_IN, -0.09, 0.09) * _share)
	for bone: int in back:
		_turn(skeleton, bone, into * Basis(Vector3.LEFT, pitch * strength / back.size()) * Basis(Vector3.FORWARD, roll * strength / back.size()) * into.inverse())
	bend = skeleton.get_bone_global_pose(top) * was.affine_inverse()
	var head: Array = _bones[&"head"]
	for i in head.size():
		var part := NECK if i == 0 else 1.0 - NECK
		_turn(skeleton, head[i], into * Basis(Vector3.UP, _look.x * part) * Basis(Vector3.LEFT, (_look.y - (_lean.x + looms * _near) * strength * 0.6) * part) * into.inverse())


func _turn(skeleton: Skeleton3D, bone: int, by: Basis) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = by * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _shift_weight(skeleton: Skeleton3D, into: Basis, aside: float) -> void:
	var legs: Array = _bones[&"legs"]
	var hips := skeleton.get_bone_global_pose(_bones[&"hips"])
	var foot := skeleton.get_bone_children(legs[1])[0]
	var high := absf((into.inverse() * (hips.origin - skeleton.get_bone_global_pose(foot).origin)).y)
	if high < 0.1:
		return
	hips.origin += into * Vector3.RIGHT * aside * high
	skeleton.set_bone_global_pose(_bones[&"hips"], hips)
	for thigh: int in [legs[0], legs[2]]:
		_turn(skeleton, thigh, into * Basis(Vector3.BACK, -atan(aside)) * into.inverse())

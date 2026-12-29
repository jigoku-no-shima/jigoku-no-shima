class_name PlayerMoves
extends Node

const SPEEDS: Array[float] = [1.5, 3.0, 7.5]
const STRIDES: Array[float] = [0.95, 1.6, 3.5]
const CYCLE := 32.0 / 60.0
const FAR_TURN := deg_to_rad(125.0)
const MAX_LEAN := deg_to_rad(11.0)
const LEAN_PER_PUSH := deg_to_rad(0.42)
const SKID_SPEED := 5.0
const LEAP_SPEED := 5.0
const HARD_LANDING := 8.0
const STEEP := 0.3
const SLIDES_FOR := 0.15
const FIGHT_TIME := 5.0
const PLANT_TIME := 0.2
const FILM_POSE := &"idle"
const WAKE := &"moves/wake"
const TAKES_UP := 1.0
const FIDGETS: Array[StringName] = [&"moves/look_around", &"moves/shoulders"]
const FIDGET_FADE := 0.6
const FALLS_AT := 0.36
const DROPS_FOR := 0.22
const PACE_EASE := 30.0
const GROUND_REACH := 2.0
const MOVING: Array[StringName] = [&"Walk", &"Run", &"Block", &"Talk"]

@export var player: Player
@export var skeleton: Skeleton3D
@export var gaze: PlayerGaze
@export var dust: FootDust

var _tree: AnimationTree
var _rest: Transform3D
var _phase := 0.3
var _way := Vector2.UP
var _spot := Vector2.UP
var _go := 0.0
var _pace := 0.0
var _air := 0.0
var _fight := 0.0
var _carry := 0.0
var _fight_left := 0.0
var _drop_time := 0.0
var _slide_left := 0.0
var _fall_speed := 0.0
var _last_velocity := Vector3.ZERO
var _lean := Vector3.ZERO
var _act: StringName = &""
var _act_left := 0.0
var _act_side: StringName = &"A"
var _act_tween: Tween
var _fidget_in := 8.0
var _turned_ago := 1.0
var _set: StringName = &"moves"
var _dropped: Dictionary[Node3D, Transform3D] = {}


func _ready() -> void:
	await player.ready
	_tree = player.anim_tree
	_rest = skeleton.transform
	player.state_machine.state_changed.connect(_on_state_changed)
	player.hurtbox.hit_received.connect(_on_hit)
	player.respawned.connect(wake)
	player.equipment.equipment_changed.connect(_make_room)
	_make_room()


func _process(delta: float) -> void:
	if _tree == null or delta <= 0.0 or player.is_hit_stopped():
		return
	var state := player.state_machine.current_state.name
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var local := flat.rotated(Vector3.UP, -player.armature.global_rotation.y)
	_walk(state, flat.length(), Vector2(local.x, -local.z), delta)
	_fly(state, flat.length(), delta)
	_stand(state, delta)
	_tilt(state, local, delta)
	_act_left -= delta
	if not _dropped.is_empty() and player.is_alive() and (_act != WAKE or _act_left < TAKES_UP):
		_take_weapons_back()
	if _act != &"" and _act_left <= 0.0 and state != &"Dead":
		stop(FIDGET_FADE if _act == FILM_POSE or _act in FIDGETS else 0.14)


func play(clip: StringName, fade: float) -> void:
	var tree := _tree.tree_root as AnimationNodeBlendTree
	var running := _act != &"" or float(_tree.get("parameters/Act/blend_amount")) > 0.05
	_act_side = &"B" if _act_side == &"A" else &"A"
	(tree.get_node(StringName("Act" + _act_side)) as AnimationNodeAnimation).animation = _roomy(clip)
	(tree.get_node(&"ActSwap") as AnimationNodeTransition).xfade_time = fade if running else 0.0
	_tree.set("parameters/ActSwap/transition_request", _act_side)
	_act = clip
	_act_left = player.anim_player().get_animation(clip).length - 0.1
	_blend_act(1.0, fade)


func stop(fade: float) -> void:
	if _act == &"":
		return
	_act = &""
	_blend_act(0.0, fade)


func dodge(way: Vector3) -> void:
	var local := way.rotated(Vector3.UP, -player.armature.global_rotation.y)
	if absf(local.x) > absf(local.z):
		play(&"moves/dodge_r" if local.x > 0.0 else &"moves/dodge_l", 0.035)
	else:
		play(&"moves/dodge_f" if local.z < 0.0 else &"moves/dodge_b", 0.035)
	if player.is_on_floor():
		dust.puff(dust.foot("r" if local.x < 0.0 else "l"), 7, 0.2, 0.5, -way)
	create_tween().tween_callback(_plant.bind("l" if local.x < 0.0 else "r", way)).set_delay(PLANT_TIME)


func _plant(side: String, way: Vector3) -> void:
	if player.is_on_floor():
		dust.puff(dust.foot(side), 5, 0.18, 0.4, way)


## Everyday clips hold the arms further out while something thick is worn
func _make_room(_slot: StringName = &"", _item: EquipmentData = null) -> void:
	var weapon := player.equipment.get_equipped(&"both_hands")
	_set = &"moves"
	if weapon != null and weapon.attach_point == &"waist_left":
		_set = &"moves_katana"
	elif player.equipment.get_equipped(&"waist_right") != null:
		_set = &"moves_torch"
	elif player.equipment.get_equipped(&"chest") != null:
		_set = &"moves_armor"
	var tree := _tree.tree_root as AnimationNodeBlendTree
	for name in tree.get_node_list():
		var node := tree.get_node(name)
		if node is AnimationNodeAnimation:
			_refit(node)
		elif node is AnimationNodeBlendSpace2D:
			for point in (node as AnimationNodeBlendSpace2D).get_blend_point_count():
				_refit((node as AnimationNodeBlendSpace2D).get_blend_point_node(point))


func _refit(node: AnimationNodeAnimation) -> void:
	var clip := _roomy(node.animation)
	if node.animation != clip:
		node.animation = clip


func _roomy(clip: StringName) -> StringName:
	if not String(clip).begins_with("moves"):
		return clip
	var file := String(clip).get_file()
	var wide := StringName("%s/%s" % [_set, file])
	return wide if player.anim_player().has_animation(wide) else StringName("moves/" + file)


func leave_film() -> void:
	play(FILM_POSE, 0.0)
	_act_left = 0.25
	_tree.set("parameters/Act/blend_amount", 1.0)


func _blend_act(amount: float, seconds: float) -> void:
	if _act_tween != null:
		_act_tween.kill()
	_act_tween = create_tween()
	_act_tween.tween_property(_tree, "parameters/Act/blend_amount", amount, seconds)


func _walk(state: StringName, speed: float, local: Vector2, delta: float) -> void:
	_pace = lerpf(_pace, speed, 1.0 - exp(-PACE_EASE * delta))
	_go = lerpf(_go, clampf(_pace / SPEEDS[0], 0.0, 1.0), 1.0 - exp(-25.0 * delta))
	if speed > 0.3:
		_way = local / speed
	var ring := 1.0
	var stride := STRIDES[0]
	for i in 2:
		ring += clampf(inverse_lerp(SPEEDS[i], SPEEDS[i + 1], _pace), 0.0, 1.0)
		stride += (STRIDES[i + 1] - STRIDES[i]) * clampf(inverse_lerp(SPEEDS[i], SPEEDS[i + 1], speed), 0.0, 1.0)
	_spot = _spot.lerp(_way * ring, 1.0 - exp(-18.0 * delta))
	if _go < 0.05:
		_phase = 0.3
	var before := _phase
	_phase += speed / stride * delta
	if (state in MOVING or state == &"Drink") and player.is_on_floor() and floorf(_phase * 2.0) > floorf(before * 2.0):
		player._play_step()
		if state == &"Run":
			dust.puff(dust.foot("r" if _phase >= 1.0 else "l"), 3, 0.16, 0.3, player.armature.global_basis.z)
	_phase = fposmod(_phase, 1.0)
	_tree.set("parameters/Move/blend_position", _spot)
	_tree.set("parameters/MoveSeek/seek_request", _phase * CYCLE)
	_tree.set("parameters/CarrySeek/seek_request", _phase * CYCLE)
	_tree.set("parameters/Go/blend_amount", _go)
	_turned_ago += delta
	var wanted := player.get_move_direction()
	if state in [&"Walk", &"Run"] and speed > 2.2 and _turned_ago > 0.45 and not player.lock_on.is_locked() and wanted != Vector3.ZERO:
		if absf(angle_difference(player.armature.rotation.y, player.yaw_toward(player.global_position + wanted))) > FAR_TURN:
			_turned_ago = 0.0
			play(&"moves/turn", 0.05)
			_skid()


func _fly(state: StringName, speed: float, delta: float) -> void:
	var up := player.velocity.y
	_slide_left -= delta
	if state == &"Fall" and up > -HARD_LANDING and player.is_on_wall() and player.get_wall_normal().y > STEEP:
		_slide_left = SLIDES_FOR
	var slides := _slide_left > 0.0
	_drop_time = 0.0 if slides or player.is_on_floor() else _drop_time + delta
	var flying := state == &"Jump" or (state == &"Fall" and not slides and (_drop_time > 0.1 or _air > 0.3))
	if flying:
		_fall_speed = -up
	_air = lerpf(_air, 1.0 if flying else 0.0, 1.0 - exp((-28.0 if flying else -22.0) * delta))
	_tree.set("parameters/Fly/blend_amount", _air)
	if flying:
		_tree.set("parameters/Air/blend_position", Vector2(clampf(speed / LEAP_SPEED, 0.0, 1.0), clampf(up / 4.5, -2.2, 1.0)))


func _stand(state: StringName, delta: float) -> void:
	_fight_left -= delta
	if state == &"Attack" or state == &"Hurt":
		_fight_left = FIGHT_TIME
	var ready := state == &"Block" or player.lock_on.is_locked() or (_fight_left > 0.0 and state != &"Talk" and not player.is_holding())
	_fight = lerpf(_fight, 1.0 if ready else 0.0, 1.0 - exp((-16.0 if state == &"Block" else -7.0) * delta))
	_tree.set("parameters/Ready/blend_amount", _fight)
	var item := player.equipment.get_equipped(&"right_hand")
	var armed := item != null and item.category == ItemData.Category.WEAPON and state != &"Block"
	_carry = lerpf(_carry, _go if armed else 0.0, 1.0 - exp(-14.0 * delta))
	_tree.set("parameters/Carry/blend_amount", _carry)
	if state != &"Idle" or ready or _go > 0.1:
		_fidget_in = randf_range(6.0, 12.0)
	_fidget_in -= delta
	if _fidget_in <= 0.0:
		_fidget_in = randf_range(9.0, 16.0)
		play(FIDGETS.pick_random(), FIDGET_FADE)


func _tilt(state: StringName, local: Vector3, delta: float) -> void:
	var push := ((player.velocity - _last_velocity) / delta).rotated(Vector3.UP, -player.armature.global_rotation.y)
	_last_velocity = player.velocity
	var goal := Vector3.ZERO
	if state in MOVING and local.length() > 1.0:
		goal = Vector3(push.z, 0.0, -push.x) * LEAN_PER_PUSH
	_lean = _lean.lerp(goal.limit_length(MAX_LEAN), 1.0 - exp(-9.0 * delta))
	skeleton.transform = Transform3D(Basis.from_euler(_lean), Vector3.ZERO) * _rest
	gaze.follow(player, state == &"Idle" or state in MOVING, _act != &"", delta)


func _skid() -> void:
	if player.is_on_floor():
		var ahead := Vector3(player.velocity.x, 0.0, player.velocity.z).normalized()
		dust.puff(dust.foot("l"), 5, 0.2, 0.38, ahead)
		dust.puff(dust.foot("r"), 4, 0.18, 0.34, ahead)


func _drop_weapons(seconds: float) -> void:
	for grip: Node3D in [player.equipment.weapon_grip, player.equipment.left_weapon_grip]:
		if grip == null:
			continue
		for model: Node3D in grip.find_children("*", "Node3D", false, false):
			if model.is_visible_in_tree() and not _dropped.has(model):
				_dropped[model] = model.transform
				var from := model.global_transform
				var to := _on_ground(model)
				model.top_level = true
				model.create_tween().tween_method(func(part: float) -> void: model.global_transform = from.interpolate_with(to, part), 0.0, 1.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _on_ground(model: Node3D) -> Transform3D:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var size := model.global_basis.get_scale()
	var long := model.global_basis.y.slide(Vector3.UP)
	long = (long if long.length() > 0.1 * size.y else player.armature.global_basis.x).normalized()
	var tip := _ground(model.global_position + long * box.end.y * size.y)
	var butt := _ground(model.global_position + long * box.position.y * size.y)
	long = butt.direction_to(tip)
	var side := long.cross(Vector3.UP).normalized()
	var up := side.cross(long)
	var thin := box.size.x < box.size.z
	var turned := Basis(up, long, -side) if thin else Basis(side, long, up)
	var low := box.position.x * size.x if thin else box.position.z * size.z
	var at := butt - long * box.position.y * size.y - up * low
	return Transform3D(turned * Basis.from_scale(size), at)


func _ground(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, player.global_position.y + GROUND_REACH * 0.5, at.z), at + Vector3.DOWN * GROUND_REACH, player.collision_mask, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else Vector3(at.x, player.global_position.y, at.z)


func _take_weapons_back() -> void:
	for model: Variant in _dropped:
		if is_instance_valid(model):
			var from: Transform3D = model.global_transform
			var hold := _dropped[model]
			var lift: Tween = model.create_tween()
			lift.tween_method(func(part: float) -> void: model.global_transform = from.interpolate_with(model.get_parent().global_transform * hold, part), 0.0, 1.0, DROPS_FOR)
			lift.tween_callback(func() -> void:
				model.top_level = false
				model.transform = hold)
	_dropped.clear()


func wake() -> void:
	play(WAKE, 0.0)
	for model: Variant in _dropped:
		if is_instance_valid(model):
			model.top_level = false
			model.transform = _dropped[model]
	_dropped.clear()
	_lay_beside.call_deferred()
	_tree.set("parameters/Act/blend_amount", 1.0)


func _lay_beside() -> void:
	var size := player.armature.scale
	player.armature.scale = Vector3.ONE
	_drop_weapons(0.01)
	player.armature.scale = size


func _on_state_changed(previous: State, now: State) -> void:
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if previous.name == &"Fall" and _air > 0.5 and now.name in [&"Idle", &"Walk", &"Run"]:
		_land(now.name, speed)
	elif previous.name == &"Run" and now.name == &"Idle" and speed > SKID_SPEED:
		play(&"moves/stop", 0.06)
		_skid()
	elif now.name == &"Attack":
		stop(0.06)
	elif now.name == &"Dead":
		play(&"moves/die", 0.05)
		create_tween().tween_callback(_drop_weapons.bind(DROPS_FOR)).set_delay(FALLS_AT)
	elif now.name not in [&"Idle", &"Dodge"] and _act != &"moves/turn" and not (_act == &"moves/wake" and now.name == &"Talk"):
		stop(0.1)


func _land(state: StringName, speed: float) -> void:
	if state != &"Idle":
		_phase = 0.0
		play(&"moves/land_run" if speed > LEAP_SPEED else &"moves/land_jog", 0.04)
	else:
		play(&"moves/land_hard" if _fall_speed > HARD_LANDING else &"moves/land", 0.04)
	var hard := _fall_speed > HARD_LANDING
	dust.puff(player.global_position, 12 if hard else 6, 0.26 if hard else 0.18, 0.4 if hard else 0.3, Vector3.ZERO, 0.22 if hard else 0.14)


func _on_hit(_damage: float) -> void:
	if player.is_blocking and player.is_alive():
		play(&"moves/guard_hit", 0.02)

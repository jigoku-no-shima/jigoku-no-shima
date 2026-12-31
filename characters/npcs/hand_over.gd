## A villager brings out a lantern on his last line, then the hero takes it from his hands or off the counter
extends Node3D

const ACTS := preload("res://ui/ending/lantern_give.res")
const SOUNDS := preload("res://ui/ending/lantern_sounds.tres")
const HandLantern := preload("res://ui/ending/hand_lantern.gd")
const Hands := preload("res://characters/npcs/lantern_hands.gd")
const TalkScene := preload("res://systems/talk/talk_scene.gd")
const TakeAct := preload("res://characters/player/take_act.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const TAKE := &"hero_take"
const TOOLS: Array[StringName] = [&"tool.l", &"tool.r", &"line", &"float"]
const WARM := Color(1.0, 0.66, 0.34)
const BRING := 0.35
const COMES := 0.7
const BEHIND := Vector3(0.3, 0.3, 0.24)
const FADE := 0.3
const APART := 0.8
const SHORT_STEP := 0.6
const LONGEST_WALK := 1.7
const NPC_STEP := 0.35
const STEP := 0.4
const STRETCH := 0.05
const TOO_FAR := 0.12
const HIGHEST_STEP := 0.45
const AROUND: Array[float] = [30.0, -30.0, 60.0, -60.0, 90.0, -90.0]
const GRIP := 0.26
const HALF_PAPER := 0.188
const PALM_ROOM := 0.028
const FIST_ROOM := 0.042
const BACK := 0.036
const HEAR := 12.0
const TURN_TO := 0.45
const LOOK_AT := 0.55
const SEEN_FROM_SIDE := 0.55
const EYE_TURNS: Array[float] = [0.0, 45.0, -45.0, 75.0, -75.0]
const READY := 0.12
const PUTS := Vector2(1.6, 2.45)
const GONE := 2.68
const KNOB := 0.03
const PUT_TURN := deg_to_rad(95.0)
const DARK := 0.25
const ROUND: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0, 100.0, -100.0, 125.0, -125.0, 150.0, -150.0, 180.0]
const SAME_FLOOR := 0.25

## A free lane over the counter from the merchant's place: aside, height, where he stands, front edge
const COUNTERS: Dictionary[StringName, Vector4] = {
	&"yohei": Vector4(0.07, 0.45, 0.16, 0.95),
	&"mitsu": Vector4(0.24, 0.45, 0.25, 1.04),
	&"genzo": Vector4(0.1, 0.45, 0.2, 1.02),
}
const COUNTER_FROM := 0.95
const COUNTER_SIDE := 1.3
const COUNTER_HERO := 0.33
const COUNTER_REST := 0.13
const COUNTER_PUT := 0.35
const COUNTER_FOLLOW := 0.12
const COUNTER_GIVE := 0.62
const COUNTER_LIFTS := Vector2(0.12, 0.36)
const COUNTER_STEPS := Vector2(0.26, 0.54)
const COUNTER_CROSSES := Vector2(0.46, 0.76)
const COUNTER_LANDS := Vector2(0.68, 0.92)
const COUNTER_REGRIPS := Vector2(0.97, 1.1)
const COUNTER_SLIDES := Vector2(1.12, 1.75)
const COUNTER_LETS_GO := Vector2(1.36, 1.66)
const COUNTER_BACK := Vector2(1.6, 1.95)
const COUNTER_ALONE := 2.1
const COUNTER_CARRY := 0.3
const COUNTER_GRIP := Vector2(0.05, 0.08)
const COUNTER_BEHIND := Vector2(0.03, 0.13)
const COUNTER_HIGHER := 0.03
const COUNTER_ELBOWS := Vector2(1.0, 0.8)
const COUNTER_NPC_ELBOWS := Vector2(1.0, -0.3)
const COUNTER_PACE := 0.5
const COUNTER_AFTER := 0.75
const COUNTER_PUT_LEAN := deg_to_rad(6.0)
const COUNTER_PUSH_LEAN := deg_to_rad(28.0)
const COUNTER_LEAN := deg_to_rad(11.0)
const COUNTER_TOES := 0.06
const COUNTER_ABOVE := 0.08
const COUNTER_READY := Vector2(0.24, 0.05)
const COUNTER_ARC := 0.05
const COUNTER_HOLD := Vector2(0.33, 0.05)
## Someone with a thing in front of him hands it over beside it, this many degrees to the side
const BESIDE: Dictionary[StringName, float] = {&"tetsu": 88.0}
const BESIDE_EYE := Vector3(0.0, 0.75, 1.75)

var _npc: NPC
var _act: TakeAct
var _pose := Hands.new()
var _lantern: Node3D
var _light := OmniLight3D.new()
var _size := HandLantern.SIZE
var _put_down: Array[Node3D] = []
var _time := 0.0
var _brought := 0.0
var _walked := 0.0
var _giving := false
var _over := false
var _step := Vector3.ZERO
var _step_from := 0.0
var _step_to := STEP
var _on_counter := false
var _through_air := false
var _together := false
var _looks: Array[ShaderMaterial] = []
var _put_from := Vector3.INF
var _put_side := 1.0
var _palms: Array[Vector3] = []
var _grips: Array[Vector3] = []
var _hold_at := Vector3.ZERO
var _rides := Vector3.ZERO
var _mine := Vector3.ZERO
var _his := Vector3.ZERO
var _way := Vector3.BACK
var _in_mine := Vector3.ZERO
var _in_his := Vector3.ZERO
var _camera: Camera3D
var _camera_from: Transform3D
var _camera_to: Transform3D


static func can(npc: NPC) -> bool:
	return npc.gestures != null and ACTS.has_animation(String(npc.npc_id) + "_give")


func bring(npc: NPC) -> void:
	_npc = npc
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	npc.add_child(self)
	global_transform = Transform3D.IDENTITY
	var skeleton := npc.gestures.get_skeleton()
	for tool: Node3D in skeleton.find_children("*", "Node3D", true, false):
		var holder := tool as BoneAttachment3D
		if tool.visible and (String(tool.name).begins_with("cane") or (holder != null and StringName(holder.bone_name) in TOOLS)):
			_put_down.append(tool)
	_pose.clip = ACTS.get_animation(String(npc.npc_id) + "_hold")
	_pose.influence = 0.0
	skeleton.add_child(_pose)
	skeleton.move_child(_pose, npc.gestures.get_index())
	npc.gestures.hands_full = true
	_size = HandLantern.size_for(npc.npc_id)
	_looks = HandLantern.looks()
	_lantern = HandLantern.make(_size, _looks)
	add_child(_lantern)
	_light.light_color = WARM
	_light.omni_range = 1.8
	_light.light_energy = 0.0
	_light.position.y = 0.16
	_lantern.add_child(_light)
	skeleton.skeleton_updated.connect(_note_mine)
	_play(SOUNDS.bring, -8.0)


## The hero steps up and takes it. done is called when both have their hands free again
func give(player: Player, done: Callable) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_giving = true
	_time = 0.0
	_pose.reach = 0.0
	_pose.share = [1.0, 1.0]
	_light.light_energy = 0.35
	_npc.gestures.stop()
	_pose.influence = 1.0
	_pose.clip = ACTS.get_animation(String(_npc.npc_id) + "_give")
	if player.is_holding():
		player.drop_held_item()
	_act = TakeAct.begin(player, TAKE, _npc.global_position) as TakeAct
	_act._lock = GONE
	_act.hands_free.connect(_end.bind(done), CONNECT_ONE_SHOT)
	player.get_node(^"Armature/Skeleton3D").skeleton_updated.connect(_note_his)
	_act.at(&"touch", _play.bind(SOUNDS.take, -6.0))
	_play(SOUNDS.cloth, -7.0)
	var spot := _place_for(player)
	_start_camera(spot)
	if _flat(spot - player.global_position).length() > SHORT_STEP or _on_counter:
		_act.arrived.connect(_meet.bind(player, Vector3.ZERO), CONNECT_ONE_SHOT)
		_act.walk_to(spot)
	else:
		_meet(player, _flat(spot - player.global_position))


## Where the hero stands to take it: at the counter, beside what is in the way, or straight ahead
func _place_for(player: Player) -> Vector3:
	var home := Transform3D(Basis(Vector3.UP, _npc.home_yaw), _npc.home_position)
	var seen := home.affine_inverse() * player.global_position
	if COUNTERS.has(_npc.npc_id) and seen.z > COUNTER_FROM and absf(seen.x) < COUNTER_SIDE:
		var at := home * Vector3(COUNTERS[_npc.npc_id].x, seen.y, COUNTERS[_npc.npc_id].w + COUNTER_HERO)
		_on_counter = _way_is_free(player, at)
		return at if _on_counter else player.global_position
	var from := _flat(player.global_position - _npc.global_position)
	var way := from.normalized() if from.length() > 0.05 else _npc.global_basis.z.normalized()
	if BESIDE.has(_npc.npc_id) and absf(atan2(seen.x, seen.z)) < deg_to_rad(BESIDE[_npc.npc_id]):
		var side := signf(seen.x) if absf(seen.x) > 0.01 else 1.0
		for turn: float in [side, -side]:
			var at := home * (Basis(Vector3.UP, turn * deg_to_rad(BESIDE[_npc.npc_id])) * Vector3(0.0, 0.0, APART))
			if _flat(at - player.global_position).length() < LONGEST_WALK:
				return at
	var straight := _npc.global_position + way * APART
	if _way_is_free(player, straight):
		return straight
	for turn in AROUND:
		var at := _npc.global_position + way.rotated(Vector3.UP, deg_to_rad(turn)) * APART
		if _flat(at - player.global_position).length() < LONGEST_WALK and _way_is_free(player, at):
			return at
	var step := _flat(straight - player.global_position)
	return player.global_position + step * _free_part(player, step)


func _way_is_free(player: Player, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, 1, [player.get_rid(), _npc.get_rid()])
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	if ground.is_empty() or absf(ground["position"].y - player.global_position.y) > HIGHEST_STEP:
		return false
	return _free_part(player, (ground["position"] as Vector3) - player.global_position) > 0.97


func _flat(way: Vector3) -> Vector3:
	return way * Vector3(1.0, 0.0, 1.0)


func _free_part(body: CharacterBody3D, step: Vector3) -> float:
	if step.length() < 0.01:
		return 1.0
	var hit := KinematicCollision3D.new()
	if not body.test_move(body.global_transform.translated(Vector3.UP * 0.12), step, hit):
		return 1.0
	return hit.get_travel().length() / step.length()


func _meet(player: Player, hero_step: Vector3) -> void:
	_time = minf(_time, READY)
	_step_from = _time
	var hero := player.global_position + hero_step
	var line := _flat(_npc.global_position - hero)
	_way = line.normalized() if line.length() > 0.05 else -_npc.global_basis.z.normalized()
	_act.step(hero_step)
	if _on_counter:
		_meet_at_counter(hero)
		return
	_step = -_way * clampf(line.length() - APART, 0.0, NPC_STEP)
	_step *= _free_part(_npc, _step)
	_find_meeting(hero, _npc.global_position + _step)
	if _through_air and not _together:
		_bring_together(player)


## A short dark moment, then both stand where they can reach each other
func _bring_together(player: Player) -> void:
	_together = true
	var spot := _spot_beside(player)
	if spot == Vector3.INF:
		return
	_act.waits = true
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.modulate.a = 0.0
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dark)
	var tween := create_tween()
	tween.tween_property(dark, ^"modulate:a", 1.0, DARK)
	tween.tween_callback(_stand_together.bind(player, spot))
	tween.tween_interval(0.1)
	tween.tween_callback(func() -> void: _act.waits = false)
	tween.tween_property(dark, ^"modulate:a", 0.0, DARK)
	tween.tween_callback(layer.queue_free)
	_act.hands_free.connect(tween.kill)
	_act.hands_free.connect(layer.queue_free)


func _stand_together(player: Player, spot: Vector3) -> void:
	_npc.global_position = _npc.home_position
	_npc.rotation.y = _npc.home_yaw if COUNTERS.has(_npc.npc_id) else _npc.yaw_to(spot)
	_npc.reset_physics_interpolation()
	player.global_position = spot
	player.velocity = Vector3.ZERO
	_act._yaw = player.yaw_toward(_npc.global_position)
	player.armature.rotation.y = _act._yaw
	player.reset_physics_interpolation()
	player.settle_camera()
	_on_counter = COUNTERS.has(_npc.npc_id)
	_meet(player, Vector3.ZERO)
	_npc._place_camera()
	_camera.queue_free()
	_start_camera(spot)
	_camera.global_transform = _camera_to
	_camera_from = _camera_to


func _spot_beside(player: Player) -> Vector3:
	var home := Transform3D(Basis(Vector3.UP, _npc.home_yaw), _npc.home_position)
	if COUNTERS.has(_npc.npc_id):
		return _floor_at(player, home * Vector3(COUNTERS[_npc.npc_id].x, 0.0, COUNTERS[_npc.npc_id].w + COUNTER_HERO))
	var free: Array[Vector3] = []
	var turns := ROUND.duplicate() if not BESIDE.has(_npc.npc_id) else [BESIDE[_npc.npc_id], -BESIDE[_npc.npc_id]]
	for turn: float in turns:
		var spot := _floor_at(player, home * (Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0.0, 0.0, APART)))
		if spot == Vector3.INF or absf(spot.y - home.origin.y) > SAME_FLOOR:
			continue
		_way = _flat(home.origin - spot).normalized()
		_find_meeting(spot, home.origin)
		if not _through_air:
			free.append(spot)
	_through_air = true
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(player.global_position) < b.distance_to(player.global_position))
	return free[0] if not free.is_empty() else Vector3.INF


func _floor_at(player: Player, at: Vector3) -> Vector3:
	var skip: Array[RID] = [player.get_rid(), _npc.get_rid()]
	var space := get_world_3d().direct_space_state
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 1.2, 1, skip))
	if ground.is_empty():
		return Vector3.INF
	var body := player.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.transform = Transform3D(Basis.IDENTITY, (ground["position"] as Vector3) + Vector3.UP * 0.06) * body.transform
	query.collision_mask = 1
	query.exclude = skip
	return ground["position"] if space.intersect_shape(query, 1).is_empty() else Vector3.INF


func _meet_at_counter(hero: Vector3) -> void:
	var home := Transform3D(Basis(Vector3.UP, _npc.home_yaw), _npc.home_position)
	var spot := COUNTERS[_npc.npc_id]
	_way = -home.basis.z
	_step = _flat(home * Vector3(spot.x, 0.0, spot.z) - _npc.global_position)
	var ahead := _step.project(_way)
	_step -= ahead
	_step = _step * _free_part(_npc, _step) + ahead * _free_part(_npc, ahead)
	_through_air = false
	_his = home * Vector3(spot.x, spot.y, spot.w - COUNTER_REST)
	_mine = home * Vector3(spot.x, spot.y, spot.z + COUNTER_PUT)
	_hold_at = Vector3(hero.x, _mine.y + COUNTER_HOLD.y, hero.z) + _way * COUNTER_HOLD.x
	_rides = _lifted()
	_step_from = COUNTER_STEPS.x
	_step_to = COUNTER_STEPS.y
	var hands := _act.hands()
	hands.lean = COUNTER_LEAN
	hands.toes = COUNTER_TOES
	hands.elbows = COUNTER_ELBOWS
	_pose.elbows = COUNTER_NPC_ELBOWS
	_act.pace = COUNTER_PACE
	_act.holds = true


func _span(times: Vector2) -> float:
	return smoothstep(times.x, times.y, _time)


func _lifted() -> Vector3:
	var ahead := _npc.global_position - _way * COUNTER_CARRY
	return Vector3(ahead.x, _mine.y + COUNTER_ABOVE, ahead.z)


func _slid() -> float:
	var part := clampf(inverse_lerp(COUNTER_SLIDES.x, COUNTER_SLIDES.y, _time), 0.0, 1.0)
	return (1.0 - pow(1.0 - part, 2.0)) * smoothstep(0.0, 0.3, part)


func _put_on_counter() -> void:
	var above := Vector3.UP * COUNTER_ABOVE
	var way := _mine.distance_to(_his) * _slid()
	var away := _span(COUNTER_LETS_GO)
	var lifted := _lifted()
	_rides = lifted.lerp(_mine + above, _span(COUNTER_CROSSES)) - above * _span(COUNTER_LANDS) - _way * way
	var held := (_rides + _way * maxf(way - COUNTER_FOLLOW, 0.0)).lerp(lifted + above, away)
	_pose.reach = _span(COUNTER_LIFTS) * (1.0 - _span(COUNTER_BACK))
	_pose.lean = lerpf(COUNTER_PUT_LEAN * _span(COUNTER_CROSSES), COUNTER_PUSH_LEAN, smoothstep(0.1, 0.5, _slid())) * (1.0 - away)
	var grip := COUNTER_GRIP.lerp(COUNTER_BEHIND, _span(COUNTER_REGRIPS))
	var half := _way.cross(Vector3.UP) * (grip.x + _palm_room() * (1.0 + sin(PI * _span(COUNTER_REGRIPS)) + 2.0 * away))
	var middle := held + Vector3.UP * (GRIP * _size + COUNTER_HIGHER * _span(COUNTER_REGRIPS)) + _way * grip.y
	_pose.goals = [middle + half, middle - half]


func _find_meeting(hero: Vector3, villager: Vector3) -> void:
	var mine := _reach_in(_pose.clip)
	var his := _reach_in(ACTS.get_animation(TAKE))
	var between := _flat(villager - hero).length()
	var more := (between - mine.z - his.z) * 0.5
	_through_air = more > STRETCH + TOO_FAR * 0.5
	more = clampf(more, -0.2, STRETCH)
	_mine = villager + Vector3.UP * mine.y - _way * (mine.z + more)
	_his = hero + Vector3.UP * his.y + _way * (his.z + more)
	var middle := (_mine.y + _his.y) * 0.5
	_mine.y = clampf(middle, _mine.y - 0.12, _mine.y + 0.08)
	_his.y = clampf(middle, _his.y - 0.1, _his.y + 0.14)
	_through_air = _through_air or absf(_mine.y - _his.y) > TOO_FAR or not (_is_clear(_mine) and _is_clear(_his))


func _is_clear(spot: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.5, 0.4) * _size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(Vector3.UP, atan2(_way.x, _way.z)), spot + Vector3.UP * box.size.y * 0.5)
	query.collision_mask = 1
	query.exclude = [_npc.get_rid(), _act.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _reach_in(clip: Animation) -> Vector3:
	return clip.position_track_interpolate(clip.find_track(^"Lantern", Animation.TYPE_POSITION_3D), clip.get_marker_time(&"taken"))


func _process(delta: float) -> void:
	_time += delta * _pace()
	_brought += delta
	if not _giving:
		_bring_out()
		return
	if _over:
		_pose.time = minf(_time, _pose.clip.length)
		_step_back()
		return
	Dialogue.hide_prompt()
	_camera.global_transform = _camera_from.interpolate_with(_camera_to, smoothstep(0.0, TURN_TO, _time + _walked))
	if _act.is_walking():
		_walked += delta
		_time = minf(_time, READY)
		_pose.time = _time
		return
	_pose.time = minf(_time, _pose.clip.length)
	if _on_counter:
		_put_on_counter()
	else:
		_pose.reach = smoothstep(0.1, 0.55, _time) * (1.0 - smoothstep(0.98, 1.2, _time))
		_pose.goals = _palms_at(_mine, _way, _palm_room() * (1.0 + 2.0 * smoothstep(0.92, 1.0, _time)))
	var hands := _act.hands()
	hands.reach = smoothstep(0.35, 0.84, _act.time)
	var held := _his
	var room := FIST_ROOM
	if _on_counter:
		hands.reach = smoothstep(0.12, 0.42, _act.time)
		room *= 1.8 - 0.8 * smoothstep(0.7, 0.86, _act.time)
		_act.pace = COUNTER_PACE if _act.time < _act.mark(&"taken") else COUNTER_AFTER
		_act.holds = _time < COUNTER_ALONE
		held = _over_edge(smoothstep(0.42, 0.84, _act.time)).lerp(_hold_at, smoothstep(1.0, 1.45, _act.time)) + Vector3.UP * 0.05 * sin(PI * smoothstep(0.95, 1.45, _act.time))
		hands.lean = COUNTER_LEAN * (1.0 - smoothstep(1.0, 1.45, _act.time))
		hands.toes = COUNTER_TOES * (1.0 - smoothstep(1.05, 1.5, _act.time))
	else:
		hands.reach *= 1.0 - smoothstep(1.0, 1.32, _act.time)
	hands.goals = _palms_at(held, -_way, room)
	if _put_from != Vector3.INF:
		_put_away(hands)


func _over_edge(over: float) -> Vector3:
	var hero := _act.player.global_position
	var ready := Vector3(hero.x, _mine.y + COUNTER_READY.y, hero.z) + _way * COUNTER_READY.x
	return ready.lerp(_his, over) + Vector3.UP * COUNTER_ARC * sin(PI * over)


func _putting() -> float:
	return smoothstep(PUTS.x, PUTS.y, _act.time)


## Hangs from the hero's far hand, down only once it is clear of a counter
func _put_place(put: float) -> Vector3:
	var turn := PUT_TURN * smoothstep(0.3, 1.0, put)
	var hero := _act.player.armature.global_basis.orthonormalized()
	var path := _act.player.global_position + hero * Vector3(_put_side * sin(turn) * 0.34, 0.0, -cos(turn) * 0.3)
	var place := _put_from.lerp(path, smoothstep(0.3, 0.6, put))
	place.y = lerpf(_put_from.y, _act.player.global_position.y + 0.1, smoothstep(0.55, 1.0, put))
	return place


func _knob() -> Vector3:
	return Vector3.UP * (HandLantern.HANG * _size + KNOB)


## The far hand goes up to the knob on top, then the other one lets go
func _put_away(hands: Hands) -> void:
	var put := _putting()
	var far := 1 if _put_side > 0.0 else 0
	var place := _put_place(put)
	var up := smoothstep(0.0, 0.35, put)
	var top := _knob()
	var over := _grips[far] * Vector3(1.25, 0.0, 1.25) + top
	hands.reach = 1.0
	hands.share[far] = 1.0
	hands.share[1 - far] = 1.0 - smoothstep(0.35, 0.7, put)
	hands.goals[far] = place + _grips[far].lerp(over, up).lerp(over.lerp(top, up), up)
	hands.goals[1 - far] = place + _grips[1 - far]
	_act.player.get_node(^"Armature/Skeleton3D/Hands").sides = {Hands.SIDES[far]: &"pinch" if put > 0.15 else &"relaxed", Hands.SIDES[1 - far]: &"relaxed"}
	var dim := smoothstep(PUTS.y - 0.05, GONE - 0.02, _act.time)
	_looks[-1].set_shader_parameter(&"strength", HandLantern.GLOWS * (1.0 - dim))
	_light.light_energy = 0.35 * (1.0 - dim)
	for mesh: MeshInstance3D in _lantern.find_children("*", "MeshInstance3D", true, false):
		mesh.transparency = smoothstep(0.3, 1.0, dim)


func _step_back() -> void:
	_pose.influence = move_toward(_pose.influence, 0.0, get_process_delta_time() / FADE)
	_npc.gestures.open_hands(_pose.influence)
	if _pose.influence < 0.4:
		_take_tools()
	if _pose.influence <= 0.0 and not is_instance_valid(_act):
		queue_free()


func _pace() -> float:
	return COUNTER_GIVE if _on_counter and _giving and not _over and not _act_walks() else 1.0


func _physics_process(delta: float) -> void:
	if _giving and not _over and _time >= _step_from and _time < _step_to and not _act.is_walking():
		_npc.move_and_collide(_step * delta * _pace() / (_step_to - _step_from))


func _bring_out() -> void:
	var out := smoothstep(0.0, BRING, _time)
	_pose.influence = out
	_pose.time = fposmod(_time, _pose.clip.length)
	_npc.gestures.open_hands(out)
	var come := _come()
	_pose.share = [1.0, 0.0]
	_pose.reach = 1.0 - smoothstep(0.7, 1.0, come)
	var half := _npc.global_basis.x.normalized() * (HALF_PAPER * _size + _palm_room())
	_pose.goals[0] = _path(come) + Vector3.UP * GRIP * _size + half
	_light.light_energy = 0.35 * smoothstep(0.2, 1.0, come)
	if _time > 0.1:
		for tool in _put_down:
			tool.hide()


func _palm_room() -> float:
	return PALM_ROOM - (HandLantern.THIN_HANDS.get(_npc.npc_id, 0.0) as float)


func _come() -> float:
	return smoothstep(0.0, COMES, _brought)


## From behind his back, round his left side, to the front
func _path(come: float) -> Vector3:
	var turn := PI * (1.0 - come)
	var by := _size / HandLantern.SIZE
	return _npc.global_transform * (Vector3(sin(turn) * BEHIND.x, BEHIND.y + 0.12 * come, cos(turn) * BEHIND.z) * by)


## Palms on both sides of a lantern, seen by someone whose back is that way
func _palms_at(lantern: Vector3, home: Vector3, room: float) -> Array[Vector3]:
	var left := home.cross(Vector3.UP)
	var half := HALF_PAPER * _size + room
	var middle := lantern + Vector3.UP * GRIP * _size + home * BACK
	return [middle + left * half, middle - left * half]


func _note_mine() -> void:
	_in_mine = _between(_pose.palms())
	_carry()


func _note_his() -> void:
	if is_instance_valid(_act) and _act.hands() != null:
		_palms = _act.hands().palms()
		_in_his = _between(_palms)
		_carry()


func _carry() -> void:
	var held := _in_mine - Vector3.UP * GRIP * _size * _lantern.scale.y
	if is_instance_valid(_act) and _in_his != Vector3.ZERO:
		var passed := smoothstep(0.86, 1.0, _act.time)
		held = held.lerp(_rides, _span(COUNTER_LIFTS)) if _on_counter else held.lerp(_mine, smoothstep(0.45, 0.8, _time))
		held = held.lerp(_in_his - Vector3.UP * GRIP * _size, passed)
		if _act.time >= PUTS.x:
			if _put_from == Vector3.INF:
				_put_from = held
				_grips = [_palms[0] - held, _palms[1] - held]
				var to_eye := _camera.global_position - _act.player.global_position
				_put_side = -signf(to_eye.dot(_act.player.armature.global_basis.x)) if to_eye != Vector3.ZERO else 1.0
			var hangs := _palms[1 if _put_side > 0.0 else 0] - _knob()
			held = _put_place(_putting()).lerp(hangs, smoothstep(0.35, 0.5, _putting()))
	elif _over:
		_lantern.hide()
	_lantern.global_position = _path(_come()).lerp(held, smoothstep(0.55, 1.0, _come()))
	_lantern.global_rotation = Vector3(0.0, atan2(_way.x, _way.z) if _giving and not _act_walks() else _npc.global_rotation.y, 0.0)


func _act_walks() -> bool:
	return is_instance_valid(_act) and _act.is_walking()


func _between(palms: Array[Vector3]) -> Vector3:
	return (palms[0] + palms[1]) * 0.5


func _start_camera(hero: Vector3) -> void:
	_camera = _npc.dialogue_camera.duplicate() as Camera3D
	add_child(_camera)
	_camera_from = _npc.dialogue_camera.global_transform
	var middle := (_npc.global_position + hero) * 0.5 + Vector3.UP * LOOK_AT
	if BESIDE.has(_npc.npc_id):
		_camera_to.origin = middle + Basis(Vector3.UP, _npc.home_yaw) * BESIDE_EYE
		_camera_to = _camera_to.looking_at(middle)
	else:
		_camera_to = Transform3D(_camera_from.basis, _eye_for(hero, middle)).looking_at(middle)
	_camera.global_transform = _camera_from
	_camera.current = true


## The talk's own view, or turned until the hero's back no longer covers the lantern
func _eye_for(hero: Vector3, middle: Vector3) -> Vector3:
	var usual := _camera_from.origin - middle
	var line := _flat(hero - _npc.global_position).normalized()
	for turn in EYE_TURNS:
		var eye := usual.rotated(Vector3.UP, deg_to_rad(turn))
		if absf(line.cross(_flat(eye).normalized()).y) < SEEN_FROM_SIDE:
			continue
		var query := PhysicsRayQueryParameters3D.create(middle, middle + eye * 1.15, 1, [_npc.get_rid(), _act.player.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty() and _sees_both(middle + eye, hero):
			return middle + eye
	return _camera_from.origin


func _sees_both(eye: Vector3, hero: Vector3) -> bool:
	if not is_instance_valid(_npc._scene):
		return true
	for face: Vector3 in [TalkScene.head_of(_npc), hero + TalkScene.HERO_HEAD]:
		if _npc._scene.view.is_blocked(eye, face):
			return false
	return true


func _take_tools() -> void:
	for tool in _put_down:
		if is_instance_valid(tool):
			tool.show()
	_put_down.clear()


func _play(sound: AudioStream, loudness: float) -> void:
	if sound != null:
		Spot.play_at(_npc, sound, _npc.global_position + Vector3.UP * 0.6, HEAR, loudness)


func _end(done: Callable) -> void:
	_over = true
	_free_fingers()
	_npc.gestures.hands_full = false
	done.call()


func _free_fingers() -> void:
	_act.player.get_node(^"Armature/Skeleton3D/Hands").sides = {}


func _exit_tree() -> void:
	if is_instance_valid(_pose):
		_pose.queue_free()
	if is_instance_valid(_act):
		_free_fingers()
	_take_tools()

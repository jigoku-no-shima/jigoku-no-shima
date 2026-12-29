## The scene that ends a boss fight: he falls in his own way, his item flies up and the hero catches it.
## The item is in the bag before it starts, so nothing in here gives or saves anything.
## Each boss has a script of his own that says what he does, where the camera looks and what flies.
class_name BossEnding
extends Node3D

const LastBlow := preload("res://characters/enemies/boss/last_blow.gd")
const CatchAct := preload("res://characters/player/catch_act.gd")
const CATCH_SOUND := preload("res://assets/sfx/world/chest_payoff.wav")
const GRAB_SOUND := preload("res://assets/sfx/player/grab.wav")
const MELT := 0.22
const HOME := 0.4
const HOLD_BODY := 1000.0
const FLOOR_REACH := 6.0
const LEVEL := 0.7
const CAMERA_BALL := 0.25
const EDGE := 0.8
const OFFER_AHEAD := 0.28
const OFFER_HIGH := 0.53
const OFFER_TILT := deg_to_rad(14.0)
const OFFER_RISE := 0.05
const DIP := 0.07
const PALM_WIDE := 0.034
const PALM_BACK := 0.055
const PALM_FRONT := 0.1
const PALM_BEHIND := 0.012
const HAT_ROOM := 0.15
const HAT_RISE := 0.13
const TURNS: Array[float] = [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, PI]
const SIDES: Array[float] = [0.6, -0.6, 0.35, -0.35, 0.95, -0.95, 1.4, -1.4, 0.1]

## Seconds of the whole scene, up to the melt back to the player's view
var length := 4.8
## How far from the boss the hero stands
var stand := 3.8
## When the item leaves the boss, when it hangs highest, when the hero has it
var rip_at := 1.5
var top_at := 2.35
var catch_at := 2.9
## The picture changes from the boss to the hero
var cut_at := 2.2
## Seconds the body stays after the scene
var after := 1.2
var glow := Color(1.0, 0.75, 0.4)

var boss: Boss
var player: Player
var cutscene: Cutscene
var act: HandAct
var item: Node3D
var time := 0.0

## From the boss to the hero, along the ground
var way := Vector3.BACK
var _begun := false
var _playing := false
var _over := false
var _beats: Array = []
var _barrier: ArenaBarrier
var _side := 1.0
var _hero_side := 1.0
var _light: OmniLight3D
var _key: OmniLight3D
var _shine: MeshInstance3D
var _sparks: CPUParticles3D
var _carried: CarryItem
var _blow: LastBlow
var _under: Array[float] = [0.0, 0.0]


func begin(of: Boss) -> void:
	boss = of
	player = boss.get_player() as Player
	cutscene = boss.get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if player == null or not player.is_alive() or cutscene == null or cutscene.is_playing():
		queue_free()
		return
	name = &"BossEnding"
	process_mode = Node.PROCESS_MODE_ALWAYS
	boss.get_parent().add_child(self)
	Missions.set_process(false)
	boss._update_fight_music()
	_keep_body(HOLD_BODY)
	_barrier = boss.barrier if is_instance_valid(boss.barrier) and boss.barrier.is_up() else null
	if _barrier != null:
		_barrier.set_physics_process(false)
	player.stats.died.connect(_give_up)
	_blow = LastBlow.new()
	_blow.finished.connect(cutscene.play_now.bind(_start, _skip))
	_blow.begin(boss)


## What the boss does. Called once, with everybody in place
func _prepare() -> void:
	pass


## The thing that flies, in the size the hero holds it
func _make_item() -> Node3D:
	return Node3D.new()


func _item_start() -> Vector3:
	return boss.global_position + Vector3.UP * 1.5


## Its turn in the air. At catch_at and after it is IDENTITY
func _item_turn(_moment: float) -> Basis:
	return Basis.IDENTITY


func _item_sole() -> Vector3:
	return Vector3.DOWN


## Where it lies on the hero's palms
func _item_rest() -> Vector3:
	return _offer_place() - _palm_up() * minf(_under[0], _under[1])


## Moves whatever else changes with the clock
func _show(_moment: float) -> void:
	pass


## Larger while it hangs in the air, so it reads from far away
func _item_size(moment: float) -> float:
	return 1.0 + 0.7 * smoothstep(rip_at, top_at, moment) * (1.0 - smoothstep(top_at, catch_at, moment))


func _boss_lens(_moment: float) -> float:
	return 46.0


## The boss alone, until cut_at
func _boss_view(_moment: float) -> Transform3D:
	return Transform3D()


## Leaves the boss as he is at the end, however early the scene is skipped
func _end_pose() -> void:
	pass


## Leaves the boss to himself again
func _let_go() -> void:
	pass


func at(seconds: float, what: Callable) -> void:
	_beats.append([seconds, what])
	_beats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func sound(stream: AudioStream, spot: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = stream
	speaker.bus = &"SFX"
	speaker.volume_db = volume_db
	speaker.pitch_scale = pitch
	speaker.unit_size = 12.0
	speaker.process_mode = Node.PROCESS_MODE_ALWAYS
	boss.get_parent().add_child(speaker)
	speaker.global_position = spot
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


func lower_wall() -> void:
	if is_instance_valid(_barrier):
		_barrier.process_mode = Node.PROCESS_MODE_ALWAYS
		_barrier.set_physics_process(true)


func _start() -> float:
	_begun = true
	_playing = true
	cutscene.finished.connect(_finish, CONNECT_ONE_SHOT)
	_place()
	act = CatchAct.begin(player, boss.global_position)
	_carried = player.held_item if player.is_holding() else null
	if _carried != null:
		_carried.hide()
	boss.anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	boss.marker.hide()
	for left in boss.get_parent().get_children():
		if left is GroundBurst or left is ImpactEffect or left is RootBurst:
			left.process_mode = Node.PROCESS_MODE_ALWAYS
	item = _make_item()
	add_child(item)
	item.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	item.hide()
	_feel_item()
	_make_light()
	_prepare()
	_side = _free_side(func(side: float) -> Array:
		_side = side
		return [boss.global_position + Vector3.UP * 1.3, _boss_view(0.0).origin, _boss_view(cut_at).origin])
	_hero_side = _free_side(func(side: float) -> Array:
		_hero_side = side
		return [player.global_position + Vector3.UP * 0.9, _hero_view(cut_at).origin, _hero_view(length).origin])
	at(rip_at, item.show)
	at(catch_at, _caught)
	at(length - HOME, _go_home)
	cutscene.cross_to(_boss_view(0.0), MELT)
	return length


func _process(delta: float) -> void:
	if not _playing:
		return
	time = minf(time + delta, length)
	while not _beats.is_empty() and _beats[0][0] <= time:
		(_beats.pop_front()[1] as Callable).call()
	_show(time)
	act.show_at(time - catch_at + act.mark(&"catch"))
	_move_item()
	if time < length - HOME:
		if time < cut_at:
			cutscene.aim(_boss_view(time), _boss_lens(time))
		else:
			var shot := _hero_view(time)
			cutscene.aim(shot, lerpf(48.0, 36.0, smoothstep(catch_at, catch_at + 0.9, time)))
			_key.global_position = shot.origin + shot.basis.x * 0.5 + Vector3.UP * 0.9
			_key.visible = true


func _move_item() -> void:
	if not is_instance_valid(item):
		return
	var facing := Basis(Vector3.UP, player.armature.global_rotation.y + PI)
	var lying := Quaternion.IDENTITY.slerp(_lie().get_rotation_quaternion(), smoothstep(top_at, catch_at, time))
	item.global_basis = facing * Basis(lying) * _item_turn(time) * Basis.from_scale(Vector3.ONE * _item_size(time))
	item.global_position = item_place(time)
	act.offer(_item_rest() + _ahead() * -PALM_BEHIND, _palm_up(), _under)


func _lie() -> Basis:
	return Basis(Vector3.RIGHT, OFFER_TILT) * Basis(Quaternion(_item_sole(), Vector3.DOWN))


func _palm_up() -> Vector3:
	return Vector3.UP.rotated(way.cross(Vector3.UP), OFFER_TILT)


func _ahead() -> Vector3:
	return way.cross(Vector3.UP).cross(_palm_up())


func _offer_place() -> Vector3:
	var since := maxf(time - catch_at, 0.0)
	var high := OFFER_HIGH - DIP * exp(-6.0 * since) * sin(13.0 * since) + OFFER_RISE * smoothstep(0.35, 1.2, since)
	return player.global_position - way * OFFER_AHEAD + Vector3.UP * high


func _spread(faces: PackedVector3Array) -> PackedVector3Array:
	var points := faces.duplicate()
	for i in range(0, faces.size(), 3):
		var a := faces[i + 1] - faces[i]
		var b := faces[i + 2] - faces[i]
		var parts := ceili(maxf(maxf(a.length(), b.length()), a.distance_to(b)) / PALM_WIDE)
		if parts < 2:
			continue
		for u in parts + 1:
			for v in parts + 1 - u:
				points.append(faces[i] + (a * u + b * v) / parts)
	return points


func _feel_item() -> void:
	var lowest: Array[float] = [INF, INF]
	var most := INF
	var to := Transform3D(Basis(Vector3.RIGHT, -OFFER_TILT) * _lie()) * item.global_transform.affine_inverse()
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		for point in _spread(to * HandAct.shown_faces(mesh)):
			most = minf(most, point.y)
			if point.z < -PALM_BEHIND - PALM_BACK or point.z > PALM_FRONT - PALM_BEHIND:
				continue
			for i in 2:
				if absf(point.x - CatchAct.PALMS_APART * (1.0 if i == 0 else -1.0)) < PALM_WIDE:
					lowest[i] = minf(lowest[i], point.y)
	for i in 2:
		_under[i] = lowest[i] if lowest[i] < INF else most if most < INF else 0.0


func item_place(moment: float) -> Vector3:
	if moment >= catch_at:
		return _item_rest()
	var top := player.global_position - way * 0.55 + Vector3.UP * 2.1
	if moment <= top_at:
		var up := clampf((moment - rip_at) / (top_at - rip_at), 0.0, 1.0)
		var from := _item_start()
		var flat := from.lerp(top, smoothstep(0.0, 1.0, up))
		flat.y = lerpf(from.y, top.y, 1.0 - pow(1.0 - up, 2.4))
		return flat
	var down := (moment - top_at) / (catch_at - top_at)
	return top.lerp(_item_rest(), pow(down, 2.2))


## Hero from below, the thing comes down between him and the camera; then close to his face and hands
func _hero_view(moment: float) -> Transform3D:
	var here := player.global_position
	var near := smoothstep(catch_at + 0.25, catch_at + 1.05, moment)
	var fall := smoothstep(cut_at, catch_at, moment)
	var out := (-way).rotated(Vector3.UP, _hero_side)
	var eye := here + out * lerpf(2.6 - 0.3 * fall, 1.45, near) + Vector3.UP * lerpf(0.5, 1.15, near)
	var aim := here + Vector3.UP * lerpf(lerpf(1.35, 1.05, fall), 0.68, near) - way * lerpf(0.1, 0.22, near)
	var shot := Transform3D(Basis.IDENTITY, eye).looking_at(aim)
	shot.origin += (out * HAT_ROOM + Vector3.UP * HAT_RISE) * near
	return shot


func _caught() -> void:
	sound(GRAB_SOUND, player.global_position + Vector3.UP, 2.0)
	sound(CATCH_SOUND, player.global_position + Vector3.UP, -5.0)
	cutscene.shake(0.05, 0.25)
	var tween := create_tween().set_parallel()
	tween.tween_property(_light, ^"light_energy", 0.5, 0.9).from(1.3)
	_shine.show()
	tween.tween_property(_shine, ^"scale", Vector3.ONE * 1.25, 0.4).from(Vector3.ONE * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_shine, ^"transparency", 1.0, 0.45).from(0.0)
	_sparks.restart()


func _make_light() -> void:
	_light = OmniLight3D.new()
	_light.light_color = glow
	_light.omni_range = 3.0
	_light.light_energy = 0.4
	item.add_child(_light)
	_light.position = Vector3(0.0, 0.1, 0.35)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.albedo_texture = _soft_glow()
	look.albedo_color = glow
	look.disable_fog = true
	var quad := QuadMesh.new()
	quad.material = look
	_shine = MeshInstance3D.new()
	_shine.mesh = quad
	_shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shine.hide()
	item.add_child(_shine)
	_key = OmniLight3D.new()
	_key.omni_range = 4.5
	_key.light_energy = 0.9
	_key.light_color = Color(1.0, 0.95, 0.88)
	_key.hide()
	add_child(_key)
	_sparks = CPUParticles3D.new()
	var bit := QuadMesh.new()
	bit.size = Vector2.ONE * 0.05
	bit.material = look
	_sparks.mesh = bit
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.amount = 18
	_sparks.lifetime = 0.6
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 0.8
	_sparks.initial_velocity_max = 2.2
	_sparks.damping_min = 2.0
	_sparks.damping_max = 3.0
	_sparks.gravity = Vector3(0.0, -1.5, 0.0)
	_sparks.scale_amount_curve = _shrink()
	item.add_child(_sparks)


func _shrink() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	return curve


func _soft_glow() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.42, 0.92])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.0)])
	var glowing := GradientTexture2D.new()
	glowing.gradient = fade
	glowing.fill = GradientTexture2D.FILL_RADIAL
	glowing.fill_from = Vector2(0.5, 0.5)
	glowing.fill_to = Vector2(1.0, 0.5)
	return glowing


func _go_home() -> void:
	player.settle_camera()
	cutscene.cross_home(HOME)


## He stands on the ground on his own side of the boss, both face each other, and there is room for the picture
func _place() -> void:
	var space := boss.get_world_3d().direct_space_state
	boss.velocity = Vector3.ZERO
	boss.global_position = ground_under(boss.global_position)
	var here := boss.global_position
	var gap := (player.global_position - here) * Vector3(1.0, 0.0, 1.0)
	var first := gap.normalized() if gap.length() > 0.1 else -boss.global_basis.z
	var body := SphereShape3D.new()
	body.radius = 0.4
	var spot := ground_under(player.global_position)
	for turn in TURNS:
		var toward := first.rotated(Vector3.UP, turn)
		var goal := ground_under(here + toward * stand)
		if absf(goal.y - here.y) > LEVEL or not _inside_wall(goal):
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body
		query.collision_mask = player.spring_arm.collision_mask
		query.exclude = cutscene._ignored()
		query.transform.origin = here + Vector3.UP * 1.1
		query.motion = goal - here
		if space.cast_motion(query)[0] < 1.0:
			continue
		query.transform.origin = goal + Vector3.UP * 0.6
		if space.intersect_shape(query, 1).is_empty():
			spot = goal
			break
	player.velocity = Vector3.ZERO
	player.lock_on.release()
	player.global_position = spot
	player.reset_physics_interpolation()
	way = (spot - here) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length() > 0.1 else first
	boss.rotation.y = atan2(-way.x, -way.z)
	boss.reset_physics_interpolation()
	player.spring_arm_pivot.rotation.y = player.yaw_toward(here)


func _inside_wall(spot: Vector3) -> bool:
	if not is_instance_valid(boss.barrier):
		return true
	var off := (spot - boss.barrier.global_position) * Vector3(1.0, 0.0, 1.0)
	return off.length() < boss.barrier.wall_face() - EDGE


func ground_under(spot: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * FLOOR_REACH, player.collision_mask, cutscene._ignored())
	var hit := boss.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else spot


## The first side from which nothing stands between the camera and what it looks at
func _free_side(points: Callable) -> float:
	var best := SIDES[0]
	var most := -1.0
	for side in SIDES:
		var free := 1.0
		var spots: Array = points.call(side)
		for i in range(1, spots.size()):
			free = minf(free, _free_share(spots[0], spots[i]))
		if free >= 1.0:
			return side
		if free > most:
			most = free
			best = side
	return best


func _free_share(from: Vector3, to: Vector3) -> float:
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_BALL
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = player.spring_arm.collision_mask
	query.exclude = cutscene._ignored()
	query.transform.origin = from
	query.motion = to - from
	return boss.get_world_3d().direct_space_state.cast_motion(query)[0]


func _skip() -> void:
	_stop()


## The picture is black or the scene has run out: everybody as they are when it is over
func _stop() -> void:
	if not _playing:
		return
	_playing = false
	_beats.clear()
	lower_wall()
	_end_pose()
	player.settle_camera()
	_drop_item()
	act.stop()


func _drop_item() -> void:
	if is_instance_valid(item):
		item.queue_free()
	item = null


func _finish() -> void:
	_stop()
	_release()
	queue_free()


## The player died in the same moment: no scene, the boss goes the short way
func _give_up() -> void:
	if _begun:
		return
	if is_instance_valid(_blow):
		_blow.queue_free()
	if is_instance_valid(boss):
		boss.play_anim(boss.death_anim)
	cutscene.cancel(_start)
	_release()
	queue_free()


func _keep_body(seconds: float) -> void:
	var state := boss.state_machine.current_state
	if state.name == &"Dead":
		state.set(&"_time_left", seconds)


func _release() -> void:
	if _over:
		return
	_over = true
	Missions.set_process(true)
	if is_instance_valid(_barrier):
		_barrier.process_mode = Node.PROCESS_MODE_INHERIT
		_barrier.set_physics_process(true)
	if is_instance_valid(_carried):
		_carried.show()
	if is_instance_valid(boss) and boss.is_inside_tree():
		boss.anim_player.process_mode = Node.PROCESS_MODE_INHERIT
		_keep_body(after if _begun else boss.death_pop_delay)
		if _begun:
			_let_go()


## Quit in the middle: everything around him goes away too, only Missions stays
func _exit_tree() -> void:
	if not _over:
		Missions.set_process(true)

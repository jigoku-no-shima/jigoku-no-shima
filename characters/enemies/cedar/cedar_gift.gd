## The hero hands Cedar the sap: he holds it out, Cedar looks up, bows low and lays his open hand before him, the hero sets the jar down on it,
## Cedar bites into it, chews, stops, shudders, spits it out and glares.
## Starts before his first line and waits for the answer with the jar held out, then keeps his face in view until the fight's own scene takes over
extends Node3D

signal held_out
signal given

const Hands := preload("res://characters/npcs/lantern_hands.gd")
const HeldThing := preload("res://characters/player/held_thing.gd")
const Watch := preload("res://characters/enemies/cedar/hero_watch.gd")
const GIVE := preload("res://characters/player/clips/hand_acts.res")
const TAKE := preload("res://ui/ending/lantern_give.res")
const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const CLOTH := preload("res://assets/sfx/life/cloth.tres")
const GRAB := preload("res://assets/sfx/player/grab.wav")
const BITE := preload("res://assets/sfx/secrets/wood_hit_2.wav")
const CHEW := preload("res://assets/sfx/secrets/scoop_2.wav")
const SPIT := preload("res://assets/sfx/world/drip_2.wav")
const TalkScene := preload("res://systems/talk/talk_scene.gd")
const Ooze := preload("res://characters/enemies/cedar/sap_ooze.gd")
const CREAK := preload("res://assets/sfx/ambience/creak_2.ogg")
const SAP := &"tree_sap"
const LENGTH := 10.6
const BLEND := 0.4
const OFFERS := 1.9
const SPEAKS := -0.85
const WAITS := -0.1
const SPARED := 0.2
const CUT_TO_CEDAR := 0.35
const FOLLOWS := 0.12
const CUT_TO_BOTH := 1.8
const RAISED := 3.0
const LOWERS := 3.2
const TAKEN := 3.75
const LET_GO := 0.5
const LOOKS_UP := 1.1
const CLOSES := Vector2(4.25, 4.75)
const CUT_TO_FACE := 5.1
const BITES := 6.4
const CHEWS: Array[float] = [6.98, 7.54, 8.06]
const SPITS := 8.66
const GLARES := 9.6
const WAIT := 1.6
## Middle of the jar on Cedar's fingers, from where he stands
const JAR_AT := Vector3(1.0733, 0.5339, -1.8941)
## The way his fingers point
const HERO_SIDE := Vector3(0.2235, 0.0, -0.9747)
const OVER := 0.15
const APART := 0.42
const CHEST := Vector3(0.0, 0.44, -0.24)
const HELD_OUT := Vector3(0.0, 0.58, -0.37)
const DRAWN := Vector3(0.17, 0.82, -0.15)
const DRAWS_BACK := Vector2(3.95, 4.5)
const JAR_HALF := 0.075
const GRIP := Vector3(0.0, 0.05, 0.0)
const HOLDS := Vector3(0.0, -0.02, 0.0)
const HANDS := ^"Armature/Skeleton3D/Hands"
const FREED := Vector3(0.09, 0.14, 0.1)
const HEAD := &"mixamorig_Head"
const MOUTH := Vector3(0.0778, -0.3201, -0.4546)
const MESS := 0.055
## Middle of his shut lips on his resting body
const LIPS := Vector3(-0.035, 2.508, 0.41)
## A soft light on his face by night only: where it stands seen from him, and the strength of the sky's light between which it comes
const MOONLIGHT := Color(0.74, 0.84, 1.0)
const MOON_AT := Vector3(-1.7, 3.3, -3.6)
const MOON_POWER := 1.5
const DUSK := Vector2(0.9, 0.4)
const MOON_GOES := Vector2(3.0, 4.4)
const SINKS := Vector2(9.1, 9.8)
## Down to the jar in his fist, without a way round
const TO_FIST := 1.8
## His face while he eats, seen from the side of his free hand, and while he glares: how far off, how far up, how far aside, and how far over his head's joint the picture is aimed
const FACES: Array[Vector4] = [Vector4(1.95, 0.02, 0.5, -0.2), Vector4(2.7, -0.3, 0.15, -0.05)]
const EATS_BEFORE := 0.62
const FACE_LENS := 40.0
const SHOTS: Array[Array] = [
	[Vector3(-0.4, 0.55, -4.0), Vector3(0.75, 1.25, -1.6), 58.0],
	[Vector3(0.6, 1.3, -4.4), Vector3(0.2, 1.75, -1.2), 52.0],
	[Vector3(-1.1, 1.05, -3.6), Vector3(0.75, 0.75, -1.9), 46.0],
]

var _cedar: CedarBoss
var _player: Player
var _camera := Camera3D.new()
var _from: Transform3D
var _shift := 0.0
var _stood := Vector3.ZERO
var _landed := false
var _moon := OmniLight3D.new()
var _pose := Hands.new()
var _watch := Watch.new()
var _jar: Node3D
var _time := -OFFERS
var _placed := false
var _taken := false
var _given := false
var _spoken := false
var _answered := false
var _waited := 0.0
var _face := -1
var _head := Vector3.ZERO
var _eye := Vector3.ZERO
var _seen := false
var _flown := -1.0
var _marks: Array[Array] = []
var _hidden: Array[CanvasLayer] = []
var _keys := Keys.new()


class Keys extends Node:
	var take: Callable

	func _input(event: InputEvent) -> void:
		take.call(event)


func begin(cedar: CedarBoss, player: Player) -> void:
	_cedar = cedar
	_player = player
	_keys.take = _take_key
	get_tree().root.add_child(_keys)
	process_priority = 900
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	cedar.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.top_level = true
	add_child(_camera)
	_follow_player_view()
	_move_camera()
	_camera.make_current()
	_moon.light_cull_mask = CedarBoss.BODY_LAYER
	_moon.light_color = MOONLIGHT
	_moon.light_energy = 0.0
	_moon.light_specular = 0.2
	_moon.omni_range = 7.0
	add_child(_moon)
	_moon.global_position = cedar.global_transform * MOON_AT
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if layer.visible and layer != Dialogue:
			layer.hide()
			_hidden.append(layer)
	_marks = [
		[-OFFERS, _place_hero],
		[0.1 - OFFERS, _play.bind(CLOTH, -7.0)],
		[0.0, cedar.anim_player.play.bind(&"take", BLEND)],
		[0.1, _play.bind(CREAK, -6.0)],
		[TAKEN, _hand_over],
		[CUT_TO_FACE, _show_gear.bind(true)],
		[CLOSES.x, _play.bind(CREAK, -8.0)],
		[BITES, _bite],
		[BITES + 0.14, _draw_threads],
		[SPITS - 0.35, _play.bind(CREAK, 0.0)],
		[SPITS, _spit],
		[GLARES, _play.bind(CREAK, -3.0)],
	]
	for chew in CHEWS:
		_marks.append([chew, _play.bind(CHEW, -10.0)])
	_marks.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])


func go_on() -> void:
	_answered = true


func _take_key(event: InputEvent) -> void:
	if _given or Dialogue.active:
		return
	get_viewport().set_input_as_handled()
	if _answered and event.is_action_pressed(&"ui_cancel"):
		_cedar.anim_player.play(&"take")
		_cedar.anim_player.seek(LENGTH - 0.01, true)
		_time = LENGTH
		_marks.clear()
		_hand_over()
		_cedar.look.pinch_sap(1.0)
		_cedar.look.bite_sap()


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not _cedar.is_alive():
		queue_free()
		return
	_shine()
	if _placed:
		_watch.goal = _mouth()
		_watch.share = smoothstep(-OFFERS, LOOKS_UP - OFFERS, _time) - smoothstep(CUT_TO_BOTH, RAISED, _time) + smoothstep(TAKEN, TAKEN + LOOKS_UP, _time)
	if _given:
		_wait_for_fight(delta)
		return
	Dialogue.hide_prompt()
	_player.hurtbox.spare(SPARED)
	_time += delta
	if not _answered:
		_time = minf(_time, WAITS)
		if not _spoken and _time >= SPEAKS:
			_spoken = true
			held_out.emit()
	while not _marks.is_empty() and _time >= _marks[0][0]:
		(_marks.pop_front()[1] as Callable).call()
	if _placed:
		_move_hero()
	if _time >= CUT_TO_FACE:
		_cedar.look.pinch_sap(smoothstep(SINKS.x, SINKS.y, _time))
	elif _taken:
		_cedar.look.take_sap(smoothstep(CLOSES.x, CLOSES.y, _time))
	_move_camera()
	if _time >= LENGTH:
		_given = true
		process_mode = Node.PROCESS_MODE_ALWAYS
		_cedar.anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
		given.emit()


func _shine() -> void:
	var air := get_world_3d().environment
	var dark := smoothstep(DUSK.x, DUSK.y, air.ambient_light_energy) if air != null else 0.0
	var goes := smoothstep(MOON_GOES.x, MOON_GOES.y, _cedar.anim_player.current_animation_position) if _landed else 0.0
	_moon.light_energy = MOON_POWER * dark * (1.0 - goes)


func _move_camera() -> void:
	if _time < CUT_TO_CEDAR:
		_show_shot(0, -OFFERS, CUT_TO_CEDAR)
	elif _time < CUT_TO_BOTH:
		_show_shot(1, CUT_TO_CEDAR, CUT_TO_BOTH)
	elif _time < CUT_TO_FACE:
		_show_shot(2, CUT_TO_BOTH, CUT_TO_FACE)
	else:
		_look_at_face(0 if _time < GLARES else 1, _time - (CUT_TO_FACE if _time < GLARES else GLARES))
		_camera.fov = FACE_LENS


func _show_shot(which: int, from: float, to: float) -> void:
	_camera.global_transform = _shot(which).translated_local(Vector3.FORWARD * 0.35 * smoothstep(from, to, _time))
	_camera.fov = SHOTS[which][2]


func _look_at_face(which: int, since: float) -> void:
	var head := _cedar.look.bone_place(HEAD)
	if which != _face:
		_face = which
		_head = head
		_eye = _seen_from(which)
	_head = _head.lerp(head, FOLLOWS)
	_camera.global_transform = Transform3D(Basis(), _eye).looking_at(_aim(which)).translated_local(Vector3.FORWARD * 0.25 * smoothstep(0.0, 3.5, since))


func _aim(which: int) -> Vector3:
	return _head + Vector3.UP * FACES[which].w - (_cedar.global_basis.z * EATS_BEFORE if which == 0 else Vector3.ZERO)


func _seen_from(which: int) -> Vector3:
	var view := FACES[which]
	if which == 0:
		return _aim(0) - _cedar.global_basis.z.rotated(Vector3.UP, view.z) * view.x + Vector3.UP * view.y
	var way := ((_player.global_position - _head) * Vector3(1.0, 0.0, 1.0)).normalized()
	return _head + way.rotated(Vector3.UP, view.z) * view.x + Vector3.UP * view.y


func _shot(which: int) -> Transform3D:
	var home := _cedar.global_transform
	var eye: Vector3 = home * SHOTS[which][0]
	return Transform3D(Basis(), eye).looking_at(home * (SHOTS[which][1] as Vector3))


func hero_place() -> Vector3:
	return _cedar.ground_at(_cedar.global_transform * (JAR_AT * Vector3(1.0, 0.0, 1.0) + HERO_SIDE * APART))


func _place_hero() -> void:
	_placed = true
	for child in _cedar.get_children():
		if child is TalkScene:
			child.let_go()
	_player.lock_on.release()
	_player.velocity = Vector3.ZERO
	_player.global_position = hero_place()
	_player.reset_physics_interpolation()
	var yaw := _player.yaw_toward(_cedar.global_transform * JAR_AT)
	_player.armature.rotation.y = yaw
	_player.spring_arm_pivot.rotation.y = yaw
	if _player.is_holding():
		_player.drop_held_item()
	_show_gear(false)
	var clip := GIVE.get_animation(&"give").duplicate() as Animation
	clip.set_meta(&"palm", TAKE.get_animation(&"hero_take").get_meta(&"palm"))
	_pose.clip = clip
	var skeleton := _player.get_node(^"Armature/Skeleton3D")
	skeleton.process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton.add_child(_pose)
	skeleton.add_child(_watch)
	_player.get_node(HANDS).set(&"doing", &"give")
	_jar = HeldThing.make(SAP)
	_jar.top_level = true
	add_child(_jar)


func _move_hero() -> void:
	var gone := smoothstep(TAKEN, TAKEN + LET_GO, _time)
	var home := Transform3D(Basis(Vector3.UP, _player.armature.global_rotation.y), _player.global_position)
	var laid := _cedar.global_transform * JAR_AT
	var spot := (home * CHEST).lerp(home * HELD_OUT, smoothstep(0.3 - OFFERS, 1.0 - OFFERS, _time)).lerp(laid + Vector3.UP * OVER, smoothstep(CUT_TO_BOTH + 0.3, RAISED, _time)).lerp(laid, smoothstep(LOWERS, TAKEN, _time))
	_pose.time = minf(_time + OFFERS, 0.5) + gone * 0.4
	var back := smoothstep(DRAWS_BACK.x, DRAWS_BACK.y, _time)
	_pose.reach = 1.0 - smoothstep(DRAWS_BACK.y - 0.1, CUT_TO_FACE, _time)
	_pose.influence = _pose.reach
	var side := home.basis.x * (JAR_HALF + FREED.x * gone)
	var grip := HOLDS.lerp(GRIP, smoothstep(RAISED, TAKEN, _time))
	var away := Vector3.UP * FREED.y * gone + home.basis.z * FREED.z * gone
	_pose.goals = [(spot - side + grip + away).lerp(home * (DRAWN * Vector3(-1.0, 1.0, 1.0)), back), (spot + side + grip + away).lerp(home * DRAWN, back)]
	if not _taken:
		_jar.global_position = spot


func _hand_over() -> void:
	if _taken:
		return
	_taken = true
	_cedar.look.take_sap(0.0)
	if is_instance_valid(_jar):
		_jar.queue_free()
		_player.get_node(HANDS).set(&"doing", &"")
	_play(GRAB, -4.0)


func _mouth() -> Vector3:
	var home := _cedar.global_transform
	return _cedar.look.bone_place(HEAD) + home.basis * MOUTH


func _bite() -> void:
	_cedar.look.bite_sap()
	_play(BITE, 0.0)
	Fall.throw(_cedar.get_parent(), _mouth(), _lit(CedarBoss._sap_drops(5, Vector2(0.2, 0.7), 0.1)))
	Fall.throw(_cedar.get_parent(), _mouth(), _cedar._shards(5, Vector2(0.3, 1.0), MESS))


func _draw_threads() -> void:
	var head := _cedar.look.bone_node(HEAD)
	var sap := _cedar.look.sap()
	for i in 3:
		var from := _cedar.look.on_bone(HEAD, LIPS + Vector3.RIGHT * [-0.03, 0.004, 0.034][i])
		var to := sap.global_position + (from - sap.global_position).limit_length(0.045)
		Ooze.thread(self, head, head.to_local(from), sap, sap.to_local(to), [0.5, 0.72, 0.42][i], [0.011, 0.015, 0.009][i], [0.1, 0.17, 0.07][i])


func _lit(drops: GPUParticles3D) -> GPUParticles3D:
	drops.layers |= CedarBoss.BODY_LAYER
	return drops


func _spit() -> void:
	_play(SPIT, 4.0)
	_watch.start_back()
	for i in 3:
		var at := _mouth()
		var drops := CedarBoss._sap_drops(22, Vector2(0.5 + 0.3 * i, 1.2 + 0.4 * i), 0.0, [2.0, 1.6, 1.2][i])
		(drops.process_material as ShaderMaterial).set_shader_parameter(&"push", (_player.global_position + Vector3.UP * 0.9 - at).normalized() * (1.8 + 0.6 * i) + Vector3.UP * 0.7)
		Fall.throw(_cedar.get_parent(), at, _lit(drops))
	var jaw := _cedar.look.bone_node(&"jaw")
	for aside: float in [-0.022, 0.02]:
		Ooze.run(self, jaw, jaw.to_local(_cedar.look.on_bone(&"jaw", LIPS + Vector3.RIGHT * aside)), 0.12 - aside * 2.0, 0.4, 0.55 + aside * 4.0, 0.01)


func _wait_for_fight(delta: float) -> void:
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene != null and cutscene.is_playing():
		_seen = true
		_fly_to_fist(cutscene, delta)
	elif _seen:
		_end()
	elif _cedar.is_awake():
		_camera.make_current()
		_waited += delta if not get_tree().paused else 0.0
		if _waited > WAIT:
			_cedar.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
			_cedar.anim_player.process_mode = Node.PROCESS_MODE_INHERIT
			_end()


func _fly_to_fist(cutscene: Cutscene, delta: float) -> void:
	if _flown < 0.0:
		_flown = 0.0
		_from = _camera.global_transform
		_shift = _camera.h_offset
		_stood = _cedar.global_position
	_landed = _landed or _cedar.anim_player.current_animation == &"entrance" or _flown > TO_FIST * 3.0
	if _landed:
		if _camera.current:
			(cutscene.get_node(^"Camera") as Camera3D).make_current()
		_follow_player_view()
		return
	_flown += delta
	_camera.make_current()
	var part := smoothstep(0.0, TO_FIST, _flown)
	_camera.global_transform = _from.interpolate_with(_cedar._view(0.0), part)
	_camera.fov = lerpf(FACE_LENS, _cedar._lens(0.0), part)
	_camera.h_offset = lerpf(_shift, 0.0, part)
	_cedar.global_position = _stood.lerp(_cedar._spawn.origin, part)


func _follow_player_view() -> void:
	var lens := _player.camera
	_camera.global_transform = lens.global_transform
	_camera.h_offset = lens.h_offset
	_camera.v_offset = lens.v_offset
	_camera.fov = lens.fov
	_camera.near = lens.near
	_camera.far = lens.far
	_camera.keep_aspect = lens.keep_aspect
	_camera.cull_mask = lens.cull_mask
	_camera.environment = lens.environment
	_camera.attributes = lens.attributes


func _show_gear(on: bool) -> void:
	var gear := _player.equipment
	for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip]:
		if grip != null:
			grip.visible = on


func _play(sound: AudioStream, volume_db: float) -> void:
	Spot.play_at(_cedar, sound, _cedar.look.bone_place(&"mixamorig_RightHand"), 45.0, volume_db)


func _end() -> void:
	_player.camera.make_current()
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_keys):
		_keys.queue_free()
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	for part: Node in [_pose, _watch]:
		if is_instance_valid(part):
			part.queue_free()
	if is_instance_valid(_player) and _placed:
		_player.get_node(^"Armature/Skeleton3D").process_mode = Node.PROCESS_MODE_INHERIT
		_player.get_node(HANDS).set(&"doing", &"")
		_show_gear(true)

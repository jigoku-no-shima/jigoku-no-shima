## Kairi's crying, what she does when she gets her doll, and her tears
class_name KairiFeel
extends SkeletonModifier3D

const CLIPS := preload("res://assets/npcs/kairi_feel.res")
const TEARS := preload("res://assets/npcs/kairi_tears.res")
const FACE := preload("res://characters/npcs/kairi_face.gdshader")
const FLOW := preload("res://characters/npcs/kairi_tears.gdshader")
const DOLL := preload("res://assets/3dMesh/baby_doll.glb")
const CRY := &"kairi/cry"
const DollOffer := preload("res://characters/npcs/doll_offer.gd")
const DollRoom := preload("res://characters/npcs/doll_room.gd")
const DOLL_ID := &"baby_doll"
const FPS := 30.0
const FADE := 0.35
const NOTICE := 0.6
const LONGEST_WAIT := 3.0
const GRAB := 1.66
const LET_GO := 1.9
const PICKS_UP := 0.35
const OFFERS := 0.1
const OFFER_FAR := 0.44
const OFFER_LOWERS := 0.55
const OFFER_LEAN := deg_to_rad(24.0)
const OFFER_MEETS := Vector2(1.1, 1.6)
const PALMS := Vector2(0.052, -0.05)
## The doll stands before and above his palms, or his fingers reach her face
const BEFORE_HIM := Vector2(0.05, 0.035)
## The middle of the doll above its origin
const DOLL_MIDDLE := 0.0123
const HELD_AT := Vector3(0.0, 0.462, 0.164)
const WALK := 0.8
const LONGEST_WALK := 1.15
const SHOT_TURNS: Array[float] = [42.0, 55.0, 70.0, 30.0, 98.0, 125.0]
const SHOT_REACHES: Array[float] = [1.1, 0.9]
const THINNER: Array[float] = [1.0, 0.6]
const SHOT_UP := 0.62
const SHOT_FOV := 47.0
## Keeps her face below the text box
const SHOT_AT := 0.54
const SHOT_SECONDS := 0.9
const FACE_UP := 0.54
const BUSHES: Array[String] = ["fern", "bush"]
const BUSHY := 0.8
const SEEN := 45.0
const EYE_BOX := Vector4(0.1582, 0.8945, 0.067, 0.07)
const EYE_APART := 0.0732
const DROPS := 8
const DROP_FALL := 4.2
const DROP_SIZE := 0.0052
const SPLASH := 0.16
const NEAR_EYE := 1.4
const FAR_EYE := 3.2
const FAR_DROPS := 2.4
const CHIN: Array[Vector3] = [Vector3(0.0345, -0.0035, 0.036), Vector3(0.0503, 0.0055, 0.0335)]
const LEGS_AND_BACK: Array[String] = ["body", "head", "upperleg.l", "lowerleg.l", "foot.l", "upperleg.r", "lowerleg.r", "foot.r"]

class Drop:
	var node: MeshInstance3D
	var speed := Vector3.ZERO
	var time := -1.0
	var landed := false

var npc: EscortNPC

var _act := &""
var _time := 0.0
var _fade := 1.0
var _fade_seconds := FADE
var _from: Dictionary[int, Transform3D] = {}
var _last: Dictionary[int, Transform3D] = {}
var _bones: Dictionary[StringName, Dictionary] = {}
var _all: Array[int] = []
var _walks := 0.0
var _wants_doll := false
var _doll: Node3D
var _doll_place := &""
var _doll_at := Transform3D.IDENTITY
var _doll_from := Transform3D.IDENTITY
var _doll_moved := 1.0
var _carries := false
var _hero_arms: DollOffer
var _room := DollRoom.new()
var _offer_reach := 0.0
var _offer_at := Vector3.ZERO
var _offer_miss := Vector3.ZERO
var _way := Vector3.ZERO
var _was_crying := false
var _body := -1
var _head := -1
var _skin: ShaderMaterial
var _tears: MeshInstance3D
var _water := ShaderMaterial.new()
var _now: Dictionary[StringName, float] = {&"cry": 0.0, &"squeeze": 0.0, &"mouth": 0.0, &"wail": 0.0, &"left": 0.0, &"right": 0.0, &"covered": 0.0}
var _flow := 0.0
var _was_wet := false
var _drops: Array[Drop] = []
var _far := 0.0
var _shot_from: Transform3D
var _shot_to: Transform3D
var _shot_fov := 0.0
var _shot_time := -1.0


static func on(who: EscortNPC) -> KairiFeel:
	var feel := KairiFeel.new()
	feel.name = "Feel"
	feel.npc = who
	var skeleton := who.gestures.get_skeleton()
	skeleton.add_child(feel)
	skeleton.move_child(feel, who.gestures.get_index())
	who.gestures.feel = feel
	return feel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var skeleton := get_skeleton()
	_body = skeleton.find_bone("body")
	_head = skeleton.find_bone("head")
	for clip: StringName in CLIPS.get_animation_list():
		var tracks: Dictionary = {}
		var from := CLIPS.get_animation(clip)
		for track in from.get_track_count():
			var bone := skeleton.find_bone(from.track_get_path(track).get_concatenated_subnames())
			tracks[track] = bone
			if bone not in _all:
				_all.append(bone)
		_bones[clip] = tracks
	skeleton.skeleton_updated.connect(_place_doll)
	_room.name = "DollRoom"
	skeleton.add_child.call_deferred(_room)
	_paint_face()
	_hang_tears()
	_was_crying = npc.is_crying()


func _paint_face() -> void:
	for mesh: MeshInstance3D in get_skeleton().find_children("*", "MeshInstance3D", false, false):
		for surface in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if paint == null or paint.resource_name != "skin":
				continue
			_skin = ShaderMaterial.new()
			_skin.shader = FACE
			_skin.set_shader_parameter(&"paint", paint.albedo_texture)
			mesh.set_surface_override_material(surface, _skin)
	for lids in npc.gestures._eyes:
		lids.set_shader_parameter(&"eye_box", EYE_BOX)
		lids.set_shader_parameter(&"eye_apart", EYE_APART)


func _hang_tears() -> void:
	var face := BoneAttachment3D.new()
	face.name = "Tears"
	face.bone_name = "head"
	get_skeleton().add_child(face)
	_water.shader = FLOW
	_tears = MeshInstance3D.new()
	_tears.mesh = TEARS
	_tears.material_override = _water
	_tears.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tears.extra_cull_margin = 0.1
	_tears.hide()
	face.add_child(_tears)
	var ball := SphereMesh.new()
	ball.radius = DROP_SIZE
	ball.height = DROP_SIZE * 2.0
	ball.radial_segments = 14
	ball.rings = 8
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(0.86, 0.95, 1.0, 0.9)
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.roughness = 0.06
	shine.metallic_specular = 0.8
	shine.emission_enabled = true
	shine.emission = Color(0.35, 0.5, 0.6)
	shine.emission_energy_multiplier = 0.25
	for i in DROPS:
		var drop := Drop.new()
		drop.node = MeshInstance3D.new()
		drop.node.mesh = ball
		drop.node.material_override = shine
		drop.node.top_level = true
		drop.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		drop.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.node.hide()
		add_child(drop.node)
		_drops.append(drop)


func is_acting() -> bool:
	return _act != &"" or _wants_doll


func has_doll() -> bool:
	return is_instance_valid(_doll)


## Her left arm keeps the doll at her chest
func holds_left() -> bool:
	return _carries


## Hers from the moment she took it, also after she ran off again and once she is home
func _owns_doll() -> bool:
	if npc.rescued or npc.is_escorting():
		return true
	if _act == &"take" and _time >= GRAB or _act == &"hug":
		return true
	return npc.is_lost() and npc._being_searched_for() and Inventory.count(DOLL_ID) == 0


func _place_for_doll() -> StringName:
	if not _owns_doll():
		return &""
	if _act == &"take" or _act == &"hug":
		return _act
	var hands_needed := npc.is_crying() or _act == &"scared" or _act == &"calm" or npc.gestures.hands_full or npc.gestures.process_mode == Node.PROCESS_MODE_DISABLED
	return &"sash" if hands_needed else &"carry"


func _keep_doll(delta: float) -> void:
	var place := _place_for_doll()
	_doll_moved = minf(_doll_moved + delta / PICKS_UP, 1.0)
	if place == &"":
		drop_doll()
	elif not has_doll():
		_doll = DOLL.instantiate()
		_doll.top_level = true
		_doll.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_doll)
		_doll_moved = 1.0
	elif place != _doll_place:
		_doll_from = _doll_at
		_doll_moved = 1.0 if place == &"hug" else 0.0
	_doll_place = place
	var carries := place == &"carry"
	_room.amount = move_toward(_room.amount, 1.0 if carries and _act == &"" else 0.0, delta / PICKS_UP)
	if carries != _carries:
		_carries = carries
		if _act == &"":
			_blend(PICKS_UP)


## How much of a talker's look at the player is left to the head
func look() -> float:
	match _act:
		&"take":
			return 0.5 - 0.4 * smoothstep(LET_GO, LET_GO + 0.4, _time)
		&"hug":
			return 0.3 + 0.25 * sin(_time * 1.3 - 1.6)
		&"calm":
			return 0.4
	return 1.0


## Closes her hands as the act needs it, false if they are free
func shape_hands(hands: Node) -> bool:
	if _act == &"" and not npc.is_crying():
		return false
	for side: String in ["l", "r"]:
		match _act:
			&"take", &"hug":
				hands.hold(side, &"cup")
			&"calm":
				if _time > (1.2 if side == "r" else 0.55):
					hands.hold(side, &"relaxed")
				else:
					hands.fist(side)
			_:
				hands.fist(side)
	return true


## She sees the doll, runs up to it and hugs it. Returns the seconds until she reaches for it
func take() -> float:
	if has_doll() or _wants_doll:
		return 0.0
	_wants_doll = true
	if _act != &"scared":
		_play(&"scared")
	return NpcGestures.TAKE_AT


## The talk is over: she keeps the doll in one arm
func let_go() -> void:
	var early := _wants_doll
	_wants_doll = false
	if _act == &"take" or _act == &"hug":
		if early:
			_hand_it_over(_offer())
		_play(&"")
	elif _act == &"scared" and not npc.is_crying():
		if early:
			_hand_it_over(_offer())
		_play(&"calm" if not early else &"")
	_stop_offer()


func drop_doll() -> void:
	if has_doll():
		_doll.queue_free()
	_doll = null
	_doll_place = &""


func _play(act: StringName, fade := FADE) -> void:
	_blend(fade)
	_act = act
	_time = 0.0
	_way = Vector3.ZERO
	active = true
	if act == &"take":
		_set_off()


func _blend(seconds: float) -> void:
	_from = _last.duplicate()
	_fade = 0.0
	_fade_seconds = seconds


func _process(delta: float) -> void:
	if not npc.is_visible_in_tree() or npc.distance_to_player() > SEEN:
		if _tears.visible:
			_tears.hide()
		return
	_time += delta
	_fade = minf(_fade + delta / _fade_seconds, 1.0)
	_choose()
	_keep_offer(delta)
	_keep_doll(delta)
	_move_shot(delta)
	_feel(delta)
	_cry_drops(delta)


func _choose() -> void:
	var crying := npc.is_crying()
	var talking := npc.is_talking()
	if crying and not _was_crying and not talking:
		_play(&"")
	elif _act == &"" and talking and (crying or _was_crying):
		_play(&"scared")
	elif _act == &"scared" and crying and not talking:
		_play(&"", 0.5)
	elif _act == &"scared" and _wants_doll:
		if _time > NOTICE and not _picture_glides() and (_hero_stands() or _time > LONGEST_WAIT):
			_play(&"take", 0.2)
			_find_shot()
	elif _act == &"scared" and not crying and _time > NOTICE and not _picture_glides():
		_play(&"calm", 0.2)
		_find_shot()
	elif _act == &"take" and _time >= _length():
		_play(&"hug", 0.12)
	elif _act == &"calm" and _time >= _length():
		_play(&"", 0.3)
	if crying and not talking or not talking and _act == &"":
		_shot_time = -1.0
	_was_crying = crying


func _length() -> float:
	return CLIPS.get_animation(_act).length


func _hero_stands() -> bool:
	return not is_instance_valid(npc._scene) or not npc._scene.is_walking()


func _picture_glides() -> bool:
	return is_instance_valid(npc._scene) and npc._scene.is_gliding()


func _offer() -> HandAct:
	var player := npc.get_player()
	if player == null:
		return null
	for child in player.get_children():
		var act := child as HandAct
		if act != null and act.clip_name == &"give" and is_instance_valid(act._thing):
			return act
	return null


## The hero bends down with the doll and lets go once both her hands are on it
func _keep_offer(delta: float) -> void:
	var act := _offer()
	var gives := act != null and (_wants_doll or _act == &"take" and _time < LET_GO)
	if gives and _hero_arms == null:
		_hero_arms = DollOffer.new()
		_hero_arms.lean = OFFER_LEAN
		act.player.get_node(^"Armature/Skeleton3D").add_child(_hero_arms)
		_offer_at = _meeting_place(act.player)
	if _hero_arms == null:
		return
	var up := gives and _hero_stands()
	_offer_reach = move_toward(_offer_reach, 1.0 if up else 0.0, delta / OFFER_LOWERS)
	_hero_arms.reach = smoothstep(0.0, 1.0, _offer_reach)
	if not gives and _offer_reach <= 0.0:
		_stop_offer()
		return
	if act == null:
		return
	if not gives:
		return
	act.time = minf(act.time, act.mark(&"give") - OFFERS)
	if _act != &"take":
		_offer_at = _meeting_place(act.player)
	var hold := _doll_goal(&"take")
	var close := smoothstep(OFFER_MEETS.x, OFFER_MEETS.y, _time) if _act == &"take" else 0.0
	var at := _offer_at.lerp(hold.origin, close) + Vector3.UP * DOLL_MIDDLE
	var ahead := ((at - act.player.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	var left := Vector3.UP.cross(ahead) * PALMS.x
	var thing := act._thing
	var before := (ahead * BEFORE_HIM.x + Vector3.UP * BEFORE_HIM.y) * _hero_arms.reach
	if _offer_reach >= 1.0:
		_offer_miss = (_offer_miss + (at - before - thing.global_position) * 0.25).limit_length(0.12)
	var under := at - before + _offer_miss + Vector3.UP * PALMS.y
	_hero_arms.goals = [under + left, under - left]
	var faces_her := Basis.looking_at(ahead, Vector3.UP, true)
	thing.global_basis = Basis(faces_her.get_rotation_quaternion().slerp(hold.basis.get_rotation_quaternion(), close)).scaled(Vector3.ONE * _as_large_as_hers(thing))
	var model := thing.get_child(0) as Node3D
	if not model.has_meta(&"middle"):
		model.set_meta(&"middle", model.position)
	model.position = (model.get_meta(&"middle") as Vector3) + thing.global_basis.inverse() * before
	if _act == &"take" and _time >= GRAB:
		_wants_doll = false
		thing.hide()


## Its middle between the hands of a bent hero
func _meeting_place(hero: Node3D) -> Vector3:
	var way := ((npc.global_position - hero.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	return hero.global_position * Vector3(1.0, 0.0, 1.0) + way * OFFER_FAR + Vector3.UP * (npc.global_position.y + HELD_AT.y)


func _as_large_as_hers(thing: Node3D) -> float:
	return 1.0 / (thing.get_child(0) as Node3D).basis.get_scale().x


## A talk cut short: the doll goes straight from his hands to her
func _hand_it_over(act: HandAct) -> void:
	if act == null:
		return
	act._thing.hide()
	var from := (act._thing.get_child(0) as Node3D).global_transform.orthonormalized()
	_doll = DOLL.instantiate()
	_doll.top_level = true
	_doll.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_doll)
	_doll_place = &"given"
	_doll_at = _body_in_world().affine_inverse() * from


func _stop_offer() -> void:
	if is_instance_valid(_hero_arms):
		_hero_arms.queue_free()
	_hero_arms = null
	_offer_reach = 0.0
	_offer_miss = Vector3.ZERO


func _exit_tree() -> void:
	_stop_offer()


func _set_off() -> void:
	var hold := npc.global_transform * HELD_AT
	_way = ((_offer_at - hold) * Vector3(1.0, 0.0, 1.0)).limit_length(LONGEST_WALK) if _hero_arms != null else Vector3.ZERO


## The talk's picture shows two people, this one is close on her
func _find_shot() -> void:
	var player := npc.get_player()
	if player == null or not is_instance_valid(npc._scene) or not npc._scene.camera.current:
		return
	var at := npc.global_position + _way
	var line := ((player.global_position - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	var camera: Camera3D = npc._scene.camera
	var side := signf(line.cross(camera.global_position - at).y)
	var bushes := _bushes_near(at)
	for thin in THINNER:
		for reach in SHOT_REACHES:
			for turn in SHOT_TURNS:
				for way: float in [side, -side]:
					var eye := at + line.rotated(Vector3.UP, deg_to_rad(turn) * way) * reach + Vector3.UP * SHOT_UP
					if not _is_open(eye, at + Vector3.UP * FACE_UP, bushes, thin) or not _is_open(eye, at + line * 0.15 + Vector3.UP * 0.35, bushes, thin):
						continue
					_shot_from = camera.global_transform
					_shot_fov = camera.fov
					_shot_to = Transform3D(Basis.IDENTITY, eye).looking_at(at + line * 0.12 + Vector3.UP * SHOT_AT)
					_shot_time = 0.0
					return


func _is_open(eye: Vector3, to: Vector3, bushes: Array[Vector4], thin: float) -> bool:
	for bush in bushes:
		var middle := Vector3(bush.x, bush.y, bush.z)
		if Geometry3D.get_closest_point_to_segment(middle, eye, to).distance_to(middle) < bush.w * thin:
			return false
	return not npc._scene.view.is_blocked(eye, to)


## Middle and size of the painted plants around a spot, which no ray can hit
func _bushes_near(at: Vector3) -> Array[Vector4]:
	var bushes: Array[Vector4] = []
	var terrains := get_tree().root.find_children("*", "Terrain3D", true, false)
	if terrains.is_empty():
		return bushes
	var terrain := terrains[0] as Terrain3D
	var region := terrain.data.get_regionp(at)
	if region == null:
		return bushes
	var corner := Vector3(region.location.x, 0.0, region.location.y) * region.region_size * terrain.vertex_spacing
	for kind: int in region.instances:
		var plant := terrain.assets.get_mesh_asset(kind)
		if not BUSHES.any(func(word: String) -> bool: return plant.name.begins_with(word)):
			continue
		var box := plant.get_mesh(0).get_aabb()
		for cell: Vector2i in region.instances[kind]:
			for place: Transform3D in region.instances[kind][cell][0]:
				var middle := corner + place * box.get_center()
				if middle.distance_to(at) < 3.0:
					bushes.append(Vector4(middle.x, middle.y, middle.z, box.get_longest_axis_size() * 0.5 * place.basis.get_scale().y * BUSHY))
	return bushes


func _move_shot(delta: float) -> void:
	if _shot_time < 0.0 or not npc.is_talking() or not is_instance_valid(npc._scene) or npc._scene._free:
		return
	_shot_time += delta
	var share := smoothstep(0.0, 1.0, _shot_time / SHOT_SECONDS)
	var camera: Camera3D = npc._scene.camera
	camera.global_transform = _shot_from.interpolate_with(_shot_to, share)
	camera.fov = lerpf(_shot_fov, SHOT_FOV, share)


func _physics_process(delta: float) -> void:
	if _act != &"take" or _way == Vector3.ZERO:
		return
	var root: PackedFloat32Array = CLIPS.get_animation(&"take").get_meta(&"root")
	var part := (_read(root, _time) - _read(root, _time - delta)) / WALK
	npc.move_and_collide(_way * part)


func _read(values: PackedFloat32Array, time: float) -> float:
	var at := clampf(time * FPS, 0.0, values.size() - 1.0)
	return lerpf(values[int(at)], values[mini(int(at) + 1, values.size() - 1)], fmod(at, 1.0))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	_walks = move_toward(_walks, 1.0 if npc._moves.is_walking() else 0.0, delta * 6.0)
	if _act == &"" and _fade >= 1.0 and not _carries:
		for bone in _all:
			_last[bone] = skeleton.get_bone_pose(bone)
		return
	var share := smoothstep(0.0, 1.0, _fade)
	var goal: Dictionary[int, Transform3D] = {}
	for bone in _all:
		goal[bone] = skeleton.get_bone_pose(bone)
	if _act != &"":
		var clip := CLIPS.get_animation(_act)
		var time := fmod(_time, clip.length) if clip.loop_mode == Animation.LOOP_LINEAR else minf(_time, clip.length)
		for track: int in _bones[_act]:
			var bone: int = _bones[_act][track]
			var base := skeleton.get_bone_pose(bone)
			var keep := smoothstep(0.0, 1.0, _walks) if skeleton.get_bone_name(bone) in LEGS_AND_BACK else 0.0
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				goal[bone].basis = Basis(clip.rotation_track_interpolate(track, time).slerp(base.basis.get_rotation_quaternion(), keep))
			else:
				goal[bone].origin = clip.position_track_interpolate(track, time).lerp(base.origin, keep)
	if _act == &"" and _carries:
		var arm := CLIPS.get_animation(&"carry")
		for track: int in _bones[&"carry"]:
			goal[_bones[&"carry"][track]].basis = Basis(arm.rotation_track_interpolate(track, 0.0))
	for bone in _all:
		var pose := goal[bone]
		if share < 1.0 and _from.has(bone):
			var from := _from[bone]
			pose = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(pose.basis.get_rotation_quaternion(), share)), from.origin.lerp(pose.origin, share))
		_last[bone] = pose
		skeleton.set_bone_pose_rotation(bone, pose.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_position(bone, pose.origin)


func _body_in_world() -> Transform3D:
	var skeleton := get_skeleton()
	return skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(_body) * skeleton.get_bone_global_rest(_body).affine_inverse()


## Where the doll is in the world while she does this
func _doll_goal(place: StringName) -> Transform3D:
	return _body_in_world() * _doll_in(place)


func _doll_in(place: StringName) -> Transform3D:
	var clip := CLIPS.get_animation(place)
	var path: Array = clip.get_meta(&"doll")
	var time := 0.0 if place != _act else (fmod(_time, clip.length) if clip.loop_mode == Animation.LOOP_LINEAR else _time)
	var at := clampf(time * FPS, 0.0, path.size() - 1.0)
	return (path[int(at)] as Transform3D).interpolate_with(path[mini(int(at) + 1, path.size() - 1)], fmod(at, 1.0))


func _place_doll() -> void:
	if not is_inside_tree() or not has_doll() or _doll_place in [&"", &"given"]:
		return
	_doll_at = _doll_in(_doll_place)
	if _doll_moved < 1.0:
		_doll_at = _doll_from.interpolate_with(_doll_at, smoothstep(0.0, 1.0, _doll_moved))
	_doll.global_transform = _body_in_world() * _doll_at
	_room.doll = get_skeleton().get_global_transform_interpolated().affine_inverse() * _doll.global_transform


func _feel(delta: float) -> void:
	var goal: Dictionary[StringName, float] = {&"cry": 0.0, &"squeeze": 0.0, &"mouth": 0.0, &"wail": 0.0, &"left": 0.0, &"right": 0.0, &"covered": 0.0}
	match _act:
		&"":
			if npc.is_crying():
				var face: PackedColorArray = CLIPS.get_animation(&"cry").get_meta(&"face")
				var at := npc.anim_player.current_animation_position if npc.anim_player.current_animation == CRY else 0.0
				var now := face[mini(int(at * FPS), face.size() - 1)]
				goal = {&"cry": 1.0, &"squeeze": 1.0, &"mouth": now.r, &"wail": now.g, &"left": 1.0, &"right": now.b, &"covered": now.a}
		&"scared":
			goal = {&"cry": 0.9, &"squeeze": 0.0, &"mouth": 0.3, &"wail": 0.0, &"left": 0.8, &"right": 0.8}
		&"take":
			var glad := smoothstep(LET_GO, LET_GO + 0.5, _time)
			goal = {&"cry": 0.7 - 0.4 * glad, &"squeeze": smoothstep(2.35, 2.5, _time), &"mouth": 0.22 * (1.0 - glad), &"wail": 0.0, &"left": 0.8 - 0.3 * glad, &"right": 0.8 - 0.3 * glad}
		&"hug":
			var closed := maxf(1.0 - smoothstep(0.5, 0.65, _time), smoothstep(4.2, 4.35, fmod(_time, 6.5)) * (1.0 - smoothstep(5.6, 5.75, fmod(_time, 6.5))))
			var dry := 1.0 - smoothstep(0.5, 3.0, _time)
			goal = {&"cry": 0.3, &"squeeze": closed, &"mouth": 0.0, &"wail": 0.0, &"left": 0.5 * dry, &"right": 0.5 * dry}
		&"calm":
			var wiped := smoothstep(0.5, 1.0, _time)
			goal = {&"cry": 0.5 - 0.2 * wiped, &"squeeze": smoothstep(0.25, 0.4, _time) * (1.0 - smoothstep(1.05, 1.2, _time)), &"mouth": 0.0, &"wail": 0.0, &"left": 0.4 * (1.0 - wiped), &"right": 0.6 * (1.0 - wiped)}
	var camera := get_viewport().get_camera_3d()
	_far = smoothstep(NEAR_EYE, FAR_EYE, camera.global_position.distance_to(npc.global_position)) if camera != null else 0.0
	var still := true
	for part in _now:
		var pace := 16.0 if part == &"squeeze" else (9.0 if part in [&"mouth", &"wail", &"covered"] else 5.0)
		var to: float = goal.get(part, 0.0)
		_now[part] = lerpf(_now[part], to, 1.0 - exp(-pace * delta))
		if absf(_now[part] - to) < 0.004:
			_now[part] = to
		still = still and _now[part] == 0.0
	_tears.visible = _now[&"left"] > 0.01 or _now[&"right"] > 0.01
	if still and not _was_wet:
		return
	_was_wet = not still
	var before := _flow
	_flow += delta * (0.85 if _act == &"" else 0.4)
	_drip(before)
	_water.set_shader_parameter(&"far", _far)
	_water.set_shader_parameter(&"covered", _now[&"covered"])
	_water.set_shader_parameter(&"flow", fmod(_flow, 1.0))
	_water.set_shader_parameter(&"wet_left", _now[&"left"])
	_water.set_shader_parameter(&"wet_right", _now[&"right"])
	var head := get_skeleton().global_basis * get_skeleton().get_bone_global_pose(_head).basis
	_skin.set_shader_parameter(&"head_up", (npc.gestures.get_skeleton().global_basis.inverse() * head.y).normalized())
	for part: StringName in [&"cry", &"mouth", &"wail"]:
		_skin.set_shader_parameter(part, _now[part])
	_skin.set_shader_parameter(&"shiver", _flow * 6.0)
	for lids in npc.gestures._eyes:
		lids.set_shader_parameter(&"squeeze", _now[&"squeeze"])


## A bead that reaches the jaw falls as a drop
func _drip(before: float) -> void:
	for side in 2:
		if _now[[&"left", &"right"][side]] < 0.6:
			continue
		for outer in 2:
			var start := 0.47 * side + 0.31 * outer + 0.05
			if floorf(_flow - start) == floorf(before - start):
				continue
			for drop in _drops:
				if drop.time >= 0.0:
					continue
				var head := get_skeleton().get_global_transform_interpolated() * get_skeleton().get_bone_global_pose(_head)
				drop.time = 0.0
				drop.landed = false
				drop.speed = npc.global_basis.z * 0.05
				drop.node.global_position = head * (CHIN[outer] * Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0))
				drop.node.show()
				break


## Drops are larger seen from further off, or nobody would notice them
func _cry_drops(delta: float) -> void:
	var large := lerpf(1.0, FAR_DROPS, _far)
	for drop in _drops:
		if drop.time < 0.0:
			continue
		drop.time += delta
		if drop.landed:
			var gone := drop.time / SPLASH
			drop.node.scale = Vector3(1.0 + 1.8 * gone, 0.35 * (1.0 - gone) + 0.02, 1.0 + 1.8 * gone) * large
			if gone >= 1.0:
				drop.time = -1.0
				drop.node.hide()
			continue
		drop.speed.y -= DROP_FALL * delta
		drop.node.global_position += drop.speed * delta
		drop.node.scale = Vector3(1.0, 1.0 + minf(-drop.speed.y * 0.7, 0.9), 1.0) * minf(drop.time * 12.0 + 0.3, 1.0) * large
		if drop.node.global_position.y < npc.global_position.y + 0.012:
			drop.landed = true
			drop.time = 0.0

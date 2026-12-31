## What changes on him in the fight: the whole spear or its two halves, the light in his eyes,
## the long chains, his whetstone and cloth, and the splinters. restore() puts the whole spear back
extends Node

const Chain := preload("res://characters/enemies/mezu/mezu_chain.gd")
const Solids := preload("res://characters/enemies/mezu/mezu_solids.gd")
const OWN_ARM := {&"mixamorig_LeftHand": [11, 13], &"mixamorig_RightHand": [12, 14]}
const EYES: Array[Vector3] = [Vector3(0.088, 2.755, 0.215), Vector3(-0.088, 2.755, 0.215)]
const AMBER := Color(1.0, 0.62, 0.18)
const EYE_SIZE := 0.017
const OUT_TIME := 0.2
const BACK_TIME := 0.3
const FLASH := 1.8
const TOOLS := preload("res://assets/pass/mezu_tools.glb")
const TOOL_LOOK := preload("res://assets/pass/mezu_spear.tres")
const CLOTH := preload("res://assets/sfx/life/cloth_1.wav")
const CLINK := preload("res://assets/sfx/enemies/mezu/chain_step.tres")
const RUB := preload("res://assets/sfx/life/cloth_3.wav")
const STONE_TIMES := {&"sharpen": [Vector2(0.0, 99.0)], &"kneel": [Vector2(2.42, 99.0)], &"edge": [Vector2(0.0, 0.98), Vector2(4.72, 99.0)], &"wipe": [Vector2(0.0, 0.98)]}
const CLOTH_TIMES := {&"wipe": [Vector2(1.2, 5.02)]}
const STROKES: Array[Vector2] = [Vector2(0.3, 1.25), Vector2(2.05, 2.9), Vector2(3.7, 4.85)]
const STOWED := 2.45
const PALM := 0.074
const FINGERS := 0.178
const BARE_LONG := 0.55
const DRAG_LONG := 1.7
const REEL := 1.6
const REEL_LEAST := 0.9
const REEL_MOST := 4.5
const PAY_OUT := 1.4
const LONGEST := 5.6
const CHAIN_END := 0.2
const DRAWS_BACK := 30.0
const SHORTEST := 1.15
const CHEST := 0.75
const FAR_OFF := 3.0
const STUBS := {&"mixamorig_LeftHand": &"chain.L", &"mixamorig_RightHand": &"chain.R"}
const STUB_SIZE := 1.3

var whole := true
var glow: float = 0.0: set = _set_glow
var loose := BARE_LONG

var _skeleton: Skeleton3D
var _halves: Array[Node3D] = []
var _spear: Node3D
var _eyes: Array[MeshInstance3D] = []
var _chains := {}
var _slack := {}
var _flying := {}
var _held := {}
var _gone := {}
var _solids := Solids.new()
var _ground := Plane(Vector3.UP, 0.0)
var _stone: MeshInstance3D
var _cloth: MeshInstance3D
var _trail: CPUParticles3D
var _clip: StringName
var _clip_at := 0.0
var _flash: OmniLight3D

@onready var mezu := get_parent() as MezuBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	var model := mezu.get_node(^"Model")
	_spear = model.find_child("yari")
	_skeleton = model.find_child("mezu_body").get_parent()
	for part in ["yari_tip", "yari_butt"]:
		_halves.append(model.find_child(part))
	_make_eyes()
	_make_tools()
	_flash = OmniLight3D.new()
	_flash.light_color = AMBER
	_flash.omni_range = 4.0
	_flash.hide()
	mezu.add_child.call_deferred(_flash)
	var shafts: Array[MeshInstance3D] = [_spear as MeshInstance3D, _halves[0] as MeshInstance3D, _halves[1] as MeshInstance3D]
	_solids.begin(_skeleton, shafts)
	for hand: StringName in [&"mixamorig_RightHand", &"mixamorig_LeftHand"]:
		var chain := Chain.new()
		mezu.add_child.call_deferred(chain)
		_chains[hand] = chain
	restore()

func _process(delta: float) -> void:
	if mezu.is_far_asleep():
		return
	mezu.watch_for_scene()
	_tend(mezu.anim_player.current_animation, mezu.anim_player.current_animation_position if mezu.anim_player.is_playing() else 0.0)
	_move_chains(minf(delta, 1.0 / 30.0))
	var camera := get_viewport().get_camera_3d()
	if glow <= 0.0 or camera == null:
		return
	for eye in _eyes:
		var away := clampf(eye.global_position.distance_to(camera.global_position), 2.0, 20.0)
		eye.basis = Basis.from_scale(Vector3.ONE * EYE_SIZE * away * (1.0 + 0.08 * maxf(away - 7.0, 0.0)))

func _attach(bone: StringName, at: Vector3, child: Node3D) -> void:
	var holder := BoneAttachment3D.new()
	_skeleton.add_child(holder)
	holder.bone_name = bone
	holder.add_child(child)
	child.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).affine_inverse() * Transform3D(Basis(), at)

func _make_eyes() -> void:
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shine.billboard_keep_scale = true
	shine.albedo_texture = GroundBurst._soft_dot()
	shine.albedo_color = AMBER
	shine.disable_fog = true
	shine.render_priority = 5
	for at in EYES:
		var eye := MeshInstance3D.new()
		var spot := QuadMesh.new()
		spot.size = Vector2.ONE
		eye.mesh = spot
		eye.material_override = shine
		eye.layers = MezuBoss.BODY_LAYER
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_attach(&"mixamorig_Head", at, eye)
		_eyes.append(eye)
	glow = 0.0

func _set_glow(amount: float) -> void:
	glow = amount
	for eye in _eyes:
		eye.visible = amount > 0.01
		eye.transparency = 1.0 - clampf(amount, 0.0, 1.0)

func _make_tools() -> void:
	var tools := TOOLS.instantiate()
	_stone = tools.find_child("whetstone")
	_cloth = tools.find_child("cloth")
	var rest := func(bone: String) -> Vector3: return _skeleton.get_bone_global_rest(_skeleton.find_bone(&"mixamorig_RightHand" + bone)).origin
	var wrist: Vector3 = rest.call("")
	var out: Vector3 = (rest.call("Middle1") - wrist).normalized()
	var across: Vector3 = rest.call("Index1") - rest.call("Pinky1")
	var palm := out.cross((across - out * across.dot(out)).normalized())
	if palm.z < 0.0:
		palm = -palm
	for thing: MeshInstance3D in [_stone, _cloth]:
		thing.owner = null
		thing.get_parent().remove_child(thing)
		thing.layers = MezuBoss.BODY_LAYER
		thing.material_override = TOOL_LOOK
		_attach(&"mixamorig_RightHand", wrist + out * FINGERS + palm * PALM, thing)
		thing.basis = _skeleton.get_bone_global_rest(_skeleton.find_bone(&"mixamorig_RightHand")).basis.inverse() * Basis(out, -palm, out.cross(-palm))
		thing.hide()
	tools.free()
	_trail = CPUParticles3D.new()
	_trail.mesh = GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER, Vector3(0.004, 0.032, 0.0035))
	_trail.material_override = GroundBurst.Debris.look(AMBER, 0.0, 2.2)
	_trail.particle_flag_align_y = true
	_trail.amount = 20
	_trail.lifetime = 0.42
	_trail.randomness = 0.5
	_trail.local_coords = false
	_trail.spread = 26.0
	_trail.initial_velocity_min = 1.2
	_trail.initial_velocity_max = 3.4
	_trail.gravity = Vector3(0.0, -7.0, 0.0)
	_trail.scale_amount_min = 0.35
	_trail.emitting = false
	_trail.process_mode = Node.PROCESS_MODE_ALWAYS
	mezu.add_child.call_deferred(_trail)

func _tend(clip: StringName, at: float) -> void:
	if clip != &"leave":
		_stone.visible = _shows(STONE_TIMES, clip, at)
		_cloth.visible = _shows(CLOTH_TIMES, clip, at)
	elif at >= STOWED:
		_stone.hide()
		_cloth.hide()
	var before := _clip_at if clip == _clip and at >= _clip_at else -1.0
	if _clip == &"sharpen" and clip != &"sharpen":
		mezu.stop_whetting()
		_flash.hide()
	_clip = clip
	_clip_at = at
	var rubs := clip == &"sharpen" and mezu.anim_player.is_playing() and mezu.anim_player.can_process() and STROKES.any(func(stroke: Vector2) -> bool: return at > stroke.x and at < stroke.y - 0.1)
	_trail.emitting = rubs
	if rubs:
		_trail.global_position = _stone.to_global(Vector3(0.0, -0.045, 0.0))
		_trail.direction = (_stone.global_basis.z * _stroke_way() + Vector3.UP * 0.5).normalized()
		_flash.global_position = _trail.global_position
		_flash.omni_range = 1.7
		_flash.light_energy = randf_range(0.1, 0.3)
		_flash.show()
	elif clip == &"sharpen" and _flash.visible:
		_flash.hide()
	match clip:
		&"sharpen":
			for i in STROKES.size():
				if _passes(before, at, STROKES[i].x):
					mezu.whet(i)
		&"kneel":
			if _passes(before, at, 1.28):
				mezu.kneel_down()
			elif _passes(before, at, 2.35):
				mezu.play_sound(CLOTH)
		&"edge":
			if _passes(before, at, 0.9) or _passes(before, at, 4.65):
				mezu.play_sound(CLOTH)
		&"wipe":
			if _passes(before, at, 0.9) or _passes(before, at, 5.0):
				mezu.play_sound(CLOTH)
			elif _passes(before, at, 2.0) or _passes(before, at, 3.25):
				mezu.play_sound(RUB)
		&"leave":
			if _passes(before, at, 2.36):
				mezu.play_sound(CLOTH)
			elif _passes(before, at, 3.1):
				mezu.play_sound(CLINK)
			elif _passes(before, at, 3.35):
				mezu.play_sound(mezu.hoof_sound)
		&"rise":
			if _passes(before, at, 0.7):
				mezu.play_sound(mezu.hoof_sound)

func _passes(before: float, now: float, at: float) -> bool:
	return before >= 0.0 and before < at and now >= at

func _shows(times: Dictionary, clip: StringName, at: float) -> bool:
	return times.has(clip) and times[clip].any(func(span: Vector2) -> bool: return at >= span.x and at <= span.y)

func _stroke_way() -> float:
	return -signf(_stone.global_basis.z.dot(_spear.global_basis.z))

func _drawn_at() -> Transform3D:
	return _skeleton.global_transform if mezu.in_scene else _skeleton.get_global_transform_interpolated()

func hand_place(bone: StringName) -> Vector3:
	return _drawn_at() * mezu.life.bend * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin

func shaft() -> PackedVector3Array:
	var box := (_spear as MeshInstance3D).get_aabb()
	var along := box.get_longest_axis() * box.get_longest_axis_size() / 2.0
	return PackedVector3Array([_spear.global_transform * (box.get_center() - along), _spear.global_transform * (box.get_center() + along)])

func keep_up() -> void:
	_move_chains(0.0)

func spark() -> void:
	var at := _stone.to_global(Vector3(0.0, -0.045, 0.0))
	var camera := get_viewport().get_camera_3d()
	var far := clampf(at.distance_to(camera.global_position) / 8.0, 1.0, 4.0) if camera != null else 1.0
	_chips(at, roundi(9 * (1.0 + far) / 2.0), AMBER, 0.022 * far, 2.0 * (1.0 + far) / 2.0, true)
	_flash.global_position = at
	_flash.omni_range = 4.0
	_flash.light_energy = FLASH * minf(far - 1.0, 1.0)
	_flash.show()
	var fading := create_tween()
	fading.tween_property(_flash, ^"light_energy", 0.0, 0.3)
	fading.tween_callback(_flash.hide)

func splinter(share: float) -> void:
	var middle := (hand_place(&"mixamorig_RightHand") + hand_place(&"mixamorig_LeftHand")) / 2.0
	_chips(middle, roundi(46 * share), Color(0.72, 0.55, 0.34), 0.07, 5.0 * (0.4 + 0.6 * share), false)

func snap() -> void:
	splinter(1.0)
	_show_whole(false)

func _chips(at: Vector3, count: int, color: Color, size: float, speed: float, lit: bool) -> void:
	var chips := CPUParticles3D.new()
	chips.mesh = GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER, Vector3(size * (0.4 if lit else 0.75), size * (1.4 if lit else 3.0), size * (0.3 if lit else 0.5)))
	chips.material_override = GroundBurst.Debris.look(color, 9.0, 1.5 if lit else 0.0)
	chips.scale_amount_min = 0.35
	chips.scale_amount_max = 1.5
	chips.amount = count
	chips.one_shot = true
	chips.explosiveness = 0.95
	chips.lifetime = 0.45 if lit else 1.1
	chips.direction = Vector3.UP
	chips.spread = 100.0
	chips.initial_velocity_min = speed * 0.4
	chips.initial_velocity_max = speed
	chips.gravity = Vector3(0.0, -9.8, 0.0)
	chips.emitting = false
	mezu.get_parent().add_child(chips)
	chips.process_mode = Node.PROCESS_MODE_ALWAYS
	chips.global_position = at
	chips.finished.connect(chips.queue_free)
	chips.restart()

func _show_whole(on: bool) -> void:
	whole = on
	_spear.visible = on
	for half in _halves:
		half.visible = not on
	for bone: StringName in STUBS:
		if not _gone.has(bone):
			_skeleton.set_bone_pose_scale(_skeleton.find_bone(STUBS[bone]), Vector3.ONE * (STUB_SIZE if on else 0.001))

func restore() -> void:
	_show_whole(true)
	glow = 0.0
	pull_chains_in()

func pull_chains_in() -> void:
	loose = BARE_LONG
	_flying.clear()
	_held.clear()

## The cuff of this arm is off. Its chain falls to the ground
func drop_chain(bone: StringName) -> void:
	_gone[bone] = true
	(_chains[bone] as Chain).let_go(_elbow(bone), hand_place(bone), _wound(_slack.get(bone, 0.0)), _slack.get(bone, 0.0) > 0.1)

func fade_chains(left: float) -> void:
	for chain: Chain in _chains.values():
		chain.fade(left)

func cuff_place(bone: StringName) -> Vector3:
	return hand_place(STUBS[bone])

## How high a point is over the slope he stands on
func above_ground(point: Vector3) -> float:
	return _ground.distance_to(point)

func _elbow(bone: StringName) -> Vector3:
	return hand_place(&"mixamorig_LeftForeArm" if bone == &"mixamorig_LeftHand" else &"mixamorig_RightForeArm")

func _wound(long: float) -> float:
	return 1.0 - long / LONGEST * 1.15

func _move_chains(delta: float) -> void:
	if mezu.is_on_floor():
		_ground = Plane(mezu.get_floor_normal(), mezu.global_position)
	elif absf(_ground.distance_to(mezu.global_position)) > FAR_OFF:
		_ground = Plane(Vector3.UP, mezu.global_position)
	var player := mezu.get_player() as Player
	_solids.take(_skeleton, player, _drawn_at())
	for bone: StringName in _chains:
		var chain: Chain = _chains[bone]
		if not chain.is_inside_tree():
			continue
		if not mezu.visible:
			chain.hide()
			continue
		var cuff := cuff_place(bone)
		var long: float = _slack.get(bone, 0.0)
		chain.begin()
		if _gone.has(bone):
			chain.hang(cuff, 0.0, _ground, _solids, OWN_ARM[bone], delta)
			chain.finish(true)
			continue
		if _flying.has(bone):
			var way: Array = _flying[bone]
			long = chain.pull(cuff, way[0], way[1], mezu.global_position, _solids, delta)
			if _held.has(bone) or way.any(func(point: Vector3) -> bool: return _solids.before_hero(point, mezu.global_position) != point):
				_held[bone] = move_toward(_held.get(bone, mezu.whirl_outer), maxf(_solids.room_to_hero(mezu.global_position), SHORTEST), DRAWS_BACK * delta)
		else:
			var want := 0.0 if whole else loose
			long = maxf(want, long - clampf(long * REEL, REEL_LEAST, REEL_MOST) * delta) if long > want else minf(want, long + PAY_OUT * delta)
			if long > 0.1 and _slack.get(bone, 0.0) <= 0.1:
				chain.start_over()
			if long > 0.1:
				chain.hang(cuff, long, _ground, _solids, OWN_ARM[bone], delta)
		_slack[bone] = long
		chain.wind(_elbow(bone), hand_place(bone), _wound(long))
		chain.finish(long > 0.1)

func lash_chain(elapsed: float, from: float, until: float, reach: float) -> void:
	var out := smoothstep(from - OUT_TIME, from, elapsed) * (1.0 - smoothstep(until, until + BACK_TIME, elapsed))
	if out < 0.03 or elapsed > until + BACK_TIME * 0.4:
		_flying.erase(&"mixamorig_RightHand")
		return
	var cuff := cuff_place(&"mixamorig_RightHand")
	var end := mezu.global_position - mezu.global_basis.z * reach + Vector3.UP * 0.12
	var stop := _solids.before_hero(end, mezu.global_position)
	if stop != end:
		end = Vector3(stop.x, _solids.hero_feet().y + CHEST, stop.z)
	var tip := cuff.lerp(end, out)
	if elapsed < from:
		tip.y -= sin(out * PI) * 0.7
	_flying[&"mixamorig_RightHand"] = [cuff.lerp(tip, 0.55) + Vector3.UP * (0.25 - (1.0 - out)), tip]

func whirl_chains(elapsed: float, from: float, until: float, reach: float) -> void:
	reach -= CHAIN_END
	loose = lerpf(BARE_LONG, DRAG_LONG, smoothstep(0.3, from - 0.4, elapsed) * (1.0 - smoothstep(until + 0.5, until + 1.4, elapsed)))
	var out := smoothstep(from - 0.25, from, elapsed) * (1.0 - smoothstep(until - 0.05, until + 0.3, elapsed))
	for bone: StringName in _chains:
		if out < 0.05 or elapsed > until + 0.1:
			_flying.erase(bone)
			continue
		var cuff := cuff_place(bone)
		var far := minf(reach, _held.get(bone, reach))
		var way := ((cuff - mezu.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
		var tip := mezu.global_position + way.rotated(Vector3.UP, -0.5) * lerpf(1.0, far, out)
		tip.y = lerpf(cuff.y, mezu.global_position.y + 0.75, out)
		var middle := mezu.global_position + way.rotated(Vector3.UP, -0.1) * lerpf(1.0, maxf(far * 0.62, 1.0), out)
		middle.y = lerpf(cuff.y, tip.y, 0.35)
		_flying[bone] = [middle, tip]

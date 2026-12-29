extends Node

const EYE_SHUT := 0.5
const EYE_RESTS := 0.93
const EMBER := preload("res://characters/enemies/enma/enma_ember.gdshader")
const StampFire := preload("res://characters/enemies/enma/fire/enma_stamp_fire.gd")
const BRUSH := preload("res://assets/summit/enma_brush.glb")
const SPEAR := preload("res://assets/summit/enma_spear.glb")
const CAGE := preload("res://assets/cave/gozu_cage.glb")
const Chain := preload("res://characters/enemies/gozu/gozu_chain.gd")
const Page := preload("res://characters/enemies/enma/enma_page.gd")
const Pen := preload("res://characters/enemies/enma/enma_pen.gd")
const Steps := preload("res://characters/enemies/boss/boss_steps.gd")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Seal := preload("res://characters/enemies/enma/enma_seal.gd")
const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const GO := 0.4
const LETS_GO := 0.24
const FALLS := 0.4
const STAMP_DEEP := 4.9
const SPEAR_DEEP := 9.8
const SPEAR_BITES := 0.12
const SPEAR_UP := Vector2(0.6, 0.82)
const PALM := Vector3(-0.65, 0.0, -0.76)
const STAMP_ASIDE := 0.3
const SPEAR_ASIDE := 0.38
const INTO_PALM := Vector2(0.7, 0.83)
const OUT_OF_PALM := Vector2(2.92, 3.05)
const SPEAR_DOWN := Vector2(2.97, 3.25)
const STAMP_UP := 0.22
const GRABS := 0.84
const STAMP_STANDS := 0.92
const SLIDES := {&"slam": Vector4(0.98, 1.08, 1.62, 1.85), &"ignite": Vector4(1.2, 1.3, 1.9, 2.15)}
const SLIDE := {&"slam": 0.09, &"ignite": 0.13}
const CAGE_SIZE := 2.1
const CAGE_SWING := 4.5
const CAGE_HANGS := 1.12
const CAGE_SPOT := Vector3(1.9, 0.0, -3.0)
const CAGE_WIDE := 0.42
const CAGE_LAG := 0.24
const CHAIN_UP := Vector2(0.5, 0.78)
const CAGE_UP := Vector2(0.86, 1.3)
const CAGE_DROPS := Vector2(2.97, 3.14)
const CHAIN_FALLS := Vector2(3.26, 3.4)
const CHAIN_THROUGH_FIST := 0.17
const CHAIN_TAIL := 0.55
const CHAIN_SAG := 0.1
const CAGE_SINKS := Vector2(3.32, 3.72)
const POT := Vector3(-0.613, 1.84, 1.6)
const POT_SIZE := 1.8
const STAMP_RESTS := Vector2(-1.23, 1.6)
const BRUSH_LEANS := 0.56
const BRUSH_LOWER := 0.075
const LEAN_TIME := 0.3
const STAMP_KINDLES := 0.2
const INK_FLIES := 0.75
const INK_LANDS := Vector3(-1.3, 0.12, 3.9)
const ROLL_LANDS := Vector3(-0.2, 0.12, 3.4)
const BRUSH_LANDS := Vector3(-2.4, 0.12, 4.6)
const INK_BURNS := 0.7
const WINDS_UP := 1.4

var ember := ShaderMaterial.new()
var things: Material
var big: Array[Node3D] = []

var _weapon: BoneAttachment3D
var _stamp: MeshInstance3D
var _scroll: MeshInstance3D
var _scroll_paper: MeshInstance3D
var _tied: Mesh
var _winds: Tween
var _turns: Tween
var _brush: MeshInstance3D
var _spear: MultiMeshInstance3D
var _cage: MultiMeshInstance3D
var _chain: Chain
var _glow: ShaderMaterial
var _glow_tween: Tween
var _fire: StampFire
var _ablaze := 0.0
var _desk_stamp: MeshInstance3D
var _laid_brush: MeshInstance3D
var _pot: MeshInstance3D
var _page: Page
var _pen: Pen
var _skeleton: Skeleton3D
var _body: MeshInstance3D
var _ink_tween: Tween
var _ink_burns := ShaderMaterial.new()
var _swinging := false
var _stamp_rest: Transform3D
var _spear_rest: Transform3D
var _stamp_drop := 0.0
var _spear_drop := 0.0
var _spear_aside := 0.0
var _door := Vector3.ZERO
var _swap: Tween
var _back: Tween
var _lost := false
var _lost_from: Transform3D
var _lost_fall := 0.0
var _cage_spot := Vector3.ZERO
var _cage_lands := Vector3.ZERO
var _cage_fire: MultiMeshInstance3D
var _cage_sparks: GPUParticles3D
var _burns := false

@onready var enma := get_parent() as EnmaBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	ember.shader = EMBER
	_glow = ember.duplicate()
	_glow.set_shader_parameter(&"warmth", 0.06)
	_glow.set_shader_parameter(&"shine", 0.75)
	_glow.set_shader_parameter(&"coal", Color(0.16, 0.1, 0.09))
	var model: Node3D = enma.get_node(^"Model")
	_stamp = model.find_child("stamp", true, false)
	_scroll = model.find_child("scroll", true, false)
	_tied = _scroll.mesh
	_scroll.mesh = Page.long_rod(_tied, Page.FIGHT_WIDE / 4.0, Page.FIGHT_GRIP)
	_scroll_paper = MeshInstance3D.new()
	_scroll_paper.mesh = Page._wound_paper(Page.HELD_ROLL)
	_scroll_paper.material_override = Page.wound_look()
	_scroll_paper.layers = _scroll.layers
	_scroll.add_child(_scroll_paper)
	_wind_scroll(1.0)
	_body = model.find_child("enma_body", true, false)
	(_body.get_parent() as Skeleton3D).skeleton_updated.connect(_show_eyes)
	things = _stamp.mesh.surface_get_material(0)
	_brush = MeshInstance3D.new()
	_brush.mesh = _mesh_of(BRUSH, "brush")
	_hold(_brush)
	_brush.translate_object_local(Vector3.FORWARD * BRUSH_LOWER)
	_spear = _conjured(_mesh_of(SPEAR, "spear"))
	_hold(_spear)
	_stamp_rest = _stamp.transform
	_spear_rest = _stamp_rest * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_cage = _conjured(_mesh_of(CAGE, "cage"))
	_cage.layers = EnmaBoss.BODY_LAYER
	_cage.top_level = true
	_cage.hide()
	add_child(_cage)
	_chain = Chain.new()
	add_child(_chain)
	_chain.material_override = _glow
	_chain.layers = EnmaBoss.BODY_LAYER
	_chain.hide()
	_fire = StampFire.round_stamp(self, _stamp)
	_cage_fire = _tongues(5)
	_cage_sparks = Sparks.make(110, 0.8, 0.09, Vector2(0.4, 1.8), 0.7, 180.0, -3.0)
	add_child(_cage_sparks)
	_show_glow(1.0)

func _mesh_of(scene: PackedScene, part: String) -> Mesh:
	var made := scene.instantiate()
	var mesh := (made if made is MeshInstance3D else made.find_child(part, true, false) as MeshInstance3D).mesh
	made.free()
	return mesh

func _conjured(mesh: Mesh) -> MultiMeshInstance3D:
	var thing := MultiMeshInstance3D.new()
	thing.multimesh = MultiMesh.new()
	thing.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	thing.multimesh.mesh = mesh
	thing.multimesh.instance_count = 1
	thing.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	thing.material_override = _glow
	return thing

func _hold(thing: GeometryInstance3D) -> void:
	thing.layers = EnmaBoss.BODY_LAYER
	_stamp.get_parent().add_child(thing)
	thing.transform = _stamp.transform
	thing.hide()

func _tongues(count: int) -> MultiMeshInstance3D:
	var fire := Flames.blocks(count)
	fire.top_level = true
	fire.hide()
	add_child(fire)
	return fire

func set_desk(desk: Node3D) -> void:
	if desk == null:
		return
	_page = Page.new()
	desk.add_child(_page)
	_page.make(_tied, EnmaBoss.BODY_LAYER)
	_page.stroke_began.connect(_on_stroke)
	_page.tree_exiting.connect(_forget_desk)
	_pen = Pen.new()
	_pen.page = _page
	_pen.brush = _brush
	_pen.enma = enma
	_skeleton = enma.get_node(^"Model").find_child("Skeleton3D", true, false)
	Steps.on(enma, _skeleton).stepped.connect(func(_side: int, place: Vector3) -> void: GroundBurst.spawn(enma.get_parent(), Vector3(place.x, enma.global_position.y, place.z), 0.35, 0.0, 0.35))
	_skeleton.add_child(_pen)
	_skeleton.skeleton_updated.connect(_hold_roll)
	_ink_burns.shader = EMBER
	_ink_burns.set_shader_parameter(&"own", 1.0)
	_desk_stamp = _lay(desk, _stamp.mesh, null)
	_desk_stamp.global_transform = enma.stamp_rest()
	var down := -_desk_stamp.basis.z.normalized()
	_desk_stamp.basis = Basis(Quaternion(down, Vector3.DOWN)) * _desk_stamp.basis
	var side := _desk_stamp.basis.x
	_desk_stamp.basis = Basis(Vector3.UP, -wrapf(atan2(-side.z, side.x), -PI / 4.0, PI / 4.0)) * _desk_stamp.basis
	_desk_stamp.position = Vector3(STAMP_RESTS.x, enma.desk_height() + STAMP_STANDS, STAMP_RESTS.y)
	_pen.stamp = _stamp
	_pen.stamp_stands = _desk_stamp
	_pen.stamp_hits = Vector3(EnmaBoss.NAME_AT.x, enma.desk_height() + STAMP_STANDS, EnmaBoss.NAME_AT.y)
	_laid_brush = _lay(desk, _brush.mesh, null)
	_laid_brush.hide()
	_pot = _lay(desk, _mesh_of(BRUSH, "ink_pot"), null)
	_stand_pot()

func _hold_roll() -> void:
	if _page == null or not _page.is_visible_in_tree() or not _page.holds_roll():
		return
	_scroll.hide()
	_page.hold(_scroll, _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("mixamorig_LeftHandMiddle3")).origin)

func _let_go_roll() -> void:
	_scroll.show()
	if _page != null:
		_page.let_go_roll()

func _forget_desk() -> void:
	_scroll.show()
	if _turns != null:
		_turns.kill()
	if _ink_tween != null:
		_ink_tween.kill()
	_pen.active = false
	_pen = null
	_page = null
	_pot = null
	_laid_brush = null
	_desk_stamp = null

func _stand_pot() -> void:
	if _ink_tween != null:
		_ink_tween.kill()
	_pot.transform = Transform3D(Basis.from_scale(Vector3.ONE * POT_SIZE), POT)
	_pot.material_override = null
	_laid_brush.material_override = null
	_pot.show()

func _lay(desk: Node3D, mesh: Mesh, look: Material) -> MeshInstance3D:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	thing.material_override = look
	desk.add_child(thing)
	return thing

func write_with_brush() -> void:
	_brush.show()
	_stamp.hide()
	if _desk_stamp != null:
		_desk_stamp.show()
		_laid_brush.hide()
		_stand_pot()

func lay_brush_down() -> void:
	_brush.hide()
	if _laid_brush != null:
		_laid_brush.global_transform = _brush.global_transform
		_laid_brush.show()
		var stood := _laid_brush.transform
		_ink_tween = create_tween()
		_ink_tween.tween_method(_lean_brush.bind(stood), 0.0, 1.0, LEAN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func take_stamp() -> void:
	_brush.hide()
	_stamp.show()
	if _desk_stamp != null:
		_desk_stamp.hide()

func _lean_brush(share: float, stood: Transform3D) -> void:
	var up := stood.basis.z.normalized()
	var tip := stood * Pen.TIP
	var turn := Basis(Quaternion(up, up.slerp(Vector3.UP.rotated(Vector3.RIGHT, BRUSH_LEANS), share).normalized()))
	_laid_brush.transform = Transform3D(turn * stood.basis, tip - turn * stood.basis * Pen.TIP)

func _on_stroke() -> void:
	if enma.brush_sound != null:
		Spot.play_at(enma.get_parent(), enma.brush_sound, _brush.global_position, 30.0, -4.0)

func clear_ink() -> void:
	if _pot != null:
		_pot.hide()
		_laid_brush.hide()
		_page.feed_roll().hide()
		_page.tear()
		_let_go_roll()

func throw_ink() -> void:
	if _ink_tween != null:
		_ink_tween.kill()
	_ink_tween = create_tween().set_parallel()
	_ink_tween.tween_method(_fly.bind(_pot, _pot.transform, INK_LANDS, Vector3(1.0, 0.3, 0.5).normalized() * 7.6), 0.0, 1.0, INK_FLIES)
	_ink_tween.tween_method(_fly.bind(_laid_brush, _laid_brush.transform, BRUSH_LANDS, Vector3(1.0, 0.2, 0.3).normalized() * 6.4), 0.0, 1.0, INK_FLIES * 1.15)
	var roll := _page.feed_roll()
	_ink_tween.tween_method(_fly.bind(roll, roll.transform, ROLL_LANDS, Vector3(0.2, 0.3, 1.0).normalized() * 8.2), 0.0, 1.0, INK_FLIES * 1.05)
	_ink_tween.chain().tween_callback(_light_ink)
	_ink_tween.chain().tween_method(_burn_ink, 1.0, 0.0, INK_BURNS)
	_ink_tween.chain().tween_callback(clear_ink)

func _fly(share: float, thing: Node3D, from: Transform3D, lands: Vector3, spin: Vector3) -> void:
	var at := from.origin.lerp(lands, share)
	at.y = lerpf(from.origin.y, lands.y, share) + 4.0 * 0.9 * share * (1.0 - share)
	thing.transform = Transform3D(Basis(spin.normalized(), spin.length() * share * share) * from.basis, at)

func _light_ink() -> void:
	_burn_ink(1.0)
	for thing: MeshInstance3D in [_pot, _laid_brush, _page.feed_roll()]:
		if thing == _page.feed_roll():
			_page.burn_feed(_ink_burns)
		else:
			thing.material_override = _ink_burns
		Sparks.burst(self, thing.global_position, 12, Vector2(0.8, 2.6), 0.3)

func _burn_ink(left: float) -> void:
	_ink_burns.set_shader_parameter(&"shown", left)

func tear_page() -> void:
	_page.tear()
	_page.glow(EnmaBoss.NAME_AT)

func hide_desk_things(gone: bool) -> void:
	if _page == null:
		return
	_page.visible = not gone
	if gone:
		_desk_stamp.hide()
		clear_ink()

func weapon_place() -> Transform3D:
	return _stamp.global_transform

func stamp_mesh() -> Mesh:
	return _stamp.mesh

func scroll_mesh() -> Mesh:
	return _tied

func show_scroll(on: bool) -> void:
	_scroll.visible = on

func scroll_place() -> Node3D:
	return _scroll

func _wind_scroll(share: float) -> void:
	_scroll_paper.transform = Transform3D(Basis.from_scale(Vector3(Page.IN_HAND * share, Page.IN_HAND * share, Page.FIGHT_SIZE / 2.0)), Vector3(0.0, 0.0, Page.FIGHT_GRIP))

func pay_out_scroll() -> void:
	if _winds != null:
		_winds.kill()
	_scroll_paper.hide()

func wind_scroll_up(from: float) -> void:
	_wind_scroll(from)
	_scroll_paper.show()
	_winds = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_winds.tween_method(_wind_scroll, from, 1.0, WINDS_UP).set_trans(Tween.TRANS_SINE)

func turn_body(angle: float, seconds: float) -> void:
	if _pen == null:
		return
	if _turns != null:
		_turns.kill()
	_turns = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_turns.tween_property(_pen, ^"twist", angle, seconds).set_trans(Tween.TRANS_SINE)

func spear_grip() -> Vector3:
	return _spear.global_position

func spear_tip(floor_height: float) -> Vector3:
	var tip := _spear_point()
	return Vector3(tip.x, floor_height, tip.z)

func take_spear() -> void:
	_drop_all()
	_swap_from_seal()
	_swap.tween_callback(_spear.show).set_delay(SPEAR_UP.x)
	_swap.tween_method(_drop_spear, SPEAR_DEEP, 0.0, SPEAR_UP.y - SPEAR_UP.x).set_delay(SPEAR_UP.x).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swap.tween_callback(_grab).set_delay(GRABS)
	_swap.tween_callback(_open_seal.bind(1.0)).set_delay(SPEAR_DOWN.x - 0.12)
	_swap.tween_method(_drop_spear, 0.0, SPEAR_DEEP, SPEAR_DOWN.y - SPEAR_DOWN.x).set_delay(SPEAR_DOWN.x).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swap.tween_callback(_spear.hide).set_delay(SPEAR_DOWN.y)
	_swap.tween_callback(_return_stamp).set_delay(SPEAR_DOWN.y - 0.02)
	_spear_aside = 1.0
	_swap.tween_method(_set_aside, 1.0, 0.0, INTO_PALM.y - INTO_PALM.x).set_delay(INTO_PALM.x).set_trans(Tween.TRANS_SINE)
	_swap.tween_method(_set_aside, 0.0, 1.0, OUT_OF_PALM.y - OUT_OF_PALM.x).set_delay(OUT_OF_PALM.x).set_trans(Tween.TRANS_SINE)

func take_cage() -> void:
	_drop_all()
	_swap_from_seal()
	_swap.tween_callback(_open_pit).set_delay(CHAIN_UP.x - 0.1)
	_swap.tween_callback(_grab).set_delay(GRABS)
	_swap.tween_callback(_burst_out).set_delay(CAGE_UP.x + 0.12)
	_swap.tween_callback(_cage_crashes).set_delay(CAGE_DROPS.y)
	_swap.tween_callback(_open_seal.bind(0.5)).set_delay(3.34)
	_swap.tween_callback(_return_stamp).set_delay(3.44)
	_swap.tween_callback(_drop_all).set_delay(CAGE_SINKS.y)
	_swinging = true

func _swap_from_seal() -> void:
	if _swap != null:
		_swap.kill()
	_show_glow(1.0)
	_stamp_drop = 0.0
	_swap = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_swap.tween_callback(_open_seal.bind(0.75)).set_delay(LETS_GO - 0.12)
	_swap.tween_method(_drop_stamp, 0.0, STAMP_DEEP, FALLS).set_delay(LETS_GO).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swap.tween_callback(_splash_seal).set_delay(LETS_GO + FALLS * 0.66)
	_swap.tween_callback(_stamp.hide).set_delay(LETS_GO + FALLS)

func _open_seal(seconds: float) -> void:
	_door = _grip()
	_light_seal(Vector3(_door.x, enma.global_position.y, _door.z), 1.9, seconds)

func _light_seal(at: Vector3, width: float, seconds: float) -> void:
	Seal.press(enma.get_parent(), Transform3D(Basis(Vector3.UP, enma.global_rotation.y), at), width, seconds, seconds + 1.6)
	var spots: Array[Vector3] = []
	for i in 16:
		var side := Vector3(width * 0.4, 0.0, width * 0.4 * (i % 4 - 1.5) / 2.0)
		spots.append(side.rotated(Vector3.UP, enma.global_rotation.y + PI / 2.0 * (i / 4)))
	Flames.spawn(enma.get_parent(), at, spots, Vector2(0.35, 0.75) * sqrt(width), seconds, 1.8).set(&"rise", 0.12)
	enma.play_sound(enma.ghost_sound)

func _splash_seal() -> void:
	Sparks.burst(enma.get_parent(), Vector3(_door.x, enma.global_position.y + 0.15, _door.z), 24, Vector2(3.0, 7.0), 0.4)
	enma.play_sound(enma.stamp_sound)

func _grab() -> void:
	enma.play_sound(enma.lay_sound)
	Sparks.burst(enma.get_parent(), _grip(), 8, Vector2(1.0, 3.0), 0.15, 0.5)

func _drop_stamp(below: float) -> void:
	_stamp_drop = below

func _drop_spear(below: float) -> void:
	_spear_drop = below

func _set_aside(amount: float) -> void:
	_spear_aside = amount

func _return_stamp() -> void:
	_stamp_drop = STAMP_DEEP
	_stamp.show()
	if _back != null:
		_back.kill()
	_back = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_back.tween_method(_drop_stamp, STAMP_DEEP, 0.0, STAMP_UP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_back.tween_callback(_grab)

func lose_stamp() -> void:
	_lost = true
	_lost_from = _stamp.global_transform
	var fall := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS if get_tree().paused else Tween.TWEEN_PAUSE_STOP)
	fall.tween_property(self, ^"_lost_fall", 1.0, sqrt(maxf(_lost_from.origin.y - enma.global_position.y - STAMP_STANDS, 0.05) / 9.0)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(enma.hit_ground.bind(1.4, 0.5))

func _fall_from_hand() -> void:
	var straight := Basis(Quaternion((-_lost_from.basis.z).normalized(), Vector3.DOWN)) * _lost_from.basis
	var ground := Vector3(_lost_from.origin.x, enma.global_position.y + STAMP_STANDS, _lost_from.origin.z)
	_stamp.global_transform = Transform3D(_lost_from.basis, _lost_from.origin).interpolate_with(Transform3D(straight, ground), _lost_fall)

func _open_pit() -> void:
	_cage_spot = enma.global_transform * CAGE_SPOT
	_light_seal(_cage_spot, 3.0, 0.9)

func _burst_out() -> void:
	enma.play_sound(enma.erupt_sound)
	enma.kick(1.5)
	Sparks.burst(enma.get_parent(), _cage_spot + Vector3.UP * 0.4, 40, Vector2(3.0, 8.0), 0.9)
	GroundBurst.spawn(enma.get_parent(), _cage_spot, 1.2, 0.0, 1.0).to_stone(EnmaBoss.ASH, EnmaBoss.ROCK)

func _cage_crashes() -> void:
	enma.play_sound(enma.crash_sound)
	enma.kick(3.0)
	Sparks.burst(enma.get_parent(), _cage_lands + Vector3.UP * 0.4, 40, Vector2(3.0, 8.0), 0.9)
	GroundBurst.spawn(enma.get_parent(), _cage_lands, 1.5, 0.0, 1.6).to_stone(EnmaBoss.ASH, EnmaBoss.ROCK)
	_light_seal(_cage_lands, 3.0, 0.7)

func cage_meets(point: Vector3) -> bool:
	var to_cage := (_cage.global_position - enma.global_position) * Vector3(1.0, 0.0, 1.0)
	var to_point := (point - enma.global_position) * Vector3(1.0, 0.0, 1.0)
	return to_cage.angle_to(to_point) <= CAGE_WIDE

func _show_glow(amount: float) -> void:
	_glow.set_shader_parameter(&"shown", amount)

func let_go() -> void:
	show_scroll(true)
	for stamp in big:
		if is_instance_valid(stamp):
			stamp.queue_free()
	big.clear()
	if _swap != null:
		_swap.kill()
		_swap = null
	var returns := _back != null and _back.is_running()
	if not returns and (_stamp_drop > 0.0 or not _stamp.visible and not _brush.visible):
		_open_seal(0.3)
		_return_stamp()
	if not _spear.visible and not _cage.visible:
		_drop_all()
		return
	if _glow_tween != null:
		_glow_tween.kill()
	_swinging = false
	_cage_sparks.emitting = false
	_glow_tween = create_tween()
	_glow_tween.tween_method(_show_glow, 1.0, 0.0, GO)
	_glow_tween.tween_callback(_drop_all)

func _drop_all() -> void:
	if _glow_tween != null:
		_glow_tween.kill()
	_spear.hide()
	_spear_drop = 0.0
	_spear_aside = 0.0
	_cage.hide()
	_chain.hide()
	_cage_sparks.emitting = false
	_swinging = false

func burn(on: bool) -> void:
	_burns = on

func reset(met: bool) -> void:
	let_go()
	if _glow_tween != null:
		_glow_tween.kill()
	_drop_all()
	if _back != null:
		_back.kill()
	_stamp_drop = 0.0
	_stamp.show()
	burn(false)
	take_stamp()
	hide_desk_things(met)
	if _page != null and not met:
		_page.fresh()
		_laid_brush.hide()
		_pot.show()

func _process(delta: float) -> void:
	if enma.is_far_asleep():
		return
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	var lives := not enma.is_met() and (enma.is_talking() or (cutscene != null and cutscene.is_playing()))
	enma.anim_player.process_mode = Node.PROCESS_MODE_ALWAYS if lives else Node.PROCESS_MODE_INHERIT
	if _pen != null:
		_pen.active = _page.visible
	if _page != null and _page.visible:
		_skeleton.process_mode = enma.anim_player.process_mode
		if enma.anim_player.current_animation != &"":
			_page.follow(enma.anim_player.current_animation, enma.anim_player.current_animation_position, delta)
	if _lost:
		_fall_from_hand()
	else:
		_place(_stamp, _stamp_rest.translated_local(Vector3.FORWARD * _pushed_down()), _stamp_drop, STAMP_ASIDE * smoothstep(0.0, 0.3, _stamp_drop) * (1.0 - smoothstep(1.2, 2.4, _stamp_drop)))
	_place(_spear, _spear_rest, _spear_drop, SPEAR_ASIDE * _spear_aside)
	if _spear.visible and enma.move == &"spear":
		_drive_spear(enma.moves.spear_strikes())
	if _swinging:
		_swing_cage(enma.moves._elapsed)
	_ablaze = move_toward(_ablaze, 1.0 if _burns and _stamp.visible and _stamp_drop <= 0.0 else 0.0, delta / STAMP_KINDLES)
	_fire.burn(_ablaze if _stamp.visible else 0.0)
	_cage_fire.visible = _cage.visible and _swinging
	if _cage_fire.visible:
		var inside := _cage.global_transform * Vector3(0.0, -0.72, 0.0)
		_cage_sparks.global_position = inside
		for i in 5:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0) * 0.45
			_cage_fire.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.6 + 0.3 * (i % 3))), inside + out))

func _show_eyes() -> void:
	var bones := _body.get_parent() as Skeleton3D
	var skin := _body.get_active_material(0) as ShaderMaterial
	var head := bones.find_bone("mixamorig_Head")
	var in_head := bones.get_bone_global_pose(head) * bones.get_bone_global_rest(head).affine_inverse()
	skin.set_shader_parameter(&"to_head", Projection(in_head.affine_inverse()))
	skin.set_shader_parameter(&"eye_open", Vector2(eye_open("l"), eye_open("r")))

func eye_open(side: String) -> float:
	var bones := _body.get_parent() as Skeleton3D
	var lid := bones.find_bone("lid_" + side)
	var bag := bones.find_bone("bag_" + side)
	var up := bones.get_bone_rest(lid).origin - bones.get_bone_rest(bag).origin
	var gap := (bones.get_bone_pose_position(lid) - bones.get_bone_pose_position(bag)).dot(up) / up.length_squared()
	return clampf(inverse_lerp(EYE_SHUT, EYE_RESTS, gap), 0.0, 1.4)

func _pushed_down() -> float:
	var clip := enma.anim_player.current_animation
	if not SLIDES.has(clip):
		return 0.0
	var span: Vector4 = SLIDES[clip]
	var at := enma.anim_player.current_animation_position
	return float(SLIDE[clip]) * smoothstep(span.x, span.y, at) * (1.0 - smoothstep(span.z, span.w, at))

func _grip() -> Vector3:
	return (_stamp.get_parent() as Node3D).global_transform * _stamp_rest.origin

func _place(thing: Node3D, rest: Transform3D, below: float, aside: float) -> void:
	thing.transform = rest
	thing.global_position += enma.global_basis * PALM * aside
	if below <= 0.0:
		return
	var at := thing.global_position
	var door := _door + enma.global_basis * PALM * aside
	var held := at.lerp(Vector3(door.x, at.y, door.z), smoothstep(0.0, 1.0, below))
	thing.global_position = held + Vector3.DOWN * below

func _swing_cage(seconds: float) -> void:
	var hand := _grip()
	if seconds < CHAIN_UP.x:
		return
	_chain.show()
	if seconds < CAGE_UP.x:
		_chain.span(_cage_spot, _cage_spot.lerp(hand, smoothstep(CHAIN_UP.x, CHAIN_UP.y, seconds)), 0.0)
		return
	_cage.show()
	_cage_sparks.emitting = seconds < CAGE_DROPS.y
	var center := enma.global_position
	var out := ((hand - center) * Vector3(1.0, 0.0, 1.0)).normalized()
	var pulled := smoothstep(CAGE_UP.x + 0.2, CAGE_UP.y + 0.3, seconds)
	out = out.rotated(Vector3.UP, -CAGE_LAG)
	var ring := center + out * lerpf(3.6, CAGE_SWING, pulled) + Vector3.UP * lerpf(2.5, 2.95, pulled)
	var up := (hand - ring).normalized().slerp(Vector3.UP, 0.45).normalized()
	if seconds < CAGE_UP.y:
		var risen := smoothstep(CAGE_UP.x, CAGE_UP.y, seconds)
		ring = (_cage_spot + Vector3.DOWN * 0.4).lerp(ring, risen)
		up = Vector3.UP.slerp(up, risen)
	if seconds < CAGE_DROPS.x:
		_cage_lands = Vector3(ring.x, center.y, ring.z)
	else:
		var fallen := clampf((seconds - CAGE_DROPS.x) / (CAGE_DROPS.y - CAGE_DROPS.x), 0.0, 1.0)
		var stands := CAGE_HANGS * CAGE_SIZE
		ring = _cage_lands + Vector3.UP * lerpf(2.95, stands, fallen * fallen)
		ring.y -= (stands + 0.5) * smoothstep(CAGE_SINKS.x, CAGE_SINKS.y, seconds)
		up = up.slerp(Vector3.UP, fallen).normalized()
	var side := up.cross(out).normalized()
	_cage.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * CAGE_SIZE), ring)
	if seconds > CHAIN_FALLS.x:
		_chain.span(hand.lerp(ring, smoothstep(CHAIN_FALLS.x, CHAIN_FALLS.y, seconds)), ring, CHAIN_SAG)
	else:
		_chain.along(_chain_in_fist(hand, ring, CHAIN_TAIL * smoothstep(GRABS, GRABS + 0.2, seconds)))

func _chain_in_fist(hand: Vector3, ring: Vector3, tail: float) -> PackedVector3Array:
	var through := ((_stamp.get_parent() as Node3D).global_basis * _stamp_rest.basis.z).normalized() * CHAIN_THROUGH_FIST
	if through.dot(ring - hand) < 0.0:
		through = -through
	var points := PackedVector3Array([hand - through + Vector3.DOWN * tail, hand - through, hand + through])
	for i in range(1, Chain.BENDS + 1):
		var k := float(i) / Chain.BENDS
		points.append((hand + through).lerp(ring, k) + Vector3.DOWN * CHAIN_SAG * 4.0 * k * (1.0 - k))
	return points

func _drive_spear(share: float) -> void:
	if share <= 0.0:
		return
	var grip := _spear.global_position
	var reach := _spear_point() - grip
	var axis := reach.cross(Vector3.UP).normalized()
	var low := enma.global_position.y - SPEAR_BITES - grip.y
	var turn := asin(clampf(low / reach.length(), -1.0, 1.0)) - asin(reach.y / reach.length())
	_spear.global_basis = Basis(axis, turn * share) * _spear.global_basis

func _spear_point() -> Vector3:
	return _spear.global_transform * Vector3(0.0, 0.0, _spear.multimesh.mesh.get_aabb().position.z)

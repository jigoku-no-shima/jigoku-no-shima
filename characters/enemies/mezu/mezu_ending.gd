## Mezu's last scene: on his knees he lays the spear down and bows to the one who beat him,
## the shackle breaks off his wrist and rises, and the fog goes with it. Then he fades where he kneels
extends BossEnding

const SHACKLE := preload("res://assets/pass/mezu_shackle.glb")
const PAINT := preload("res://assets/pass/mezu_spear.tres")
const BARE := preload("res://assets/pass/mezu_bare.glb")
const BARE_PAINT := {"L": preload("res://assets/pass/mezu_bare_l.png"), "R": preload("res://assets/pass/mezu_bare_r.png")}
const STUB_IN := Vector3(0.3, 1.0, 0.3)
const THUD := preload("res://assets/sfx/secrets/chest_settle.wav")
const CLOTH := preload("res://assets/sfx/life/cloth_2.wav")
const LAY_DOWN := preload("res://assets/sfx/secrets/tanto_out.wav")
const IRON := preload("res://assets/sfx/world/hammer_1.wav")
const CHAIN := preload("res://assets/sfx/ambience/chain_2.ogg")
const WHOOSH := preload("res://assets/sfx/enemies/heavy_swing.wav")
const PACE := 1.12
const KNEES := 0.84
const LAID := 1.7
const HELD := 2.6
const FOG_TIME := 1.5
const BACK_TO_HIM := 4.9
const FADE_AT := 5.2
const CROSS := 0.35
const RISE := 1.35
const KNEE_DUST := Color(0.6, 0.6, 0.6, 0.6)
const HANG := 1.95
const ON_WRIST := 0.5
const AWAY := 0.55
const ASIDE := 0.95
const SETTLES := 0.006

var _bow: StringName
var _broken := false
var _beside := Vector3.ZERO


func _init() -> void:
	length = 8.5
	rip_at = 1.9
	cut_at = 2.65
	top_at = 2.7
	catch_at = 3.2
	after = 0.3
	glow = Color(0.6, 0.66, 0.75)


func _prepare() -> void:
	var mezu := boss as MezuBoss
	mezu.marker.hide()
	for burst in boss.get_parent().get_children():
		if burst is GroundBurst:
			burst.process_mode = Node.PROCESS_MODE_ALWAYS
	_bow = &"bow" if mezu.look.whole else &"bow3"
	boss.play_anim(_bow, 0.15, PACE)
	if mezu.fog.thickness > 0.0:
		mezu.fog.roll(mezu.fog.thickness, 0.1)
	at(KNEES / PACE, _knees)
	at(1.0, lower_wall)
	at(LAID / PACE, _lay_down)
	at(rip_at, _tear)
	at(BACK_TO_HIM, _look_back)
	at(FADE_AT, mezu.fade_away)


func _show(_moment: float) -> void:
	if boss.anim_player.is_playing() and boss.anim_player.current_animation_position >= HELD:
		boss.anim_player.pause()


func _knees() -> void:
	sound(THUD, boss.global_position, 2.0)
	sound(CLOTH, boss.global_position, 0.0, 0.8)
	cutscene.shake(0.08, 0.4)
	var burst := GroundBurst.spawn(boss.get_parent(), boss.global_position, 0.8, 0.0, 0.5)
	burst.process_mode = Node.PROCESS_MODE_ALWAYS
	(((burst.get_child(0) as GPUParticles3D).draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = KNEE_DUST * Color((boss as MezuBoss).air_light() * Color.WHITE, 1.0)


func _lay_down() -> void:
	sound(LAY_DOWN, boss.global_position + way * 0.7, -6.0, 0.8)


func _tear() -> void:
	var wrist := _item_start()
	var across := _boss_view(rip_at).basis.x
	var head := (boss as MezuBoss).look.hand_place(&"mixamorig_Head")
	_beside = across if (wrist - head).dot(across) > 0.0 else -across
	sound(IRON, wrist, 2.0, 0.8)
	sound(CHAIN, wrist, 2.0)
	sound(WHOOSH, wrist, -6.0, 1.5)
	_free_wrist()
	_chips(wrist)
	(boss as MezuBoss).fog.clear(FOG_TIME)


func _near_hand() -> StringName:
	return &"mixamorig_LeftHand" if _side > 0.0 else &"mixamorig_RightHand"


## The cuff is off his arm from here on, its chain drops, and a skin of its own covers the wrist
func _free_wrist() -> void:
	if _broken:
		return
	_broken = true
	(boss as MezuBoss).look.drop_chain(_near_hand())
	var letter := "L" if _side > 0.0 else "R"
	var body: MeshInstance3D = boss.find_child("mezu_body", true, false)
	var skeleton: Skeleton3D = body.get_parent()
	var stub := skeleton.find_bone("chain." + letter)
	skeleton.set_bone_pose_position(stub, skeleton.get_bone_pose_position(stub) * STUB_IN)
	skeleton.set_bone_pose_scale(stub, Vector3.ONE * 0.001)
	body.set_blend_shape_value(body.find_blend_shape_by_name(&"bare_" + letter), 1.0)
	skeleton.add_child(bare_wrist(body, letter))


static func bare_wrist(body: MeshInstance3D, letter: String) -> MeshInstance3D:
	var skins := BARE.instantiate()
	var wrist: MeshInstance3D = skins.find_child("bare_" + letter)
	wrist.owner = null
	skins.remove_child(wrist)
	skins.free()
	var skin: StandardMaterial3D = body.get_active_material(0).duplicate()
	skin.albedo_texture = BARE_PAINT[letter]
	skin.emission_energy_multiplier = 0.0
	wrist.material_override = skin
	wrist.layers = body.layers
	wrist.skin = body.skin
	wrist.skeleton = ^".."
	return wrist


func _chips(spot: Vector3) -> void:
	var chips := CPUParticles3D.new()
	chips.mesh = GroundBurst.Debris.mesh(GroundBurst.Debris.Kind.SPLINTER, Vector3(0.016, 0.055, 0.014))
	chips.material_override = GroundBurst.Debris.look(Color(1.0, 0.8, 0.5), 9.0, 1.0)
	chips.amount = 22
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.lifetime = 0.5
	chips.direction = Vector3.UP
	chips.spread = 80.0
	chips.initial_velocity_min = 1.2
	chips.initial_velocity_max = 3.4
	chips.gravity = Vector3(0.0, -8.0, 0.0)
	chips.scale_amount_curve = _shrink()
	chips.emitting = false
	add_child(chips)
	chips.global_position = spot
	chips.restart()


func _make_item() -> Node3D:
	var holder := Node3D.new()
	var cuff := SHACKLE.instantiate()
	for mesh: MeshInstance3D in cuff.find_children("*", "MeshInstance3D"):
		mesh.material_override = PAINT
	holder.add_child(cuff)
	return holder


func _item_start() -> Vector3:
	return (boss as MezuBoss).look.hand_place(_near_hand()) + Vector3.UP * 0.05


## Slowly up past his head, on the side of the picture where it broke, then over to the hero
func item_place(moment: float) -> Vector3:
	if moment >= catch_at:
		return _item_rest()
	var from := _item_start()
	var up := clampf((moment - rip_at) / (cut_at - rip_at), 0.0, 1.0)
	var out := (way * AWAY + _beside * ASIDE) * sqrt(up)
	var over := from + out + Vector3.UP * RISE * (1.0 - pow(1.0 - up, 2.0))
	var top := player.global_position - way * 0.35 + Vector3.UP * HANG
	if moment < top_at:
		return over.lerp(top, smoothstep(cut_at, top_at, moment))
	return top.lerp(_item_rest(), pow((moment - top_at) / (catch_at - top_at), 2.2))


## Palms are measured against its real size
func _feel_item() -> void:
	var cuff: Node3D = item.get_child(0)
	cuff.scale = Vector3.ONE * ON_WRIST
	super()
	cuff.scale = Vector3.ONE
	for i in 2:
		_under[i] += SETTLES


## As it sat on his wrist, all the way into the hands
func _item_size(_moment: float) -> float:
	return ON_WRIST


func _item_turn(moment: float) -> Basis:
	var left := clampf((catch_at - moment) / (catch_at - rip_at), 0.0, 1.0)
	return Basis(Vector3.UP, TAU * 1.5 * left)


func _boss_view(moment: float) -> Transform3D:
	var here := boss.global_position
	var out := way.rotated(Vector3.UP, _side)
	var k := smoothstep(0.0, LAID / PACE, moment)
	var eye := here + out * lerpf(4.9, 3.7, k) + Vector3.UP * lerpf(1.0, 0.75, k)
	var aim := here + Vector3.UP * lerpf(1.35, 0.8, smoothstep(0.2, 1.1, moment)) + way * 0.35 * k
	if moment > rip_at:
		aim = aim.lerp(item_place(moment), smoothstep(rip_at, cut_at, moment) * 0.6)
	return Transform3D(Basis.IDENTITY, eye).looking_at(aim)


func _boss_lens(moment: float) -> float:
	return lerpf(46.0, 40.0, smoothstep(rip_at, cut_at, moment))


func _look_back() -> void:
	_key.light_energy = 0.0
	cutscene.cross_to(_last_view(time), CROSS)


func _hero_view(moment: float) -> Transform3D:
	return _last_view(moment) if time >= BACK_TO_HIM else super(moment)


## Mezu once more, from the side the scene began on
func _last_view(moment: float) -> Transform3D:
	var here := boss.global_position
	var k := smoothstep(BACK_TO_HIM, length, moment)
	var eye := here + way.rotated(Vector3.UP, _side) * lerpf(3.7, 4.3, k) + Vector3.UP * lerpf(0.75, 0.95, k)
	return Transform3D(Basis.IDENTITY, eye).looking_at(here + Vector3.UP * lerpf(0.7, 0.85, k) + way * 0.2)


func _end_pose() -> void:
	_free_wrist()
	(boss as MezuBoss).fog.clear(0.4)
	boss.play_anim(_bow, 0.0, PACE)
	boss.anim_player.seek(HELD, true)
	boss.anim_player.pause()

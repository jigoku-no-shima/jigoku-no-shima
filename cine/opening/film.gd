extends SubViewport

const SKIN := preload("res://characters/player/skin.gdshader")
const HANDS := preload("res://characters/player/hands.png")
const SCARF := preload("res://characters/player/scarf.tscn")
const HAIR := preload("res://characters/player/leaf_hair.tscn")
const HeroPose := preload("res://cine/opening/hero_pose.gd")
const SEA_LEVEL := 0.5431442
const HARBOUR := Vector3(0.0, 1.75, 0.0)
const KNEEL := Transform3D(Vector3(0.35836795, 0.0, 0.9335804), Vector3.UP, Vector3(-0.9335804, 0.0, 0.35836795), Vector3(-0.318, 0.0, 0.298))
const AT_MAST := Vector3(0.0, 0.27, -0.684)
const MAST_AHEAD := 0.216
const MAST_THICK := 0.085
const ROPE_THICK := 0.017
const OPEN_HAND := 0.042
const TAIL := 7
const LOOP := 1
const BIGHT := -10
const POST_SIDE := Vector3(0.0, 0.5, 0.102)
const TAIL_WAY := Vector3(-0.62, -0.12, -0.775)
const LAMP := Vector3(0.0, 1.5, -0.685)
const REEF := Vector3(60.0, -1.2, 700.0)
const REEF_SIZE := 2.0
const WRECK := Vector3(150.0, -3.0, 500.0)
const DEEP := Vector3(150.0, -70.0, 500.0)
const MOTES := 420
const BUBBLES := 54

const LEAVES := 4.4
const ALONGSIDE := 8.3
const SIGHT := 11.0
const STORM := 14.0
const MAST := 16.6
const ROCK := 18.9
const CLOSING := 20.7
const HIT := 21.3
const STOP := 0.1
const DARK := 22.2
const UNDER := 22.7
const LOWER := 25.4
const PULL := 28.9
const GONE := 30.4

const STRIKES: Array[Vector2] = [Vector2(7.0, 1), Vector2(10.3, 2), Vector2(11.7, 3), Vector2(13.05, 4), Vector2(14.55, 5), Vector2(16.0, 6), Vector2(17.45, 7), Vector2(19.35, 8), Vector2(20.75, 9), Vector2(21.26, 9), Vector2(23.1, 10), Vector2(24.3, 11)]

@export var clips: AnimationLibrary
@export var skin: Texture2D
@export var deep_air: Environment
@export var close_lens: CameraAttributes

@onready var _sky: Node3D = $NightSky
@onready var _sea: Node3D = $StormSea
@onready var _rain: Node3D = $Rain
@onready var _sprays: Array[Node] = $Sprays.get_children()
@onready var _island: Node3D = $Island
@onready var _summit_glow: MeshInstance3D = $SummitGlow
@onready var _boat: Node3D = $Boat
@onready var _boat_body: Node3D = $Boat/Body
@onready var _glow: Node3D = $LanternGlow
@onready var _man: Node3D = $Man
@onready var _moves: AnimationPlayer = $Man/AnimationPlayer
@onready var _harbour: Node3D = $Harbour
@onready var _mooring: Node3D = $Harbour/Mooring
@onready var _walker: Node3D = $Harbour/Walker
@onready var _rock: Node3D = $CrashRock
@onready var _deep: Node3D = $Deep
@onready var _dome: ShaderMaterial = $Deep/Dome.material_override
@onready var _shafts: ShaderMaterial = $Deep/Shafts/Shaft1.material_override
@onready var _motes: MultiMesh = $Deep/Motes.multimesh
@onready var _bubbles: MultiMesh = $Deep/Bubbles.multimesh
@onready var _planks: Array[Node] = $Deep/Planks.get_children()
@onready var _flames: Array[Node] = $Flames.get_children()
@onready var _face: SpotLight3D = $FaceLight
@onready var _camera: Camera3D = $Camera

var _dice: Array[Vector3] = []
var _air: Environment
var _hero: HeroPose


func _ready() -> void:
	_boat.cut_sea(_sea)
	_air = _sky._world.environment
	_air.adjustment_enabled = true
	_air.adjustment_brightness = 0.86
	_air.adjustment_contrast = 1.12
	_air.adjustment_saturation = 1.05
	var root := get_tree().root
	msaa_3d = root.msaa_3d
	screen_space_aa = root.screen_space_aa
	use_debanding = root.use_debanding
	scaling_3d_mode = root.scaling_3d_mode
	scaling_3d_scale = root.scaling_3d_scale
	($Man/Armature/Skeleton3D as Node3D).transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var look := ShaderMaterial.new()
	look.shader = SKIN
	look.set_shader_parameter(&"skin", skin)
	look.set_shader_parameter(&"hands", HANDS)
	look.set_shader_parameter(&"glow", 0.0)
	for part: MeshInstance3D in _man.find_children("*", "MeshInstance3D", true, false):
		part.material_override = look
	$Man/Armature/Skeleton3D.add_child(SCARF.instantiate())
	$Man/Armature/Skeleton3D.add_child(HAIR.instantiate())
	_hero = HeroPose.new($Man/Armature/Skeleton3D)
	_moves.add_animation_library(&"cine", clips)
	_motes.instance_count = MOTES
	_bubbles.instance_count = BUBBLES
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for index in MOTES:
		_dice.append(Vector3(dice.randf(), dice.randf(), dice.randf()))
	for index in _flames.size():
		_flames[index].path = _flame_at.bind(index)
		_flames[index].scale = Vector3.ONE * [0.42, 0.34, 0.38, 0.3, 0.35][index]
		_flames[index].trail_seconds = 1.4
		_flames[index].light_range = 5.0
	seek(0.0)


func fit(wanted: Vector2i) -> void:
	if size != wanted:
		size = wanted


func seek(at: float) -> void:
	var t := _held(at) if at < DARK else at
	var close := t < LEAVES
	var boat_out := t < DARK
	var below := t >= DARK
	var deep := t >= LOWER
	_harbour.visible = close
	_island.visible = t >= SIGHT and t < STORM
	_summit_glow.visible = _island.visible
	_rock.visible = t >= ROCK and boat_out
	_boat.visible = not deep and not close
	_deep.visible = below
	_sea.visible = not deep
	_sky.visible = not below
	_camera.environment = deep_air if below else null
	close_lens.exposure_multiplier = _sky._world.camera_attributes.exposure_multiplier
	_camera.attributes = close_lens if close else null
	_camera.h_offset = 0.0
	_glow.strength = 0.12 if boat_out and not close else 0.0
	_sky.haze_from = 60.0
	_sky.haze_to = 2100.0
	_set_flash(t)
	for flame in _flames:
		flame.visible = deep
	if close:
		_untie(t)
	elif t < ALONGSIDE:
		_leave(t)
	elif t < SIGHT:
		_alongside(t)
	elif t < STORM:
		_see_island(t)
	elif t < MAST:
		_waves(t)
	elif t < ROCK:
		_lose_mast(t)
	elif t < CLOSING:
		_meet_rock(t)
	elif t < DARK:
		_strike_rock(t, at)
	elif t < LOWER:
		_go_under(t)
	else:
		_be_pulled(t)
	_sea.rain = _rain.amount
	_sky.seek(t)
	_sea.seek(t)
	_rain.seek(t)
	if _boat.visible:
		_boat.seek(t)
	var look: ShaderMaterial = _sea._look
	look.set_shader_parameter(&"hull_cut", 1.0 if _boat.visible and not below else 0.0)
	_glow.global_position = _boat_body.global_transform * LAMP


func _untie(t: float) -> void:
	_sea.storm = 0.0
	_sea.heading = 90.0
	_rain.amount = 0.0
	_sky.moon_way = Vector3(-0.75, 0.34, -1.0)
	var clip := clampf(t - 0.45, 0.0, 4.0)
	_play(&"cine/untie", clip)
	_man.global_transform = Transform3D(Basis.IDENTITY, HARBOUR) * KNEEL
	_mooring.untied = _ramp(t, [0.45, 0.9, 1.55, 1.85, 2.65, 2.9, 3.3, 3.42, 3.6, 3.9, 4.4], [0.0, 0.05, 0.1, 0.12, 0.36, 0.42, 0.42, 0.46, 0.6, 0.69, 0.72])
	_mooring.seek(t)
	_hold_rope(t)
	var stride := minf(t, 3.3)
	var stop := smoothstep(3.2, 3.6, t)
	_walker.position = Vector3(-3.4 - stride * 0.88, 2.35 + absf(sin(stride * 4.4)) * 0.08 + stop * 0.35, -26.4 + stride * 0.45)
	var from := HARBOUR + Vector3(0.5, 0.39, 1.1).lerp(Vector3(0.45, 0.38, 1.03), t / LEAVES)
	_look(from, HARBOUR + Vector3(0.01, 0.365, 0.14), 22.0)
	_light_from(HARBOUR + Vector3(1.6, 1.3, 0.9), HARBOUR + Vector3(-0.05, 0.35, 0.2), 1.5)


func _hold_rope(t: float) -> void:
	var home := ($Man/Armature/Skeleton3D as Node3D).global_transform.affine_inverse() * _mooring.global_transform
	var lets_go := smoothstep(3.46, 3.7, t)
	var right: Transform3D = _mooring.rope_at(TAIL).interpolate_with(Transform3D(Basis.IDENTITY, POST_SIDE), lets_go)
	if lets_go > 0.0:
		right.basis = Basis(Quaternion(Vector3.UP, TAIL_WAY.normalized().slerp(Vector3.UP, lets_go)))
	_hero.arm("r", home * right, home.basis * Vector3(-0.2, -1.0, -0.6) if lets_go == 0.0 else Vector3.ZERO, Vector3(-1.0, -0.5, -0.4))
	_hero.grip("r", lerpf(ROPE_THICK, OPEN_HAND, smoothstep(0.0, 0.5, lets_go)))
	var moves := smoothstep(3.0, 3.24, t)
	var bight: Transform3D = _mooring.rope_at(BIGHT)
	var loop: Transform3D = _mooring.rope_at(LOOP)
	var along := loop.basis.y * -signf(loop.basis.y.dot(bight.basis.y))
	var left := Transform3D(Basis(Quaternion(Vector3.UP, bight.basis.y.slerp(along, moves))), bight.origin.lerp(loop.origin, moves))
	left.origin += Vector3(-0.04, 0.02, 0.0) * sin(moves * PI)
	_hero.arm("l", home * left, home.basis * Vector3(0.7, -0.3, -0.7), Vector3(1.0, -1.0, -0.3))
	_hero.grip("l", lerpf(ROPE_THICK, OPEN_HAND, sin(moves * PI)))
	_hero.close_hands()


func _leave(t: float) -> void:
	var u := (t - LEAVES) / (ALONGSIDE - LEAVES)
	_sea.storm = 0.22 + 0.08 * u
	_sea.heading = 40.0
	_rain.amount = 0.0
	_sky.moon_way = Vector3(0.5, 0.2, -1.0)
	_boat.wind = 0.35
	_whole()
	_sail_at(Vector3(120.0, 0.0, 980.0), -1.0, 2.6, t - LEAVES, t)
	_stand_by_mast(t, 0.0)
	var spot := Vector3(114.0, 2.1, 998.0)
	_look(spot, Vector3(125.5, 3.6, 977.0).lerp(Vector3(127.5, 3.6, 976.0), u), 44.0)
	_face.visible = false


func _alongside(t: float) -> void:
	var u := (t - ALONGSIDE) / (SIGHT - ALONGSIDE)
	_sea.storm = 0.55 + 0.15 * u
	_sea.heading = 65.0
	_rain.amount = 0.55 * smoothstep(0.0, 0.5, u) + 0.2
	_boat.wind = 0.7
	_whole()
	_sail_at(Vector3(130.0, 0.0, 940.0), -0.5, 2.8, t - ALONGSIDE, t)
	_stand_by_mast(t, 0.25)
	var ahead := _forward(-0.5)
	var side := ahead.cross(Vector3.UP)
	var focus := _boat.global_position + Vector3.UP * 1.35
	var spot := _boat.global_position + ahead * lerpf(5.6, 4.6, u) - side * lerpf(3.6, 3.2, u)
	spot.y = maxf(_sea.height_at(spot.x, spot.z, t) + 0.7, _boat.global_position.y + 0.9)
	_look(spot, focus, 48.0, 0.0, _shake(t, 0.03))
	_light_from(spot + Vector3.UP * 2.5, focus, 1.0)
	_bow_spray(0, 8.75, 0.75)
	_bow_spray(1, 10.05, 0.95)


func _see_island(t: float) -> void:
	var u := (t - SIGHT) / (STORM - SIGHT)
	var yaw := -0.2
	_sea.storm = 0.72
	_sea.heading = 82.0
	_rain.amount = 0.7
	_boat.wind = 0.85
	_whole()
	_sail_at(Vector3(150.0, 0.0, 800.0), yaw, 2.6, t - SIGHT, t)
	_stand_by_mast(t, 0.3)
	var seen := maxf(_flash_now(t), 0.35 * smoothstep(11.7, 12.2, t))
	_sky.haze_to = lerpf(1100.0, 4500.0, seen)
	_sky.haze_from = lerpf(20.0, 200.0, seen)
	_island.windows = 0.0
	_island.get_node(^"Summit").glow = smoothstep(11.65, 11.8, t) * 0.75 + 0.25 * smoothstep(13.0, 13.1, t)
	_island.seek(t)
	(_summit_glow.material_override as ShaderMaterial).set_shader_parameter(&"strength", 0.62 * _island.get_node(^"Summit").power())
	var ahead := _forward(yaw)
	var side := ahead.cross(Vector3.UP)
	var spot := _boat.global_position - ahead * lerpf(12.0, 10.5, u) - side * 2.4
	spot.y = _boat.global_position.y * 0.4 + 5.2
	var goal := Vector3(262.0, 36.0, 260.0)
	_look(spot, spot + (goal - spot).normalized() * 50.0 - Vector3.UP * 5.5, 42.0, 0.0, _shake(t, 0.05))
	_face.visible = false


func _waves(t: float) -> void:
	var u := (t - STORM) / (MAST - STORM)
	_storm_sea(0.0)
	_boat.wind = 1.0
	_whole()
	_boat.lantern = 0.5
	_boat.sail_torn = smoothstep(15.2, 16.6, t) * 0.62
	_sail_at(Vector3(60.0, 0.0, 800.0), 0.35, 2.0, t - STORM, t)
	_toss(t, 0.16 + 0.3 * _hit(t, 15.35))
	_stand_by_mast(t, 1.0, _jolt(t, 15.35))
	var focus := _boat.global_position + Vector3.UP * 1.7
	var angle := lerpf(-0.15, 0.35, u)
	var spot := _boat.global_position + Vector3(cos(angle), 0.0, sin(angle)) * lerpf(8.6, 6.6, u)
	spot.y = maxf(_sea.height_at(spot.x, spot.z, t) + 0.9, _boat.global_position.y + 0.3)
	_look(spot, focus, 50.0, sin(t * 1.7) * 0.05, _shake(t, 0.1))
	_light_from(spot + Vector3.UP * 3.0, focus, 1.2)
	_side_spray(0, 14.3, 1.0)
	_side_spray(1, 15.25, 1.75)
	_side_spray(2, 15.4, 1.45)
	_side_spray(4, 15.55, 1.2)
	_bow_spray(3, 16.05, 1.3)


func _lose_mast(t: float) -> void:
	var u := (t - MAST) / (ROCK - MAST)
	_storm_sea(0.0)
	_boat.wind = 1.0
	_whole()
	_boat.lantern = 0.4
	_boat.sail_torn = lerpf(0.62, 1.0, smoothstep(16.6, 17.5, t))
	_boat.mast_down = clampf((t - 17.5) / 1.7, 0.0, 1.0)
	_sail_at(Vector3(56.0, 0.0, 790.0), 0.35, 2.0, t - MAST, t)
	_toss(t, 0.16 + 0.22 * _hit(t, 17.5))
	_stand_by_mast(t, 1.0, _jolt(t, 17.5) + _jolt(t, 18.4), Vector2(0.0, 0.3 * smoothstep(17.4, 17.6, t)))
	var body := _boat_body.global_transform
	var steady := Transform3D(Basis(body.basis.get_rotation_quaternion().slerp(Quaternion(Vector3.UP, 0.35), 0.45)), body.origin)
	_look(steady * Vector3(1.15, 1.0, 2.3).lerp(Vector3(1.0, 0.95, 1.9), u), steady * Vector3(-0.35, 2.1, -1.0).lerp(Vector3(-0.3, 1.6, -0.9), smoothstep(17.6, 18.5, t)), 66.0, -0.06, _shake(t, 0.06 + 0.12 * _hit(t, 17.5) + 0.1 * _hit(t, 18.4)))
	_light_from(steady * Vector3(1.5, 2.6, 3.0), steady * Vector3(0.0, 1.0, -0.7), 1.4)
	_side_spray(0, 16.8, 1.2)
	_side_spray(1, 18.0, 1.5)


func _meet_rock(t: float) -> void:
	var u := (t - ROCK) / (CLOSING - ROCK)
	_storm_sea(90.0)
	var seen := maxf(minf(_flash_now(t) * 1.3, 1.0), 0.22 * smoothstep(19.4, 19.8, t))
	_sky.haze_from = lerpf(4.0, 60.0, seen)
	_sky.haze_to = lerpf(34.0, 900.0, pow(seen, 1.5))
	_place_rock()
	_broken()
	_drift(t)
	_stand_by_mast(t, 0.8, 0.0, Vector2(0.0, -0.35))
	var ahead := _forward(_boat_yaw(t))
	var side := ahead.cross(Vector3.UP)
	var spot := _boat.global_position - ahead * lerpf(4.6, 4.0, u) + side * 1.1 + Vector3.UP * 2.5
	_look(spot, REEF + Vector3(-1.0, 4.6, 1.0), 52.0, 0.04, _shake(t, 0.12))
	_light_from(spot + Vector3.UP * 1.5, _boat.global_position + Vector3.UP, 1.2)
	_bow_spray(0, 19.3, 1.4)
	_rock_spray(1, 19.2)
	_rock_spray(2, 20.2)


func _held(t: float) -> float:
	var into := HIT + 0.03
	return t if t < into else maxf(into, t - STOP)


func _strike_rock(t: float, unheld: float) -> void:
	_storm_sea(90.0)
	_place_rock()
	_broken()
	_drift(t)
	_boat.wrecked = clampf((t - HIT) / 1.7, 0.0, 1.0)
	_boat.lantern = 0.5
	_stand_by_mast(t, 1.0)
	if t > HIT:
		_throw_out(t - HIT)
	var focus := REEF + Vector3(0.6, 3.5, 5.6)
	var spot := REEF + Vector3(10.0, 0.0, 14.5)
	spot.y = maxf(_sea.height_at(spot.x, spot.z, t) + 1.2, 2.4)
	var since := maxf(unheld - HIT, 0.0)
	var jolt := exp(-5.5 * since) * sin(since * 34.0)
	_look(spot.lerp(focus, 0.3 * smoothstep(CLOSING, HIT, t) + 0.1 * smoothstep(0.0, 0.08, since)), focus, 42.0 - 4.0 * _hit(unheld, HIT), -0.05 + 0.1 * jolt, _shake(unheld, 0.12 + 1.1 * _hit(unheld, HIT)) + Vector3(-0.9, -0.7, 0.0) * jolt)
	_light_from(spot + Vector3.UP * 4.0, focus, 2.2)
	_rock_spray(0, 20.9)
	_side_spray(1, HIT - 0.06, 2.0)
	_burst(2, HIT - 0.3, REEF + Vector3(-0.8, 1.9, 3.6), Vector3(0.1, 1.0, 0.3), 6.0, 2.6)
	_burst(3, HIT - 0.12, REEF + Vector3(2.6, 1.9, 4.4), Vector3(0.3, 1.0, 0.5), 5.0, 2.8)


func _go_under(t: float) -> void:
	var age := maxf(t - UNDER, 0.0)
	_sea.storm = 0.8
	_sea.heading = 90.0
	_rain.amount = 0.0
	_boat.wind = 0.0
	_boat.sail_torn = 1.0
	_boat.mast_down = 1.0
	_boat.wrecked = 1.0
	_boat.lantern = 0.0
	_boat.global_transform = Transform3D(Basis.from_euler(Vector3(0.35 + age * 0.05, 2.2, 0.5)), WRECK + Vector3(1.9, 2.6 - age * 0.2, -2.2))
	_play(&"cine/sink", age * 0.8)
	_let_hands_hang()
	var body := WRECK + Vector3(-0.2, -0.4 - age * 0.42, 0.0)
	_man.global_transform = Transform3D(Basis(Vector3.UP, 1.1), body)
	var spot := WRECK + Vector3(0.75, -1.9 - age * 0.36, 1.35)
	_look(spot, body + Vector3(0.28, 0.62, -0.1), 48.0, 0.2 + 0.05 * sin(t * 0.7))
	_sky.flash(_flash_now(t) * 0.5)
	_light_from(body + Vector3(-1.4, 3.6, 2.0), body + Vector3.UP * 0.5, 3.0 + 7.0 * _flash_now(t))
	_fill_deep(t, 1.0, 0.0)
	($Deep/Shafts as Node3D).hide()


func _be_pulled(t: float) -> void:
	var spot := _body_at(t)
	var pulled := maxf(t - PULL, 0.0)
	_play(&"cine/sink", 2.2 + (t - LOWER) * 1.15)
	_let_hands_hang()
	var lean := Basis(Vector3.UP, 1.75 + 0.12 * (t - LOWER)) * Basis(Vector3.RIGHT, -0.5 * smoothstep(0.0, 0.7, pulled))
	_man.global_transform = Transform3D(lean, spot - lean * Vector3(0.0, 0.54, 0.0))
	var from := DEEP + Vector3(0.5, -0.15, 3.9).lerp(Vector3(0.2, -0.1, 2.9), smoothstep(LOWER, PULL, t))
	var to := DEEP + Vector3(0.0, 0.45 - (t - LOWER) * 0.13, 0.0)
	_look(from, to.lerp(spot, 0.55 * smoothstep(0.1, 0.9, pulled)), 50.0, 0.0)
	for index in _flames.size():
		_flames[index].strength = smoothstep(LOWER + 0.1 + index * 0.16, LOWER + 1.0 + index * 0.16, t)
		_flames[index].light_energy = 1.1
		_flames[index].seek(t)
	_light_from(DEEP + Vector3(-1.5, 5.0, 1.0), DEEP, 1.1 * (1.0 - 0.7 * smoothstep(LOWER + 1.0, PULL, t)))
	_fill_deep(t, 0.7, smoothstep(LOWER + 0.3, LOWER + 2.0, t))


func _body_at(t: float) -> Vector3:
	var sunk := Vector3(0.0, 0.62 - (minf(t, PULL + 0.25) - LOWER) * 0.16, 0.0)
	var pulled := maxf(t - PULL - 0.12, 0.0)
	return DEEP + sunk + Vector3(4.4, 1.7, -5.0) * pow(pulled, 2.0) - Vector3(0.12, 0.05, -0.1) * sin(clampf((t - PULL + 0.3) / 0.42, 0.0, 1.0) * PI)


func _flame_at(t: float, index: int) -> Vector3:
	var u := (t - LOWER - index * 0.16) / 1.9
	var rise := 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0) + minf(u, 0.0) * 3.0
	var tight := _ease(PULL - 1.5, PULL + 0.3, t)
	var angle := index * TAU / 5.0 + (t - LOWER) * 1.15 + 1.8 * _run_up(t - PULL + 1.4, 1.4)
	var reach := lerpf(lerpf(2.6, 1.25, rise), 0.75, tight)
	var below := _ease(PULL - 1.2, PULL + 0.1, t)
	var height := lerpf(-6.0 - index * 0.5, lerpf(-0.25, -0.7, below) + lerpf(0.34, 0.1, below) * sin(index * 2.1 + t * 1.3), rise)
	return _lead_at(t) + Vector3(cos(angle) * reach, height, sin(angle) * reach * 0.8)


func _lead_at(t: float) -> Vector3:
	var sunk := Vector3(0.0, 0.62 - (t - LOWER - _run_up(t - PULL, 0.5)) * 0.16, 0.0)
	var pulled := maxf(t - PULL + 0.35, 0.0)
	var gone := pow(pulled, 3.0) / 2.7 if pulled < 0.9 else pow(pulled - 0.45, 2.0) + 0.0675
	return DEEP + sunk + Vector3(4.4, 1.7, -5.0) * gone


func _run_up(since: float, ramp: float) -> float:
	var k := clampf(since / ramp, 0.0, 1.0)
	return ramp * k * k * k * (1.0 - k * 0.5) + maxf(since - ramp, 0.0)


func _ease(from: float, to: float, t: float) -> float:
	var k := clampf(inverse_lerp(from, to, t), 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)


func _fill_deep(t: float, light: float, blue: float) -> void:
	var eye := _camera.global_position
	var struck := _flash_now(t)
	var brightness: float = _sky._exposure()
	_dome.set_shader_parameter(&"brightness", brightness)
	_dome.set_shader_parameter(&"clock", t)
	_dome.set_shader_parameter(&"light", light * (0.8 + struck * 1.4))
	_dome.set_shader_parameter(&"blue", blue)
	_shafts.set_shader_parameter(&"clock", t)
	_shafts.set_shader_parameter(&"strength", light * (0.16 + 0.3 * struck) * brightness)
	var home := WRECK + Vector3(0.0, -2.5, 0.0) if t < LOWER else DEEP
	($Deep/Shafts as Node3D).show()
	($Deep/Shafts as Node3D).global_position = home
	for index in MOTES:
		var die := _dice[index]
		var at := Vector3(die.x * 11.0, die.y * 9.0 + t * 0.12 * (0.4 + die.z), die.z * 13.0) + Vector3(sin(t * 0.4 + index), 0.0, cos(t * 0.33 + index * 2.0)) * 0.12
		at = Vector3(fposmod(at.x, 11.0) - 5.5, fposmod(at.y, 9.0) - 4.5, fposmod(at.z, 13.0) - 8.5)
		_motes.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * (0.006 + 0.012 * die.x * die.y)), home + at))
	var body := _man.global_transform * Vector3(0.0, 0.7, 0.0)
	for index in BUBBLES:
		var die := _dice[index]
		var life := 2.6 + die.x * 1.4
		var turn := t / life + die.y
		var age := (turn - floorf(turn)) * life
		var since := t - age
		var at := body + Vector3((die.x - 0.5) * 0.5, (die.y - 0.5) * 0.5, (die.z - 0.5) * 0.4)
		at += Vector3(sin(age * 5.0 + index) * 0.07, age * (0.55 + die.z * 0.5), cos(age * 4.0 + index) * 0.07)
		var grown := (0.018 + 0.06 * die.z * die.z) * smoothstep(0.0, 0.3, age) * (1.0 - smoothstep(life - 0.3, life, age))
		if since > PULL:
			grown = 0.0
		_bubbles.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * maxf(grown, 0.0001)), at))
	for index in _planks.size():
		var die := _dice[index + 60]
		var at := home + Vector3(signf(die.x - 0.5) * (1.6 + absf(die.x - 0.5) * 5.0), 2.8 - (t - (UNDER if t < LOWER else LOWER)) * (0.16 + die.z * 0.14) - die.y * 3.0, -1.5 - die.z * 4.5)
		_planks[index].global_transform = Transform3D(Basis.from_euler(Vector3(die.x * 6.0 + t * 0.3, die.y * 6.0 + t * 0.2, die.z * 6.0)).scaled(Vector3.ONE * (0.45 + die.x * 0.4)), at)


func _storm_sea(heading: float) -> void:
	_sea.storm = 1.0
	_sea.heading = heading
	_rain.amount = 1.0


func _whole() -> void:
	_boat.sail_torn = 0.0
	_boat.mast_down = 0.0
	_boat.wrecked = 0.0
	_boat.lantern = 1.0


func _broken() -> void:
	_boat.wind = 1.0
	_boat.sail_torn = 1.0
	_boat.mast_down = 1.0
	_boat.wrecked = 0.0
	_boat.lantern = 1.0


func _forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _sail_at(start: Vector3, yaw: float, speed: float, since: float, t: float) -> void:
	var at := start + _forward(yaw) * speed * since
	_boat.ride(_sea.height_at, at.x, at.z, yaw, t)


func _toss(t: float, amount: float) -> void:
	_boat.global_basis = _boat.global_basis * Basis.from_euler(Vector3(sin(t * 2.3) * 0.5, 0.0, -absf(sin(t * 1.6 + 0.4))) * amount)


func _drift(t: float) -> void:
	var left := maxf(HIT - t, 0.0)
	var way := Vector3(0.6, 0.0, 7.0) * left if t >= CLOSING else Vector3(2.0, 0.0, 6.0) * left
	var at := REEF + Vector3(1.2, 0.0, 5.3) + way
	_boat.ride(_sea.height_at, at.x, at.z, _boat_yaw(t), t, 0.1)


func _boat_yaw(t: float) -> float:
	return 0.25 if t < CLOSING else lerpf(-1.05, -PI * 0.5, smoothstep(CLOSING, HIT, t))


func _place_rock() -> void:
	_rock.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * REEF_SIZE), REEF)


func _stand_by_mast(t: float, low: float, jolt := 0.0, gaze := Vector2.ZERO) -> void:
	_boat._set_body(clampf(_boat.wrecked, 0.0, 1.0))
	_play(&"cine/hold_on", 0.0)
	_man.global_transform = _boat_body.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, AT_MAST)
	var skeleton := $Man/Armature/Skeleton3D as Node3D
	var upright := skeleton.global_basis.orthonormalized().inverse() * Vector3.UP
	var leans := Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(upright, 0.5).normalized()))
	var breath := sin(t * 2.6) * 0.004 + sin(t * 31.0) * 0.0012 * low
	var hips := Vector3(-0.02, 0.345, -0.05).lerp(Vector3(-0.035, 0.212, -0.09), low) + Vector3(jolt * 0.07, breath, -absf(jolt) * 0.03)
	hips.x += (leans * Vector3.UP).x * 0.1
	_hero.body(hips, leans * Basis.from_euler(Vector3(lerpf(0.12, 0.4, low), lerpf(-0.2, -0.1, low), jolt * -0.25)))
	_hero.head(Basis.from_euler(Vector3(gaze.y + 0.12 * low, gaze.x, jolt * 0.2)))
	_hero.leg("l", Vector3(0.12, 0.043, 0.03).lerp(Vector3(0.14, 0.043, 0.04), low), Basis(Vector3.UP, 0.35), Vector3(0.45, 0.0, 1.0))
	_hero.leg("r", Vector3(-0.115, 0.043, -0.1).lerp(Vector3(-0.085, 0.076, -0.215), low), Basis(Vector3.UP, -0.4 * (1.0 - low)) * Basis(Vector3.RIGHT, 1.05 * low), Vector3(-0.35, 0.0, 1.0).lerp(Vector3(-0.1, -0.7, 1.0), low))
	_hold_mast("l", lerpf(0.8, 0.6, low), 1.45)
	_hold_mast("r", lerpf(0.62, 0.45, low), -1.45)
	_hero.close_hands()


func _hold_mast(side: String, height: float, around: float) -> void:
	var out := Vector3(sin(around), 0.0, cos(around))
	var spot := Vector3(0.0, height, MAST_AHEAD) + out * MAST_THICK
	_hero.arm(side, Transform3D(Basis.IDENTITY, spot), -out, Vector3(signf(around), -0.6, 0.0))
	_hero.grip(side, OPEN_HAND)


func _play(clip: StringName, at: float) -> void:
	if _moves.assigned_animation != clip:
		_moves.play(clip)
	_moves.speed_scale = 0.0
	_moves.pause()
	_moves.seek(minf(at, _moves.get_animation(clip).length), true)


func _bow_spray(index: int, start: float, force: float) -> void:
	_burst(index, start, _boat_body.global_transform * Vector3(0.0, 0.55, -2.75), Vector3(0.0, 1.0, -0.35), 1.6, force)


func _side_spray(index: int, start: float, force: float) -> void:
	_burst(index, start, _boat_body.global_transform * Vector3(-1.7, 0.1, -0.9 + index * 0.6), Vector3(0.42, 1.0, 0.0), 4.2, force)


func _rock_spray(index: int, start: float) -> void:
	_burst(index, start, REEF + Vector3(0.8, 1.6, 4.2), Vector3(0.1, 1.0, 0.4), 5.0, 1.8)


func _burst(index: int, start: float, place: Vector3, up: Vector3, breadth: float, force: float) -> void:
	var spray := _sprays[index] as Node3D
	spray.start = start
	spray.power = 7.0 * force
	spray.breadth = breadth
	spray.mist_size = 0.75 * force
	spray.drop_size = 0.055
	spray.life = 1.7
	spray.seed_value = index + int(start * 10.0)
	var along := _boat.global_basis.z.normalized()
	var lifted := (_boat.global_basis.x * up.x + Vector3.UP * up.y + along * up.z).normalized()
	spray.global_transform = Transform3D(Basis(along.cross(lifted).cross(lifted).normalized() * -1.0, lifted, along.cross(lifted).normalized() * -1.0).orthonormalized(), place)
	spray.seek(_now)


var _now := 0.0


func _set_flash(t: float) -> void:
	_now = t
	for spray in _sprays:
		spray.start = -100.0
		spray.seek(t)
	var amount := 0.0
	var index := -1
	for strike in STRIKES:
		var lit: float = _sky.flicker(t - strike.x)
		if lit > amount:
			amount = lit
			index = int(strike.y)
	if index < 0 or t >= DARK:
		_sky.bolt(Vector3.ZERO, Vector3.UP, 0, 0.0)
	else:
		var foot := _bolt_foot(index)
		_sky.bolt(foot + Vector3(50.0, 330.0, -20.0), foot, index + 4, amount)
	_sky.flash(amount if t < DARK else 0.0)


func _flash_now(t: float) -> float:
	var amount := 0.0
	for strike in STRIKES:
		amount = maxf(amount, _sky.flicker(t - strike.x))
	return amount


func _bolt_foot(index: int) -> Vector3:
	return [Vector3.ZERO, Vector3(420.0, 0.0, 300.0), Vector3(340.0, 0.0, 1220.0), Vector3(120.0, 0.0, 180.0), Vector3(313.0, 90.0, 73.0), Vector3(-320.0, 0.0, 760.0), Vector3(-260.0, 0.0, 860.0), Vector3(-90.0, 0.0, 560.0), Vector3(-40.0, 0.0, 420.0), Vector3(-60.0, 0.0, 480.0), Vector3.ZERO, Vector3.ZERO][index]


func _jolt(t: float, at: float) -> float:
	var since := maxf(t - at, 0.0)
	return 2.2 * (exp(-3.0 * since) - exp(-14.0 * since))


func _throw_out(since: float) -> void:
	_play(&"cine/sink", 1.6)
	_let_hands_hang()
	_man.global_transform = _man.global_transform * Transform3D(Basis(Vector3.RIGHT, -3.0 * since), Vector3(0.6 * since, 4.4 * since - 4.9 * since * since, -4.5 * since))


func _let_hands_hang() -> void:
	_hero.shape("l", &"relaxed")
	_hero.shape("r", &"relaxed")
	_hero.close_hands()


func _hit(t: float, at: float) -> float:
	return exp(-5.0 * (t - at)) if t >= at else 0.0


func _shake(t: float, amount: float) -> Vector3:
	return Vector3(sin(t * 13.1) + sin(t * 23.7 + 1.0) * 0.6, sin(t * 17.3 + 2.0) + sin(t * 29.1) * 0.6, 0.0) * amount * 0.4


func _ramp(at: float, times: Array[float], values: Array[float]) -> float:
	for index in times.size() - 1:
		if at <= times[index + 1]:
			return lerpf(values[index], values[index + 1], clampf((at - times[index]) / (times[index + 1] - times[index]), 0.0, 1.0))
	return values[-1]


func _light_from(from: Vector3, to: Vector3, energy: float) -> void:
	_face.visible = energy > 0.0
	_face.light_energy = energy
	_face.global_transform = Transform3D(Basis.looking_at(to - from), from)


func _look(from: Vector3, to: Vector3, fov: float, roll := 0.0, shift := Vector3.ZERO) -> void:
	_camera.fov = fov
	var turned := Basis.looking_at(to - from) * Basis(Vector3.BACK, roll)
	_camera.global_transform = Transform3D(turned, from + turned * shift)

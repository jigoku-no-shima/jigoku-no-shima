## Mezu, the horse headed spearman guarding the pass. The quick, exact one.
## Outside a fight he walks his post in the arena and sharpens the spear.
## Fights in three phases: a clean spear duel, then fog he gallops out of from phase_two_health,
## then from phase_three_health the spear is broken and he fights with both halves and the chains of his cuffs.
## His normal attacks are BossAttacks for the shared arena states, one list and one set of follow-ups for each phase.
## Fog, Whirl and Leap are states of their own.
## Beating him burns away the rope seal on the cave mouth (Pass/CaveMouth/Unseal in the level).
class_name MezuBoss
extends ArenaBoss

const TIP_AHEAD := 2.3
const SPEAR_BURST := 0.45
const HOOF_EVERY := 1.6
const HOOF_BURST := 0.35
const SKID_BURST := 0.9
const GROUND_REACH := 1.5
const BODY_LAYER := 2
const BROKEN_CLIPS := {&"idle": &"idle3", &"walk": &"walk3", &"run": &"run3", &"stun": &"stun3", &"death": &"death3"}
const BUSY: Array[StringName] = [&"Shift", &"Fog", &"Whirl", &"Leap"]
const ENTRANCE := 8.0
const LEAVE := 3.8
const RISES := 1.5
const RISES_FROM := 1.6
const LOOK_AT := 0.3
const FOG_AT := 1.35
const LOST_AT := 2.3
const PAN_TIME := 1.0
const RIDE_AT := 0.35
const RIDE_TIME := 2.0
const RIDE_FAR := 6.0
const RIDE_FROM := 0.9
const RIDE_TO := 4.4
const PASS_FROM := 0.95
const PASS_UNTIL := 1.6
const PASS_DARK := 0.9
const SHOW_AT := 5.05
const FACE_AT := 6.75
const WALL_AT := 6.6
const HOME_AT := 7.45
const CROSS_TIME := 0.45
const BEHIND := 2.3
const CLOSE_FOV := 40.0
const FEET_REST := 0.12
const FEET_SLOW := 0.3
const FEET_WAKE := 0.15
const BRACE_PACE := 1.1
const DOWN_AT := 1.3
const UP_AT := 0.6
const PLAYER_ROOM := 6.0
const POST_WIDTH := 3.0
const NIGHT_DUST := 0.55
const KNEE_DUST := 0.45
const SEES_FROM := 11.0
const WHET_REACH := 60.0
const WHET_LOUDNESS := -5.0
const WHET_STOP := 0.08
const Fog := preload("res://characters/enemies/mezu/mezu_fog.gd")
const Dust := preload("res://characters/enemies/mezu/mezu_dust.gd")
const Hooves := preload("res://characters/enemies/mezu/mezu_hooves.gd")
const Look := preload("res://characters/enemies/mezu/mezu_look.gd")
const Kneel := preload("res://characters/enemies/mezu/mezu_kneel.gd")
const Ram := preload("res://characters/enemies/boss/boss_ram.gd")
const Life := preload("res://characters/enemies/boss/boss_life.gd")
const Steps := preload("res://characters/enemies/boss/boss_steps.gd")
const Ending := preload("res://characters/enemies/mezu/mezu_ending.gd")
const Farewell := preload("res://characters/enemies/mezu/mezu_farewell.gd")
const Listener := preload("res://characters/enemies/mezu/mezu_listener.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")

@export_group("Phases")
@export var phase_two_health: float = 155.0
@export var phase_three_health: float = 88.0
@export var fog_attacks: Array[BossAttack] = []
@export var broken_attacks: Array[BossAttack] = []
## What follows an attack when he chains, by the clip of the first
@export var follow_ups: Dictionary[StringName, BossAttack] = {}
@export var broken_cut_off: BossAttack
@export var broken_far_cut_off: BossAttack
@export var broken_cooldown: float = 0.6

@export_group("Fog Charge")
@export var fog_charge: BossAttack
@export var fog_charges: int = 2
@export var fog_cooldown: float = 11.0
@export var fog_brace: float = 1.0
@export var fog_run_speed: float = 9.5

@export_group("Whirl")
@export var whirl_damage: float = 25.0
@export var whirl_inner: float = 0.0
@export var whirl_outer: float = 4.2
@export var whirl_cooldown: float = 10.5

@export_group("Leap")
@export var leap_damage: float = 32.0
@export var leap_radius: float = 1.9
@export var leap_farthest: float = 8.0
@export var leap_cooldown: float = 7.0

@export_group("Post")
## Where he sharpens the spear outside a fight, facing the way each marker does. Empty uses two spots beside his place
@export var post: Array[Node3D] = []

@export_group("Impact")
@export var spear_sound: AudioStream
@export var sweep_sound: AudioStream
@export var hoof_sound: AudioStream
@export var skid_sound: AudioStream
## One for each stroke of the stone
@export var whet_sounds: Array[AudioStream] = []
@export var fog_sound: AudioStream
@export var stamp_sound: AudioStream
@export var crack_sound: AudioStream
@export var snap_sound: AudioStream
@export var chain_sound: AudioStream
@export var rise_sound: AudioStream

var phase: int = 1
var fog: Fog
var look: Look
var life: Life
var ring: DangerMarker
var in_scene := false
var _whet := AudioStreamPlayer3D.new()
var _met := false
var _charging := false
var _hoof_at := Vector3.ZERO
var _fog_wait := 0.0
var _whirl_wait := 0.0
var _leap_wait := 0.0
var _duel := {}
var _leaving := false
var _gait: StringName = &""
var _gait_pace := 1.0
var _feet_still := 0.0
var _feet_move := 0.0
var _feet_rest := false
var _last_place := Vector3.ZERO
var _scene_near := false
var _listener: Listener
var _kneel: Kneel

func _ready() -> void:
	super._ready()
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	ring = RingMarker.new()
	add_child(ring)
	keep_off_bodies(marker)
	keep_off_bodies(ring)
	look = Look.new()
	add_child(look)
	var hooves := Hooves.new()
	add_child(hooves)
	Steps.on(self, look._skeleton).stepped.connect(hooves.turned)
	life = Life.on(self, look._skeleton)
	add_child(Ram.new(self))
	_whet.bus = &"SFX"
	_whet.max_distance = WHET_REACH
	_whet.position = Vector3.UP
	_whet.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_whet)
	fog = Fog.new()
	add_child(fog)
	_kneel = Kneel.on(self)
	if has_post() and not post.is_empty():
		global_transform = post_spot(0)
	_duel = {"attacks": attacks, "cut_off": cut_off_attack, "far": far_cut_off_attack, "rest": attack_cooldown}

func _self_and_player() -> Array[RID]:
	var skip := super()
	skip.append(_kneel.get_rid())
	return skip

func keep_off_bodies(of: Node) -> void:
	for decal: Decal in of.find_children("*", "Decal", true, false):
		decal.cull_mask &= ~BODY_LAYER

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_dim_ring_dust()
	_match_feet(delta)
	var state := state_machine.current_state
	_fog_wait = maxf(_fog_wait - delta, 0.0)
	_whirl_wait = maxf(_whirl_wait - delta, 0.0)
	_leap_wait = maxf(_leap_wait - delta, 0.0)
	var running := state != null and state.name in [&"Charge", &"Fog"] and bool(state.get(&"_running"))
	if running and (not _charging or horizontal_distance_to(_hoof_at) >= HOOF_EVERY):
		hoof()
	elif _charging and not running:
		_hit_ground(global_position - global_basis.z * SKID_BURST, SKID_BURST, 0.0, 1.3, skid_sound)
	_charging = running
	if not _met and is_awake():
		_choose_shot()

func hoof() -> void:
	_hoof_at = global_position
	_hit_ground(global_position, HOOF_BURST, 0.0, 0.8, hoof_sound)

func gallop() -> void:
	if horizontal_distance_to(_hoof_at) >= HOOF_EVERY:
		hoof()

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	_gait = anim if anim in [&"walk", &"run"] else &""
	_gait_pace = speed
	_feet_still = 0.0
	_feet_rest = false
	_play(anim, blend, speed)

func _play(anim: StringName, blend: float, speed: float) -> void:
	super.play_anim(BROKEN_CLIPS.get(anim, anim) if phase == 3 else anim, blend, speed)

## His legs only walk while he really gets anywhere
func _match_feet(delta: float) -> void:
	var moved := horizontal_distance_to(_last_place) / delta
	_last_place = global_position
	if _gait == &"":
		return
	_feet_still = _feet_still + delta if moved < FEET_SLOW else 0.0
	_feet_move = _feet_move + delta if _feet_still == 0.0 else 0.0
	if not _feet_rest and _feet_still >= FEET_REST:
		_feet_rest = true
		_play(&"idle", 0.2, 1.0)
	elif _feet_rest and _feet_move >= FEET_WAKE:
		_feet_rest = false
		_play(_gait, 0.15, _gait_pace)

## A charge starts with a coil, not with a run that stands still
func restart_anim(anim: StringName, speed: float, blend: float = 0.0) -> void:
	if anim != &"attackRun":
		super.restart_anim(anim, speed, blend)
		return
	var waits := speed <= 0.0
	play_anim(&"brace" if waits else anim, 0.12, BRACE_PACE if waits else speed)
	var seconds := fog_brace if state_machine.current_state.name == &"Fog" else charge_brace_time()
	anim_player.seek(maxf(anim_player.current_animation_length - seconds * BRACE_PACE - 0.04, 0.0) if waits else 0.0)

## The clips themselves hold the point low enough, tipping the spear would pull it out of his left hand
func _is_striking() -> bool:
	return state_machine.current_state.name != &"Charge" and super._is_striking()

func on_strike(attack: BossAttack) -> void:
	match attack.anim:
		&"attackUpperpunch":
			_hit_ground(global_position, attack.radius, attack.radius * 0.6, 1.2, sweep_sound)
		&"cut", &"slash":
			_hit_ground(global_position - global_basis.z * (attack.radius - 0.6), 0.9, 0.0, 0.7, sweep_sound)
		&"cleave", &"smash":
			_hit_ground(global_position - global_basis.z * (attack.near_edge + attack.length - 0.4), 0.7, 0.0, 1.5, spear_sound)
			_shake(1.5)
		&"lash":
			play_sound(chain_sound)
			_hit_ground(global_position - global_basis.z * (attack.near_edge + attack.length - 0.3), 0.6, 0.0, 1.1, spear_sound)
		_:
			_hit_ground(global_position - global_basis.z * TIP_AHEAD, SPEAR_BURST, 0.0, 1.2, spear_sound)

func burst_ground(at: Vector3, size: float, inner: float, strength: float, sound: AudioStream) -> void:
	_hit_ground(at, size, inner, strength, sound)

func _hit_ground(at: Vector3, size: float, inner: float, strength: float, sound: AudioStream) -> void:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * GROUND_REACH, at + Vector3.DOWN * GROUND_REACH, collision_mask, _self_and_player())
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	play_sound(sound)
	if ground.is_empty():
		return
	var burst := GroundBurst.spawn(get_parent(), ground.position, size, inner, strength)
	if in_scene:
		burst.process_mode = Node.PROCESS_MODE_ALWAYS
	var dust := ((burst.get_child(0) as GPUParticles3D).draw_pass_1 as QuadMesh).material as StandardMaterial3D
	dust.albedo_color = Color(Color.WHITE * air_light(), 1.0)

func kneel_down() -> void:
	Dust.puff(get_parent(), ground_at(global_position), KNEE_DUST, air_light())
	play_sound(stamp_sound)

func _shake(degrees: float) -> void:
	var player := get_player() as Player
	if player != null and horizontal_distance_to(player.global_position) < 10.0:
		player._kick_camera(Vector3.DOWN, degrees)

func ground_at(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 4.0, point + Vector3.DOWN * 8.0, 1, _self_and_player())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else point

func arena_center() -> Vector3:
	var center := _spawn.origin
	if arena != null and arena.get_child_count() > 0:
		var shape := (arena.get_child(0) as Node3D).global_position
		center = Vector3(shape.x, _spawn.origin.y, shape.z)
	return center

func wants_shift() -> bool:
	return (phase == 1 and stats.current_health <= phase_two_health) or (phase == 2 and stats.current_health <= phase_three_health)

func begin_phase(number: int) -> void:
	phase = number
	attacks = [_duel["attacks"], fog_attacks, broken_attacks][number - 1]
	cut_off_attack = broken_cut_off if number == 3 else _duel["cut_off"]
	far_cut_off_attack = broken_far_cut_off if number == 3 else _duel["far"]
	attack_cooldown = broken_cooldown if number == 3 else _duel["rest"]
	max_combo = 2 if number == 3 else 1
	_swings_left = 1
	_fog_wait = 0.0
	_whirl_wait = 2.5
	_leap_wait = 0.0

func next_special() -> StringName:
	if phase == 2 and _fog_wait <= 0.0:
		return &"Fog"
	if phase == 3 and _whirl_wait <= 0.0 and distance_to_player() <= whirl_outer - 0.6:
		return &"Whirl"
	return &""

func rest_special(state: StringName) -> void:
	match state:
		&"Fog":
			_fog_wait = fog_cooldown
		&"Whirl":
			_whirl_wait = whirl_cooldown
		&"Leap":
			_leap_wait = leap_cooldown

func wants_charge(distance: float) -> bool:
	if phase < 3:
		return super.wants_charge(distance)
	return _leap_wait <= 0.0 and distance >= 3.6 and distance <= leap_farthest and is_aimed_at(get_player().global_position)

func gap_closer() -> StringName:
	return &"Leap" if phase == 3 else &"Charge"

func wants_combo(combo_count: int) -> bool:
	return follow_ups.has(current_attack.anim) and super.wants_combo(combo_count)

func combo_next() -> BossAttack:
	return follow_ups.get(current_attack.anim, combo_attack)

func clear_way(direction: Vector3, most: float) -> float:
	var room := room_ahead(direction, most)
	while room > 0.0 and _off_center(global_position + direction * room) > arena_reach() and _off_center(global_position + direction * room) > _off_center(global_position):
		room -= 0.25
	return maxf(room, 0.0)

func _off_center(point: Vector3) -> float:
	return ((point - arena_center()) * Vector3(1.0, 0.0, 1.0)).length()

## How far from the middle of the arena he goes
func arena_reach() -> float:
	if arena != null and arena.get_child_count() > 0:
		var round_shape := (arena.get_child(0) as CollisionShape3D).shape as CylinderShape3D
		if round_shape != null:
			return round_shape.radius - 1.2
	return 12.0

## True where the attack under way will still land, for practice fights
func threatens(point: Vector3, slack: float) -> bool:
	var state := state_machine.current_state
	return state.has_method(&"threatens") and state.call(&"threatens", point, slack)

func reset_fight() -> void:
	if is_alive():
		_met = false
	super.reset_fight()
	if is_alive():
		clear_marks()
		begin_phase(1)
		look.restore()
		fog.clear(0.4)
		if not has_post():
			play_anim(&"idle")
			return
		if not post.is_empty():
			global_transform = post_spot(0)
		state_machine.current_state.start_over()

func clear_marks() -> void:
	ring.hide_marker()
	look.pull_chains_in()

func _on_player_died() -> void:
	super._on_player_died()
	if is_alive():
		clear_marks()

func _on_died() -> void:
	clear_marks()
	look.glow = 0.0
	fog.clear(3.0)
	super._on_died()

func make_ending() -> BossEnding:
	return Ending.new()

## Beaten: nothing bursts, he grows faint and is gone
func fade_away() -> void:
	if _leaving:
		return
	_leaving = true
	Farewell.new().begin(self)

func _dim_ring_dust() -> void:
	var ring_wall := (barrier if is_instance_valid(barrier) else null) as PropBarrier
	if ring_wall == null or ring_wall._dusts.is_empty():
		return
	var dust := (ring_wall._dusts[0].draw_pass_1 as QuadMesh).material as StandardMaterial3D
	var shade := Color(Color.WHITE * air_light(), 1.0)
	if not dust.albedo_color.is_equal_approx(shade):
		dust.albedo_color = shade

## How bright to paint dust and mist that no light falls on. 1 by day
func air_light() -> float:
	var air := get_world_3d().environment
	return pow(air.background_energy_multiplier, NIGHT_DUST) if air != null else 1.0

## Before his scene he also notices a player still coming up to the ring
func player_in_arena() -> bool:
	return super.player_in_arena() or _sees_player_coming()

## The ring's wall stands between them as soon as his scene waits, so sight only counts before that
func _sees_player_coming() -> bool:
	if get_player() == null or not is_awake() or is_introduced() or player_calms_enemies():
		return false
	if barrier._intro_playing:
		return true
	if barrier._intro_waiting:
		return distance_to_player() <= SEES_FROM + EDGE_SLACK
	return distance_to_player() <= SEES_FROM and can_see_player()

## The loop outside a fight only belongs to a Mezu with an arena
func has_post() -> bool:
	return not _met and arena != null

func meet() -> void:
	_met = true

## The spot of his post he walks to, 0 or 1
func post_spot(index: int) -> Transform3D:
	if post.is_empty():
		return _spawn.translated_local(Vector3(POST_WIDTH * (1.0 - 2.0 * index), 0.0, 0.0))
	return post[index % post.size()].global_transform

## With a scene to come he stays at his work until it starts
func can_notice_target() -> bool:
	return is_introduced() and super.can_notice_target()

func _on_hit_received(damage: float) -> void:
	if is_introduced():
		super._on_hit_received(damage)

func whet(stroke: int) -> void:
	_whet.stream = whet_sounds[stroke]
	_whet.volume_db = WHET_LOUDNESS
	_whet.play()
	look.spark()

## The stone left the blade in the middle of a stroke
func stop_whetting() -> void:
	if _whet.playing:
		_scene_tween().tween_property(_whet, ^"volume_db", -50.0, WHET_STOP)

func _choose_shot() -> void:
	var player := get_player()
	if player != null and is_instance_valid(barrier) and barrier.has_node(^"Shot"):
		(barrier.get_node(^"Shot") as Node3D).global_transform = _first_view(player.global_position, 0.0)

## From behind the player's shoulder, past him and up to Mezu. While he gets up the camera sinks and looks up at him
func _first_view(from: Vector3, t: float, gets_up := 0.0) -> Transform3D:
	var way := ((global_position - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var side := way.cross(Vector3.UP)
	var k := smoothstep(0.5, LOST_AT + 0.2 + gets_up * 0.3, t)
	var up := smoothstep(gets_up - 0.8, gets_up + 1.2, t) if gets_up > 0.0 else 1.0
	var eye := (from - way * 3.3 + side * 1.0 + Vector3.UP * 2.1).lerp(global_position - way * lerpf(2.9, 5.7, up) + side * 0.8 + Vector3.UP * lerpf(1.35, 1.2, up), k)
	eye.y = maxf(eye.y, ground_at(eye).y + 0.7)
	return Transform3D(Basis.IDENTITY, eye).looking_at(global_position + Vector3.UP * lerpf(-0.7, lerpf(0.95, 1.3, up), k))

## Puts the stone away and gets up, for a fight whose scene he already had. Returns how long it takes
func get_up() -> float:
	restart_anim(&"leave", RISES, 0.3)
	anim_player.seek(RISES_FROM)
	return (LEAVE - RISES_FROM) / RISES

func _is_down() -> bool:
	var at := anim_player.current_animation_position if anim_player.is_playing() else 0.0
	match anim_player.current_animation:
		&"sharpen", &"wipe", &"edge":
			return true
		&"kneel":
			return at > DOWN_AT
		&"rise":
			return at < UP_AT
	return false

## Between the moment the player comes near and the scene he must not freeze, and neither must the hero
func watch_for_scene() -> void:
	if _met or not is_instance_valid(barrier):
		return
	var waits := barrier._intro_waiting
	if waits and not _scene_near:
		_scene_near = true
		velocity = Vector3.ZERO
		anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
		for burst in get_parent().get_children():
			if burst is GroundBurst:
				burst.process_mode = Node.PROCESS_MODE_ALWAYS
		if not _is_down():
			play_anim(&"idle", 0.35)
	elif waits and not anim_player.is_playing():
		play_anim(&"idle" if anim_player.assigned_animation == &"rise" else &"sharpen", 0.3)
	elif _scene_near and not waits:
		_scene_near = false
		anim_player.process_mode = Node.PROCESS_MODE_INHERIT
		if is_instance_valid(_listener):
			_listener.finish()
			_listener = null
		if state_machine.current_state.name == &"Idle":
			state_machine.current_state.take_up()
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if _scene_near and cutscene != null and cutscene.is_playing():
		_let_player_breathe()

func _let_player_breathe() -> void:
	if not is_instance_valid(_listener):
		_listener = Listener.new()
		_listener.begin(get_player() as Player)

func raises_wall() -> void:
	barrier.call(&"_raise")

func play_entrance() -> float:
	_met = true
	in_scene = true
	look._skeleton.process_mode = Node.PROCESS_MODE_ALWAYS
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	velocity = Vector3.ZERO
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	cutscene.finished.connect(_on_entrance_seen, CONNECT_ONE_SHOT)
	var player := get_player() as Player
	_let_player_breathe()
	var from := player.global_position
	var wide := get_viewport().get_camera_3d().fov
	var later := LEAVE if _is_down() else 0.0
	var lost := LOST_AT + later
	_scene_tween().tween_method(func(t: float) -> void: cutscene.aim(_first_view(from, t, later), lerpf(wide, CLOSE_FOV, smoothstep(0.3, 2.0, t))), 0.0, lost, lost)
	if _is_down():
		_at(LOOK_AT, play_anim.bind(&"leave", 0.2))
	var toward := (from - global_position) * Vector3(1.0, 0.0, 1.0)
	var turn := angle_difference(rotation.y, atan2(-toward.x, -toward.z))
	_scene_tween().tween_property(self, ^"rotation:y", turn, 1.2).as_relative().set_trans(Tween.TRANS_SINE).set_delay(LOOK_AT + 0.4 + later * 0.85)
	_at(LOOK_AT + 0.6, _set_glow.bind(0.5, 0.6))
	_at(FOG_AT + later, play_sound.bind(fog_sound))
	fog.show_him(0.0)
	_at(FOG_AT + later, fog.roll.bind(1.0, 0.85))
	_at(lost - 0.35, _fade_out)
	_at(lost, _step_behind.bind(player, cutscene))
	return ENTRANCE + later

func _set_glow(amount: float, seconds: float) -> void:
	_scene_tween().tween_property(look, ^"glow", amount, seconds)

func _fade_out() -> void:
	_set_glow(0.0, 0.3)
	_scene_tween().tween_method(_fade_body, 0.0, 1.0, 0.35)

## The fog hides that the player and the camera are set down inside the ring.
## From here the picture never cuts: it turns round to the player while the hooves run round both
func _step_behind(player: Player, cutscene: Cutscene) -> void:
	var center := arena_center()
	var out := ((player.global_position - center) * Vector3(1.0, 0.0, 1.0)).limit_length(PLAYER_ROOM)
	player.global_position = ground_at(center + out) + Vector3.UP * 0.05
	player.reset_physics_interpolation()
	var ahead := (-out).normalized() if out.length() > 0.5 else -_spawn.basis.z
	player.armature.rotation.y = player.yaw_toward(player.global_position + ahead)
	_listener.listen()
	_fade_body(1.0)
	_cast_shadow(false)
	var face := player.global_position
	var side := ahead.cross(Vector3.UP)
	fog.eye_of_calm(face + ahead * 1.5, 1.5)
	cutscene.cross_to(_second_view(face, ahead, side, 0.0), 0.4)
	_scene_tween().tween_method(func(t: float) -> void: cutscene.aim(_second_view(face, ahead, side, t), CLOSE_FOV), 0.0, HOME_AT - LOST_AT, HOME_AT - LOST_AT)
	_at(RIDE_AT, _ride_round.bind(face, ahead))
	_at(SHOW_AT - LOST_AT - 0.3, _stand_behind.bind(face, ahead))
	_at(SHOW_AT - LOST_AT, _show_behind)
	_at(FACE_AT - LOST_AT, _turn_view.bind(player))
	_at(HOME_AT - LOST_AT + 0.05, cutscene.cross_home.bind(CROSS_TIME))
	_at(WALL_AT - LOST_AT, raises_wall)
	_at(WALL_AT - LOST_AT, cutscene.shake.bind(0.12, 0.7))

func _second_view(face: Vector3, ahead: Vector3, side: Vector3, t: float) -> Transform3D:
	var pan := smoothstep(0.1, 0.1 + PAN_TIME, t)
	var back := smoothstep(SHOW_AT - LOST_AT - 0.4, SHOW_AT - LOST_AT + 0.9, t)
	var eye := face + ahead * (lerpf(2.7, 3.0, pan) + 1.5 * back) + side * lerpf(0.9, 1.25, back) + Vector3.UP * lerpf(1.35, 0.95, back)
	eye.y = maxf(eye.y, ground_at(eye).y + 0.5)
	var spot := face + Vector3.UP * lerpf(1.15, 1.6, back) - ahead * 0.8 * back
	var toward := (spot - eye).normalized()
	var start := Basis.looking_at((ahead + Vector3.DOWN * 0.02).normalized())
	var turn := start.slerp(Basis.looking_at(toward), pan) if pan > 0.0 else start
	if pan > 0.0 and pan < 1.0:
		var end := Basis.looking_at(toward).get_euler()
		var from := start.get_euler()
		turn = Basis.from_euler(Vector3(lerpf(from.x, end.x, pan), from.y + lerpf(0.0, fposmod(end.y - from.y, TAU), pan), 0.0))
	return Transform3D(turn, eye)

## Past the player's left, behind him and up on his right. Where the camera looks he passes as a shape in the fog
func _ride_round(face: Vector3, ahead: Vector3) -> void:
	play_anim(&"run", 0.0, 1.35)
	fog.show_him(0.6)
	_scene_tween().tween_method(_ride_to.bind(face, ahead), 0.0, 1.0, RIDE_TIME)
	for i in 12:
		_at(RIDE_TIME * i / 11.5, func() -> void: SpotSound.play_at(get_parent(), hoof_sound, global_position, 45.0, 4.0))

func _ride_to(k: float, face: Vector3, ahead: Vector3) -> void:
	var out := ahead.rotated(Vector3.UP, lerpf(RIDE_FROM, RIDE_TO, k))
	global_position = ground_at(face + out * RIDE_FAR)
	var way := Vector3.UP.cross(out)
	rotation.y = atan2(-way.x, -way.z)
	reset_physics_interpolation()
	look.keep_up()
	var t := k * RIDE_TIME
	_fade_body(1.0 - PASS_DARK * smoothstep(0.0, 0.2, t - PASS_FROM + 0.2) * (1.0 - smoothstep(0.0, 0.25, t - PASS_UNTIL + 0.1)))

func _stand_behind(face: Vector3, ahead: Vector3) -> void:
	_fade_body(1.0)
	global_position = ground_at(face - ahead * BEHIND)
	rotation.y = atan2(-ahead.x, -ahead.z)
	reset_physics_interpolation()
	play_anim(&"loom", 0.0)
	look.keep_up()
	_cast_shadow(true)

func _fade_body(gone: float) -> void:
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.transparency = gone
	look.fade_chains(1.0 - gone)

func _cast_shadow(on: bool) -> void:
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _show_behind() -> void:
	_scene_tween().tween_method(_fade_body, 1.0, 0.0, 0.7)
	_set_glow(1.0, 0.35)
	play_sound(rise_sound)
	fog.show_him(1.0)
	fog.roll(0.75, 0.9)

func _turn_view(player: Player) -> void:
	var toward := global_position - player.global_position
	player.spring_arm_pivot.rotation.y = atan2(-toward.x, -toward.z)
	player.settle_camera()

func _on_entrance_seen() -> void:
	in_scene = false
	look._skeleton.process_mode = Node.PROCESS_MODE_INHERIT
	anim_player.process_mode = Node.PROCESS_MODE_INHERIT
	play_anim(&"idle", 0.4)
	_listener.finish()
	create_tween().tween_property(look, ^"glow", 0.0, 1.5)
	fog.clear(2.5)

func _scene_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _at(seconds: float, what: Callable) -> void:
	_scene_tween().tween_callback(what).set_delay(seconds)

## Gozu, the ox headed brute guarding the cave chamber. Slow and heavy.
## Outside a fight he makes his rounds: shakes each cage, tries its bolt, counts them off, starts again.
## Fights whoever walks into his chamber, in three phases with their own attacks:
## club, smash, kick and horn charge; from phase_two_health a cage torn off the one chain that holds them all, dragged and swung;
## from phase_three_health, after he smashes that cage, horns on fire, charges in a row that leave burning ground.
## In the last phase, running into one of his pillars breaks it and stuns him. Drops the Gate Seal (drop_item_id) for Enma's gate.
class_name GozuBoss
extends ArenaBoss

const BODY_LAYER := 2
const DUST_TINT := Color(0.5, 0.58, 0.75)
const SCENE_DUST := Color(0.16, 0.17, 0.2)
const BrokenGround := preload("res://systems/combat/broken_ground.gd")
const STONE_COLOR := Color(0.36, 0.38, 0.44)
const GROUND_REACH := 1.5
const Look := preload("res://characters/enemies/gozu/gozu_look.gd")
const Flail := preload("res://characters/enemies/gozu/gozu_flail.gd")
const Burn := preload("res://characters/enemies/gozu/gozu_burn.gd")
const Cage := preload("res://characters/enemies/gozu/gozu_cage.gd")
const Rounds := preload("res://characters/enemies/gozu/gozu_rounds.gd")
const Line := preload("res://characters/enemies/gozu/gozu_line.gd")
const Watch := preload("res://characters/enemies/gozu/gozu_watch.gd")
const Sight := preload("res://characters/enemies/gozu/gozu_sight.gd")
const Gaze := preload("res://characters/enemies/gozu/gozu_gaze.gd")
const Life := preload("res://characters/enemies/boss/boss_life.gd")
const Pillar := preload("res://characters/enemies/gozu/gozu_pillar.gd")
const Ram := preload("res://characters/enemies/boss/boss_ram.gd")
const Stage := preload("res://characters/enemies/gozu/gozu_stage.gd")
const FireLine := preload("res://characters/enemies/gozu/gozu_fire_line.gd")
const QUAKE := preload("res://characters/enemies/gozu/gozu_quake.tres")
const CAGE_QUAKE := preload("res://characters/enemies/gozu/gozu_cage_quake.tres")
const RAGES := preload("res://characters/enemies/gozu/gozu_rages.res")
const Ending := preload("res://characters/enemies/gozu/gozu_ending.gd")
const Farewell := preload("res://characters/enemies/gozu/gozu_farewell.gd")
const Flame := preload("res://characters/enemies/gozu/fire/gozu_flame.gd")
const CAGE_MODEL := preload("res://assets/cave/gozu_cage.glb")
const CAGE_ATTACKS: Array[StringName] = [&"cast", &"whirl", &"heave"]
const CLUB_ATTACKS: Array[StringName] = [&"attackScratch", &"attackUpperpunch", &"sweep"]
const KICK_ANGLE := 130.0
const FAR_FROM := 3.0
const FAR_WAIT := 0.5
const NEXT_CHARGE := 0.6
const KINDLE_TIME := 0.65
const BACK_OFF := 0.9
const CAGE_ROOM := 1.2
const DROP_RADIUS := 1.3
const DROP_WARN := 1.3
const DROP_DAMAGE := 20.0
const JERK := 0.35
const SMASH_AHEAD := 3.3
const SMASH_ASIDE: Array[float] = [50.0, 68.0, 34.0, 90.0]
const SMASH_ROOM := 0.8
const SMASH_WARN := 1.4
const ROUND_ROOM := 2.7
const PILLAR_STUN := 2.1
const RECOIL := 4.5
const PILLAR_WIDE := 0.5
const TOUCHES: Dictionary[StringName, float] = {&"mixamorig_LeftHand": 0.1, &"mixamorig_RightHand": 0.1, &"mixamorig_LeftForeArm": 0.12, &"mixamorig_RightForeArm": 0.12, &"mixamorig_LeftArm": 0.2, &"mixamorig_RightArm": 0.2, &"mixamorig_Head": 0.2}
const CLUB_AWAY := 5.0
const CLUB_BESIDE := 2.3
const CLUB_AHEAD := 4.0
const GAITS: Dictionary[StringName, float] = {&"walk": -7.0, &"walk_drag": -7.0, &"run": -3.0, &"run_drag": -3.0, &"attackRun": 0.0}
const HOOF_DOWN := 0.05
const PILLAR_VIEW := 2.6
const PILLAR_ROOM := 1.2
const ENTRANCE := 8.2
const LOOK_AT := 0.9
const TURN_AT := 1.9
const STARE_AT := 4.05
const SNORT_AT := 4.42
const SLAM_AT := 6.12
const PULL_BACK_AT := 6.0
const PULLED_BACK_AT := 7.2
const HIDE_AT := 2.4
const CLOSE_LENS := 54.0
const TURN_LENS := 50.0
const STARE_LENS := 58.0
const SHOT_SIDES: Array[float] = [0.35, -0.35, 0.6, -0.6, 0.15, -0.15, 0.85, -0.85, 1.1, -1.1]
const SHOT_HIGHS: Array[float] = [1.2, 1.7, 0.8]
const HIS_HEAD := Vector3(0.0, 2.45, -0.45)
const TURN_OFF := 5.2
const FACE_LIGHT := Color(1.0, 0.86, 0.7)
const STARE_OFF := 3.8
const WIDE_OFFS: Array[float] = [7.4, 6.6, 5.8, 5.0]
const HIDE_STEP := 0.22
const STEPS: Array[Array] = [[2.0, 2.55, 0.34], [2.7, 3.25, 0.38], [3.4, 3.95, 0.28]]
const WAVES := 4
const WAVE_STEP := 0.1
const WALL_AT := 6.55
const CLUB_LANDS := Vector3(0.1, 0.0, -2.1)
const CAGE_BUMP := 1.02
const GRIP_ALONG := 0.128
const GRIP_DEPTH := 0.081
const HAUL_SHARE := 0.55
const HAULED := 0.6
const DROP_RIPPLE := 1.2
const WATCH_END := 1.0
const TEAR_AFTER := 0.48
const WATCH_ROOM := 3.4
const WATCH_LENS := 62.0
const CRUSH_AT := 0.55
const CRUSH_PUSH := 16.0
const FREE_ROOM := 3.0
const SHOVE_FAST := 11.0
const SHOVE_SLOW := 1.5
const SHOVE_EASE := 9.0
const HOLD_OFF := 9.0
const FURY_FROM := 0.2
const SMASHES_AT := 2.82
const FURY_LATE := 0.35
const FURY_TILL := 5.55
const FURY_SIDES: Array[float] = [0.35, 0.6, 0.1, 0.85, 1.1, -0.15]
const FURY_OFFS: Array[float] = [4.8, 4.3]
const FURY_NEAR := 3.5
const FURY_LENS := 54.0
const EYE_HIGH := 1.7
const SPARKS := Color(1.0, 0.62, 0.24)
const DRAGGED: Array[StringName] = [&"idle", &"walk", &"run"]
const MUZZLE := Vector3(0.0, 0.05, 0.42)
const VIEW_ROOM := 0.35
const SHADOW := 0.45
const HIDES_NEAR := 6.0
const PATIENCE := 1.5
const FORGETS := 0.5
const QUAKE_NEAR := 2.25
const QUAKE_FAR := 3.7
const QUAKE_HIDES := 1.7
const CAGE_BESIDE := 1.15
const SAME_WAY := 1.2
const WHIRL_LONG := 3.3
const WHIRL_LEAST := 2.1
const WHIRL_EDGE := 0.5
const STAGE_REACH := 9.0
const STAGE_OFF := 2.4
const RAGE_SIDES: Array[float] = [0.45, -0.45, 0.75, -0.75, 0.15, -0.15, 1.05, -1.05, 1.4, -1.4, 1.9, -1.9]
const RAGE_FAR := 4.3
const RAGE_CLOSE := 3.1
const RAGE_LENS := 50.0
const RAGE_CREEPS := 2.6
const LONGEST_SCENE := 30.0
const GRIPS_FOR := 1.5

@export_group("Phases")
@export var phase_two_health: float = 185.0
@export var phase_three_health: float = 104.0
@export var second_attacks: Array[BossAttack] = []
@export var third_attacks: Array[BossAttack] = []
@export var second_cut_off: BossAttack
@export var second_far_cut_off: BossAttack
@export var charges_in_a_row: int = 3
@export var wild_charge_range: float = 2.4
@export var wild_recovery: float = 0.35
@export var wild_combo: float = 0.55
@export var wild_overshoot: float = 8.0
@export var wild_distance: float = 4.3

@export_group("Room")
@export var lock_cage: Node3D
@export var cages: Array[Node3D] = []
@export var pillars: Array[Node3D] = []
@export var blue_flames: Array[Node3D] = []

@export_group("Sound")
@export var lock_sound: AudioStream
@export var out_sound: AudioStream
@export var hoof_sounds: Array[AudioStream] = []
@export var creak_sound: AudioStream
@export var knock_sound: AudioStream
@export var smash_sound: AudioStream
@export var snap_sound: AudioStream
@export var thump_sound: AudioStream
@export var chain_sound: AudioStream
@export var crash_sound: AudioStream
@export var throw_sound: AudioStream
@export var ignite_sound: AudioStream
@export var scrape_sound: AudioStream

var phase: int = 1
var look: Look
var torches: Node3D
var flail: Flail
var _met := true
var _first_attacks: Array[BossAttack] = []
var _first_cut_off: BossAttack
var _first_far_cut_off: BossAttack
var _far_for := 0.0
var _barred: BossAttack
var _charges := 0
var _calm_overshoot := 0.0
var _calm_distance := 0.0
var _burns: Array[Node3D] = []
var _burnt: Array[Node3D] = []
var _drops: Array[Node3D] = []
var _model_rest: Transform3D
var _skeleton: Skeleton3D
var _hand := -1
var _grip := Transform3D.IDENTITY
var rounds: Rounds
var _trail: Burn
var _hooked: Node3D
var _seen_from: Transform3D
var _cage_time := -1.0
var _in_scene := false
var _leaving := false
var _line: Line
var _gaze: Gaze
var _life: Life
var _watch: Watch
var sight := Sight.new(self)
var _shot: Array[Transform3D] = []
var _club_up := 0.0
var _gait: StringName
var _gait_at := 0.0
var _rammed := false
var _hit_pillar := false
var _smash_yaw := 0.0
var _shoved_to := Vector3.INF
var whirl_reach := WHIRL_LONG
var pound_ahead := 0.0
var _hidden_for := 0.0
var _round_post: Node3D
var _round_side := 0.0
var _round_left := 0.0
var _calm_charge_range := 0.0
var _calm_recovery := 0.0
var _calm_combo := 0.0
var _stage: Stage
var _fire_line: FireLine
var _stone_struck := false
var blow_stopped := false

@onready var _model: Node3D = $Model

func _ready() -> void:
	super._ready()
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	keep_off_bodies(marker)
	_model_rest = _model.transform
	_skeleton = _model.find_child("Skeleton3D", true, false)
	_hand = _skeleton.find_bone(&"mixamorig_LeftHand")
	_grip = _find_grip()
	_first_attacks = attacks
	_calm_overshoot = charge_overshoot
	_calm_distance = space_distance
	_calm_charge_range = charge_min_range
	_calm_recovery = charge_recovery
	_calm_combo = combo_chance
	second_attacks = second_attacks.duplicate()
	for i in second_attacks.size():
		if second_attacks[i].anim == &"whirl":
			second_attacks[i] = second_attacks[i].duplicate()
	if not anim_player.has_animation_library(&"rages"):
		anim_player.add_animation_library(&"rages", RAGES)
	_first_cut_off = cut_off_attack
	_first_far_cut_off = far_cut_off_attack
	if lock_cage != null and lock_cage not in cages:
		cages.append(lock_cage)
	for cage in cages:
		for part: GeometryInstance3D in cage.find_children("*", "GeometryInstance3D", true, false):
			part.layers = BODY_LAYER
	for attack in second_attacks + third_attacks:
		if not has_anim(attack.anim):
			push_error("%s: no animation %s for its attacks" % [name, attack.anim])
	look = Look.new()
	add_child(look)
	_gaze = Gaze.new()
	_skeleton.add_child(_gaze)
	Life.Steps.on(self, _skeleton).stepped.connect(func(_side: int, _place: Vector3) -> void: _put_hoof_down(GAITS[&"walk"]))
	_life = Life.on(self, _skeleton)
	add_child(Ram.new(self))
	add_to_group(&"warm_up")
	_line = Line.new(self)
	add_child(_line)
	_line.string_up.call_deferred()
	state_machine.state_changed.connect(_on_state_changed)
	_seen_from = global_transform
	if lock_cage != null:
		_met = false
		rounds = Rounds.new(self)
		rotation.y = rounds.first_yaw()
		look.call_spirits.call_deferred()

func keep_off_bodies(of: Node) -> void:
	for decal: Decal in of.find_children("*", "Decal", true, false):
		decal.cull_mask &= ~BODY_LAYER

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var chasing := state_machine.current_state.name == &"Chase"
	_watch_hiding(delta)
	_far_for = _far_for + delta if chasing and distance_to_player() >= FAR_FROM else 0.0
	if phase == 3 and state_machine.current_state.name == &"Charge" and hitbox.monitoring:
		_burn_behind()
	if waits_for_scene():
		apply_gravity(delta)
		stop_moving()
		move_and_slide()
	if not keeps_rounds():
		for cage: Cage in cages:
			if not cage.down:
				cage.shove(global_position, CAGE_BUMP)
	if _met or not is_alive():
		return
	sight.block_flights(waits_for_scene() or _in_scene)
	_choose_shot()
	if chasing and is_introduced():
		_meet()
		state_machine.current_state.enter(null)

func _process(delta: float) -> void:
	super._process(delta)
	_lift_club(delta)
	_scrape_pillars()
	var seconds := cage_attack_time()
	var spin := TAU * 2.0 * smoothstep(0.7, 2.2, seconds) if seconds >= 0.0 and attack_anim == &"whirl" else 0.0
	_model.transform = Transform3D(Basis(Vector3.UP, spin), Vector3.ZERO) * _model_rest
	if attack_anim == &"cast" and seconds >= current_attack.hit_end and _cage_time >= 0.0 and _cage_time < current_attack.hit_end:
		play_sound(crash_sound)
	_cage_time = seconds
	_hear_hooves()

func _lift_club(delta: float) -> void:
	var runs := state_machine.current_state.name in [&"Charge", &"Chase"]
	var near := runs and pillars.any(func(pillar: Pillar) -> bool:
		var off := to_local(pillar.global_position)
		return not pillar.broken and off.x > 0.0 and off.x < CLUB_BESIDE and off.z < 0.8 and off.z > -CLUB_AHEAD)
	_club_up = move_toward(_club_up, 1.0 if near else 0.0, delta * CLUB_AWAY)
	if _club_up <= 0.0:
		return
	var reach := -_weapon.global_basis.z.normalized()
	_weapon.global_basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(reach, Vector3.UP), smoothstep(0.0, 1.0, _club_up))) * _weapon.global_basis

func _hear_hooves() -> void:
	var clip: StringName = anim_player.current_animation
	var was := _gait_at
	var known := clip == _gait
	_gait = clip
	if not GAITS.has(clip):
		return
	_gait_at = anim_player.current_animation_position / anim_player.current_animation_length
	if not known:
		return
	var back := anim_player.get_playing_speed() < 0.0
	var from := _gait_at if back else was
	var gone := fposmod((was if back else _gait_at) - from, 1.0)
	for foot: float in [0.0, 0.5]:
		var till := fposmod(foot + HOOF_DOWN - from, 1.0)
		if till > 0.0 and till <= gone and gone < 0.5:
			_put_hoof_down(GAITS[clip])

func _put_hoof_down(loudness: float) -> void:
	play_soft(hoof_sounds.pick_random(), loudness)
	play_soft(thump_sound, loudness - 9.0)

func waits_for_scene() -> bool:
	return keeps_rounds() and state_machine.process_mode == Node.PROCESS_MODE_DISABLED

func keeps_rounds() -> bool:
	return rounds != null and not _met and not _in_scene and is_alive()

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	if keeps_rounds():
		return
	if is_instance_valid(flail) and flail.held and anim in DRAGGED:
		anim += "_drag"
		blend = maxf(blend, 0.25)
	if anim == &"stun" and _rammed:
		_rammed = false
		super.play_anim(&"crash", 0.05)
		anim_player.queue(&"stun")
		return
	super.play_anim(anim, blend, speed)

func stun_for(seconds: float) -> void:
	var ran := state_machine.current_state.name == &"Charge"
	_rammed = ran
	super.stun_for(PILLAR_STUN if _hit_pillar else seconds)
	_hit_pillar = false
	if ran:
		velocity = global_basis.z * RECOIL

func play_own(anim: StringName, blend: float, speed: float) -> void:
	super.play_anim(anim, blend, speed)

func play_soft(sound: AudioStream, loudness: float) -> void:
	if sound != null:
		Spot.play_at(get_parent(), sound, global_position + Vector3.UP * 1.5, 45.0, loudness)

func snort() -> void:
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(&"mixamorig_Head"))
	var breath := SlashStyle.new()
	breath.sparks = 0
	breath.dust = 5
	breath.flash_size = 0.0
	ImpactEffect.spawn(get_parent(), head * MUZZLE, -global_basis.z, breath, 0.3).process_mode = Node.PROCESS_MODE_ALWAYS

func _meet() -> void:
	_met = true
	if rounds != null:
		rounds.halt()
	for cage in cages:
		look.hide_spirit(cage, true)
	for onibi in blue_flames:
		look.darken(onibi)

func _find_grip() -> Transform3D:
	var joint := func(finger: String) -> Vector3: return _skeleton.get_bone_rest(_skeleton.find_bone("mixamorig_LeftHand" + finger)).origin
	var along: Vector3 = joint.call("Middle1").normalized()
	var across: Vector3 = joint.call("Index1") - joint.call("Pinky1")
	across = (across - along * across.dot(along)).normalized()
	var inward := along.cross(across)
	return Transform3D(Basis(along, across, inward), along * GRIP_ALONG + inward * GRIP_DEPTH)

func left_grip() -> Transform3D:
	return (_skeleton.global_transform * _life.bend * _skeleton.get_bone_global_pose(_hand) * _grip).orthonormalized()

func left_palm() -> Vector3:
	return left_grip().origin

func bodies_to_skip() -> Array[RID]:
	var skip := _self_and_player()
	for pillar: Pillar in pillars:
		skip.append(pillar.get_rid())
	return skip

func cage_attack_time() -> float:
	var state := state_machine.current_state
	if state == null or state.name != &"Attack" or attack_anim not in CAGE_ATTACKS:
		return -1.0
	return float(state.get(&"_elapsed")) * current_pace

func _is_striking() -> bool:
	return super._is_striking() and (state_machine.current_state.name == &"Charge" or attack_anim in CLUB_ATTACKS)

func wants_combo(done: int) -> bool:
	return attack_anim not in CAGE_ATTACKS and super.wants_combo(done)

func may_break_off(elapsed: float) -> bool:
	var seconds := cage_attack_time()
	match attack_anim if seconds >= 0.0 else &"":
		&"whirl":
			return seconds < 0.7 or seconds > 2.2 or absf(seconds - 1.45) < 0.03
		&"cast", &"heave":
			return seconds < 0.9 or seconds > 1.95
	return super(elapsed)

func wants_shift() -> bool:
	return (phase == 1 and stats.current_health <= phase_two_health) or (phase == 2 and stats.current_health <= phase_three_health)

func enter_phase(number: int) -> void:
	phase = number
	attacks = [_first_attacks, second_attacks, third_attacks][phase - 1]
	cut_off_attack = second_cut_off if phase == 2 else _first_cut_off
	far_cut_off_attack = second_far_cut_off if phase == 2 else _first_far_cut_off
	charge_min_range = wild_charge_range if phase == 3 else _calm_charge_range
	charge_recovery = wild_recovery if phase == 3 else _calm_recovery
	combo_chance = wild_combo if phase == 3 else _calm_combo
	charge_overshoot = wild_overshoot if phase == 3 else _calm_overshoot
	space_distance = wild_distance if phase >= 2 else _calm_distance
	_last_attack = null
	_charges = 0
	if phase == 3:
		_charge_wait = 0.0

func stopping_pillar(point: Vector3) -> Pillar:
	if (phase == 3 and state_machine.current_state.name == &"Charge") or _quakes():
		return null
	return pillar_between(point)

func pillar_between(point: Vector3) -> Pillar:
	for pillar: Pillar in pillars:
		if not pillar.broken and sight.off_way(global_position, point, pillar.global_position) < SHADOW:
			return pillar
	return null

func _hero_behind() -> Pillar:
	var hero := get_player()
	return pillar_between(hero.global_position) if hero != null else null

func _quakes() -> bool:
	return current_attack in [QUAKE, CAGE_QUAKE] and state_machine.current_state.name == &"Attack"

## Waiting behind a pillar only helps for a moment, then he makes the ground round it burst
func _watch_hiding(delta: float) -> void:
	_round_left -= delta
	var hides := is_fighting() and not _quakes() and distance_to_player() < HIDES_NEAR and state_machine.current_state.name in [&"Chase", &"Attack"] and _hero_behind() != null
	_hidden_for = minf(_hidden_for + delta, PATIENCE * 2.0) if hides else maxf(_hidden_for - delta * FORGETS, 0.0)

func _wants_quake() -> Pillar:
	var pillar := _hero_behind() if _hidden_for >= PATIENCE else null
	return pillar if pillar != null and horizontal_distance_between(pillar.global_position, get_player().global_position) < QUAKE_HIDES else null

func needs_room_to_pound() -> bool:
	var pillar := _wants_quake()
	return pillar != null and horizontal_distance_to(pillar.global_position) < QUAKE_NEAR

func ignores_blows() -> bool:
	return super.ignores_blows() or (is_fighting() and _hero_behind() != null)

func _on_hit_ignored() -> void:
	var pillar := _hero_behind()
	if is_changing() or pillar == null:
		super._on_hit_ignored()
		return
	_clonk()
	blow_refused.emit()
	strike_stone(pillar, get_player().global_position, 0.4)

func strike_stone(pillar: Node3D, from: Vector3, weight: float) -> void:
	var out := ((from - pillar.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	_knock_stone(pillar.global_position + out * PILLAR_WIDE + Vector3.UP * lerpf(0.9, 1.3, weight), weight)

## The pillar took the throw, so whatever stands beyond it is safe
func cage_stopped() -> void:
	blow_stopped = not _quakes()
	hitbox.deactivate()
	marker.hide_marker()

func cage_knocks(at: Vector3, _out: Vector3, weight: float) -> void:
	_knock_stone(at, weight)
	play_soft(crash_sound, -9.0 + 7.0 * weight)

func _knock_stone(at: Vector3, weight: float) -> void:
	_strike_sparks(at, int(6.0 + 14.0 * weight), 0.5 + 0.6 * weight)
	dust(get_parent(), at, 0.35, 0.0, 0.4 + 0.5 * weight)
	play_soft(thump_sound, -6.0 + 6.0 * weight)
	_kick(1.6 * weight)

func _scrape_pillars() -> void:
	if not hitbox.monitoring or attack_anim not in CLUB_ATTACKS or state_machine.current_state.name != &"Attack":
		_stone_struck = false
		return
	if _stone_struck:
		return
	var grip := _weapon.global_position
	var tip := grip - _weapon.global_basis.z
	for pillar: Pillar in pillars:
		if not pillar.broken and sight.off_way(grip, tip, pillar.global_position) < PILLAR_WIDE + 0.08:
			_stone_struck = true
			strike_stone(pillar, tip if horizontal_distance_between(tip, pillar.global_position) > 0.1 else grip, 0.8)
			return

func wants_cut_off() -> bool:
	return super.wants_cut_off() and _hero_behind() == null

func available_attacks() -> Array[BossAttack]:
	var quaked := _wants_quake()
	if quaked != null:
		var gap := horizontal_distance_to(quaked.global_position)
		var quake := CAGE_QUAKE if phase == 2 else QUAKE
		var only: Array[BossAttack] = []
		if gap >= QUAKE_NEAR and gap <= QUAKE_FAR and _player_angle() <= AIM_ANGLE:
			quake.center_ahead = gap
			only.append(quake)
		return only
	var ready := super.available_attacks().filter(_is_its_turn)
	var fresh := ready.filter(func(attack: BossAttack) -> bool: return attack != _barred and (_barred == null or _spans(attack, distance_to_player())))
	return fresh if not fresh.is_empty() else ready

func _is_its_turn(attack: BossAttack) -> bool:
	if attack.anim == &"whirl":
		return attack != _last_attack and _whirl_room() >= WHIRL_LEAST
	if not attack.from_chase:
		return phase < 3 or attack.anim != &"attackScratch" or attack != _last_attack
	if attack.anim == &"cast" and not _throw_is_free():
		return false
	if phase == 3 and can_charge():
		return false
	var near := attack.anim == &"heave" and distance_to_player() <= attack_range
	return attack.anim not in CAGE_ATTACKS or near or _far_for >= FAR_WAIT

func choose_melee_attack() -> void:
	_barred = _last_attack
	super.choose_melee_attack()
	_barred = null

func _whirl_room() -> float:
	var room := WHIRL_LONG
	for pillar: Pillar in pillars:
		if not pillar.broken:
			room = minf(room, horizontal_distance_to(pillar.global_position) - Flail.PILLAR_ROOM)
	return room

func _throw_is_free() -> bool:
	var from := global_transform * Vector3(-1.4, 0.0, -1.0)
	return pillars.all(func(pillar: Pillar) -> bool: return pillar.broken or sight.off_way(from, get_player().global_position, pillar.global_position) > Flail.PILLAR_ROOM)

func is_smashing() -> bool:
	return state_machine.current_state.name == &"Attack" and attack_anim == &"attackUpperpunch"

func _can_aim(attack: BossAttack) -> bool:
	if _hero_behind() != null:
		return false
	if attack.anim == &"kick":
		return _is_behind()
	return super._can_aim(attack) and (attack.from_chase or distance_to_player() <= attack.max_distance + attack.lunge)

func _will_land(attack: BossAttack) -> bool:
	match attack.anim:
		&"kick":
			return _is_behind()
		&"heave":
			return true
	if attack == QUAKE:
		return true
	return super._will_land(attack)

func _spans(attack: BossAttack, distance: float) -> bool:
	return distance <= attack.max_distance if attack.anim == &"heave" else super._spans(attack, distance)

func _is_behind() -> bool:
	return _player_angle() >= KICK_ANGLE and distance_to_player() <= 2.3

func use_attack(attack: BossAttack) -> void:
	blow_stopped = false
	if attack in [QUAKE, CAGE_QUAKE]:
		_hidden_for = 0.0
		pound_ahead = attack.center_ahead - CAGE_BESIDE
	elif attack.anim == &"heave":
		var gap := horizontal_distance_to(player_in(attack.hit_start / (attack.speed * attack_rate()) * 0.6))
		attack.center_ahead = clampf(gap, attack.min_distance, attack.max_distance)
		pound_ahead = attack.center_ahead
	elif attack.anim == &"whirl":
		whirl_reach = maxf(_whirl_room(), WHIRL_LEAST)
		attack.radius = whirl_reach + WHIRL_EDGE
		_shapes.erase(attack)
	super.use_attack(attack)
	if phase == 3 and attack.anim == &"attackUpperpunch" and attack != QUAKE:
		_fire_line = FireLine.aim(self, attack_hit_start)

func start_charge_cooldown() -> void:
	super.start_charge_cooldown()
	_charges += 1
	if phase == 3 and _charges < charges_in_a_row:
		_charge_wait = NEXT_CHARGE
	else:
		_charges = 0

func space_wait() -> float:
	if phase == 2 and randf() < 0.6:
		return CAGE_ROOM
	return BACK_OFF if phase == 3 and _charge_wait <= 0.5 else super.space_wait()

func charge_clear_travel(direction: Vector3) -> float:
	var standing := pillars.filter(func(pillar: Node3D) -> bool: return phase == 3 and not (pillar as Pillar).broken)
	for pillar: Pillar in standing:
		pillar.collision_layer = 0
	var travel := super.charge_clear_travel(direction)
	for pillar: Pillar in standing:
		pillar.collision_layer = 1
	return travel

func charge_hit_wall() -> bool:
	for i in get_slide_collision_count():
		var pillar := get_slide_collision(i).get_collider() as Pillar
		if pillar != null and phase == 3:
			_ram(pillar, get_slide_collision(i).get_position())
			return true
	if phase == 3:
		for pillar: Pillar in pillars:
			if _touches(pillar):
				_ram(pillar, pillar.global_position + (global_position - pillar.global_position).normalized() * PILLAR_WIDE + Vector3.UP * 1.2)
				return true
	return super.charge_hit_wall()

func _touches(pillar: Pillar) -> bool:
	if pillar.broken or horizontal_distance_to(pillar.global_position) > 3.0:
		return false
	var hangs := _skeleton.global_transform
	for bone in TOUCHES:
		if horizontal_distance_between(hangs * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin, pillar.global_position) < PILLAR_WIDE + TOUCHES[bone]:
			return true
	return false

func _ram(pillar: Pillar, at: Vector3) -> void:
	_hit_pillar = true
	pillar.shatter(-global_basis.z * 2.4)
	play_sound(smash_sound)
	_strike_sparks(at + Vector3.UP * 0.4, 26, 1.8)
	_kick(5.0)

func move_toward_point(point: Vector3, speed: float) -> void:
	super.move_toward_point(way_round(point), speed)

func way_round(point: Vector3) -> Vector3:
	var way := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	var far := way.length()
	if far < 0.1:
		return point
	way /= far
	for post: Node3D in pillars + cages:
		if post is Cage and horizontal_distance_between(post.global_position, point) < PILLAR_ROOM + 0.4:
			continue
		var off := (post.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		var along := off.dot(way)
		var beside := way.cross(off).y
		if (post.down if post is Cage else post.broken) or along < 0.0 or along > minf(PILLAR_VIEW, far) or absf(beside) >= PILLAR_ROOM:
			continue
		if post != _round_post or _round_left <= 0.0:
			_round_post = post
			_round_side = -PI / 2.0 if beside >= 0.0 else PI / 2.0
		_round_left = SAME_WAY
		var side := way.rotated(Vector3.UP, _round_side)
		return post.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * global_position.y + side * (PILLAR_ROOM + 0.1)
	return point

static func horizontal_distance_between(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _on_state_changed(from: State, _to: State) -> void:
	if from.name == &"Charge" and is_instance_valid(_trail):
		_trail.stop_growing()
	_trail = null

func _burn_behind() -> void:
	var charge := state_machine.current_state
	var start: Vector3 = charge.get(&"_start")
	if not is_instance_valid(_trail):
		if horizontal_distance_to(start) < Burn.BEHIND:
			return
		_burns = _burns.filter(is_instance_valid)
		_trail = Burn.trail(self, start, charge.get(&"_direction"))
		_burns.append(_trail)
		_burnt = _burnt.filter(is_instance_valid)
		_burnt.append(_trail.lane)
	_trail.follow(global_position)

func threatens(point: Vector3, slack: float) -> bool:
	for burn in _burns:
		if is_instance_valid(burn) and (burn as Burn).holds(point, slack):
			return true
	for drop in _drops:
		if is_instance_valid(drop) and ((point - drop.global_position) * Vector3(1.0, 0.0, 1.0)).length() < DROP_RADIUS + slack:
			return true
	return false

func on_strike(attack: BossAttack) -> void:
	if is_instance_valid(_fire_line):
		var burn := _fire_line.light()
		_fire_line = null
		if burn != null:
			_burns = _burns.filter(is_instance_valid)
			_burns.append(burn)
			_burnt = _burnt.filter(is_instance_valid)
			_burnt.append(burn.lane)
			play_soft(ignite_sound, -3.0)
	if blow_stopped or attack.area != BossAttack.Area.CIRCLE or is_zero_approx(attack.center_ahead):
		return
	var pound := attack.anim == &"heave"
	if pound:
		play_sound(crash_sound)
		play_soft(thump_sound, 2.0)
		_kick(4.0)
	var spot := global_position - global_basis.z * attack.center_ahead
	if attack in [QUAKE, CAGE_QUAKE]:
		_burst_round(spot, attack.radius)
		return
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * GROUND_REACH, spot + Vector3.DOWN * GROUND_REACH, collision_mask, _self_and_player())
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	if ground.is_empty():
		return
	dust(get_parent(), ground.position, attack.radius * 0.7, 0.0, 2.0 if pound else 1.3)
	if pound:
		_strike_sparks(ground.position + Vector3.UP * 0.15, 30, 1.6)
	BrokenGround.spawn(get_parent(), ground.position, ground.normal, attack.radius * (1.1 if pound else 1.0), &"cave", _self_and_player(), [global_position, player_in(0.0)])

func _burst_round(spot: Vector3, radius: float) -> void:
	_kick(4.5)
	play_soft(smash_sound, -2.0)
	play_soft(thump_sound, 2.0)
	dust(get_parent(), spot, radius * 0.95, radius * 0.45, 1.5)
	BrokenGround.spawn(get_parent(), spot, Vector3.UP, radius, &"cave", bodies_to_skip(), [global_position, player_in(0.0)])

static func dust(parent: Node, at: Vector3, radius: float, inner: float, strength: float) -> GroundBurst:
	return GroundBurst.spawn(parent, at, radius, inner, strength).to_stone(DUST_TINT, STONE_COLOR)

func nearest_cage() -> Node3D:
	var best: Node3D = null
	for cage in cages:
		if not (cage as Cage).down and (best == null or horizontal_distance_to(cage.global_position) < horizontal_distance_to(best.global_position)):
			best = cage
	return best

func grip_cage(struck: Node3D) -> void:
	play_sound(chain_sound)
	_kick(0.6)
	var ring := global_position + global_basis * Vector3(-0.28, 2.95, -1.28)
	var turned := global_basis
	var roof := ring + Vector3.UP * 4.0
	if struck != null:
		ring = struck.global_position
		roof = (struck as Cage).roof()
		turned = (struck as Cage).model.global_basis
		(struck as Cage).take_down()
	flail = Flail.grip(self, _cage_mesh(), Transform3D(turned.orthonormalized(), ring), roof)
	if struck != null:
		flail.add_door((struck as Cage)._door)
	_hooked = struck
	var spirit := look.spirit_in(struck) if struck != null else null
	if spirit != null:
		spirit.carrier = flail._cage

func haul(lowered: float) -> void:
	_line.pull(clampf(lowered / HAULED, 0.0, 1.0))
	for cage: Cage in cages:
		cage.lift = clampf(lowered * HAUL_SHARE, -0.1, 0.45)

func creak() -> void:
	play_sound(scrape_sound)
	_kick(0.8)
	for cage: Cage in cages:
		if not cage.down:
			cage.rattle(0.07)
	if is_instance_valid(flail):
		_roof_dust(flail._roof, 0.35, 0.5)

func can_be_watched() -> bool:
	var player := get_player() as Player
	return player != null and player.is_alive() and not player.is_talking and player.camera.current

## The whole change is one scene: the hero is out of it and stands elsewhere when he gets his view back
func open_scene() -> bool:
	if not can_be_watched():
		return false
	var views := _rage_views()
	_stage = Stage.take_out(self, _stage_spot())
	var head := global_position + Vector3.UP * 1.75
	_watch = Watch.follow(self, [[0.0, views[0], RAGE_LENS], [RAGE_CREEPS, views[1], RAGE_LENS]], [[0.0, head]], LONGEST_SCENE, _stage)
	return true

func _stage_spot() -> Vector3:
	return Stage.find_spot(self, get_player() as Player, middle(), STAGE_REACH, func(spot: Vector3) -> bool:
		return cages.all(func(cage: Cage) -> bool: return cage.down or horizontal_distance_between(cage.global_position, spot) > STAGE_OFF))

func _rage_views() -> Array[Vector3]:
	var ahead := -global_basis.z
	var head := global_position + Vector3.UP * 2.2
	for side: float in RAGE_SIDES.map(func(turn: float) -> float: return -turn if is_instance_valid(flail) else turn):
		var way := ahead.rotated(Vector3.UP, side)
		var views: Array[Vector3] = [global_position + way * RAGE_FAR + Vector3.UP * 1.5, global_position + way * RAGE_CLOSE + Vector3.UP * 1.25]
		if _shows_him(views[0], head) and sight.is_room(views[1]):
			return views
	var way := (middle() - global_position).normalized() if global_position.distance_to(middle()) > 1.0 else ahead
	return [global_position + way * 3.4 + Vector3.UP * 1.5, global_position + way * 2.8 + Vector3.UP * 1.3]

func in_scene() -> bool:
	return is_instance_valid(_watch) and is_instance_valid(_stage)

## Behind a melt of the picture, so he need not be seen walking there
func jump_to(there: Vector3, yaw: float) -> void:
	var moved := Transform3D(Basis(Vector3.UP, yaw), Vector3(there.x, global_position.y, there.z))
	if is_instance_valid(flail):
		flail.carry(moved * global_transform.affine_inverse())
	global_transform = moved
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_stage.put(_stage_spot())

func place_at_cage(cage: Node3D, off: float) -> Vector3:
	var out := ((global_position - cage.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	for i in 13:
		var spot := cage.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * global_position.y + out.rotated(Vector3.UP, TAU / 12.0 * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0)) * off
		if sight.stands_free(spot):
			return spot
	return global_position

func stamp(strength: float) -> void:
	play_soft(thump_sound, 2.0 + 2.0 * strength)
	play_soft(smash_sound, -9.0 + 6.0 * strength)
	_kick(3.0 * strength)
	dust(get_parent(), global_transform * Vector3(0.0, 0.0, -0.4), 0.9 * strength, 0.2, 1.0)
	BrokenGround.spawn(get_parent(), global_transform * Vector3(0.55, 0.0, -1.35), Vector3.UP, 0.75 * strength, &"cave", _self_and_player(), [global_position])
	for cage: Cage in cages:
		if not cage.down:
			cage.rattle(0.05 * strength)

func tear_at_chain() -> void:
	play_sound(chain_sound)
	play_soft(crash_sound, -6.0)
	stamp(0.7)

func watch_wreck(cage: Node3D) -> float:
	var hanging := _along_the_chain(cage).filter(func(other: Cage) -> bool: return other != cage)
	var tear := GRIPS_FOR + TEAR_AFTER
	var ring := cage.global_position
	var keys: Array[Array] = [[0.0, ring + Vector3.DOWN * 0.7], [GRIPS_FOR, ring + Vector3.DOWN * 1.0], [tear, ring + Vector3.DOWN * 1.0], [tear + 0.3, (cage as Cage).roof() + Vector3.DOWN * 0.6]]
	var lands := tear + 0.6
	for i in hanging.size():
		lands = tear + DROP_WARN + DROP_RIPPLE * i
		keys.append([lands - 0.55, hanging[i].global_position])
		keys.append([lands - Cage.FALL, hanging[i].global_position])
		keys.append([lands + 0.08, hanging[i].global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * (global_position.y + 0.9)])
		keys.append([lands + 0.35, keys[-1][1]])
	var seconds := lands + WATCH_END
	_watch.show_next([[0.0, _watch_from(hanging, ring), WATCH_LENS]], keys, seconds)
	return maxf(lands + 0.35 - tear, 0.0)

func _watch_from(hanging: Array, him_and: Vector3) -> Vector3:
	var most := -INF
	var best := middle() + Vector3.UP * EYE_HIGH
	for i in 37:
		var spot := middle() + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * (2.4 * ceilf(i / 12.0)) + Vector3.UP * EYE_HIGH
		if not sight.is_room(spot) or horizontal_distance_to(spot) < WATCH_ROOM:
			continue
		var free := -0.1 * ceilf(i / 12.0) - 0.12 * horizontal_distance_to(spot)
		free += 2.0 if sight.sees(spot, him_and, self) else 0.0
		free += 2.5 * absf(((spot - him_and) * Vector3(1.0, 0.0, 1.0)).normalized().dot(global_basis.x))
		for cage: Cage in hanging:
			var low := cage.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * (global_position.y + 0.9)
			free += (2.0 if sight.sees(spot, cage.center(), cage) else 0.0) + (1.0 if sight.sees(spot, low, cage) else 0.0)
			free -= 2.0 if horizontal_distance_between(spot, cage.global_position) < WATCH_ROOM else 0.0
		if free > most:
			most = free
			best = spot
	return best

func watch_fury() -> void:
	if not in_scene():
		return
	var toward := ((_hero_goes_to() - global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	var smashed := Vector3.FORWARD.rotated(Vector3.UP, _smash_yaw)
	var away := -signf(toward.cross(smashed).y)
	var head := global_position + Vector3.UP * 2.1
	var crash := global_position + smashed * SMASH_AHEAD + Vector3.UP * 0.8
	var seconds := FURY_TILL - FURY_FROM
	var from := SMASHES_AT + FURY_LATE - FURY_FROM
	for with_crash: bool in [true, false]:
		for off in FURY_OFFS:
			for side in FURY_SIDES:
				var way := toward.rotated(Vector3.UP, side * away)
				var far := global_position + way * off + Vector3.UP * 1.5
				var near := global_position + way * FURY_NEAR + Vector3.UP * 1.1
				if not sight.is_room(far) or not sight.sees(far, head, self) or (with_crash and not sight.sees(far, crash, self)):
					continue
				_watch.show_next([[0.0, far, WATCH_LENS], [from, far, WATCH_LENS], [from + 1.2, near, FURY_LENS]], [[0.0, head], [from, head], [from + 1.2, global_position + Vector3.UP * 1.8]], seconds)
				return
	_watch.show_next([[0.0, middle() + Vector3.UP * EYE_HIGH, WATCH_LENS]], [[0.0, head]], seconds)

func _along_the_chain(torn: Node3D) -> Array:
	var from := cages.find(torn)
	var hanging := cages.filter(func(cage: Cage) -> bool: return not cage.down)
	hanging.sort_custom(func(a: Cage, b: Cage) -> bool: return absi(cages.find(a) - from) < absi(cages.find(b) - from))
	return hanging

func loosen_cages() -> void:
	var hanging := _along_the_chain(_hooked)
	for i in hanging.size():
		_drop(hanging[i], DROP_RIPPLE * i)

func tear_cage() -> void:
	play_sound(crash_sound)
	_kick(2.5)
	if is_instance_valid(flail):
		_roof_dust(flail._roof, 0.6, 1.4)
		flail.tear()
	if is_instance_valid(_hooked):
		_line.tear(_hooked)

func cage_landed(at: Vector3, strength: float) -> void:
	dust(get_parent(), at, 0.3 + 0.35 * strength, 0.0, 0.6 + strength)
	_strike_sparks(at + Vector3.UP * 0.12, int(8 + 14 * strength), 0.5 + 0.7 * strength)
	play_soft(crash_sound, -8.0 + 8.0 * strength)
	_kick(2.5 * strength)
	if is_instance_valid(_hooked):
		look.free_spirit(_hooked)
		_hooked = null

func _strike_sparks(at: Vector3, count: int, weight: float) -> void:
	var style := SlashStyle.new()
	style.spark_color = SPARKS
	style.sparks = count
	style.flash_size = 0.35 * weight
	ImpactEffect.spawn(get_parent(), at, Vector3.UP, style, weight)

func _cage_mesh() -> Mesh:
	var model := CAGE_MODEL.instantiate()
	var mesh := (model.find_child("cage", true, false) as MeshInstance3D).mesh
	model.free()
	return mesh

func _mark_spot(at: Vector3, warn: float) -> Node3D:
	var spot := Node3D.new()
	get_parent().add_child(spot)
	spot.global_position = Vector3(at.x, global_position.y, at.z)
	var mark := DangerMarker.new()
	spot.add_child(mark)
	keep_off_bodies(mark)
	mark.show_circle(0.0, DROP_RADIUS, warn, warn + 0.15, true, true)
	_drops.append(spot)
	return spot

func _drop(cage: Cage, late: float) -> void:
	var spot := _mark_spot(cage.global_position, DROP_WARN + late)
	var tween := spot.create_tween()
	tween.tween_interval(DROP_WARN + late - Cage.FALL - JERK)
	tween.tween_callback(_jerk.bind(cage))
	tween.tween_interval(JERK)
	tween.tween_callback(_let_fall.bind(cage, spot.global_position.y))
	tween.tween_interval(Cage.FALL * CRUSH_AT)
	tween.tween_callback(func() -> void: _hurt_under(spot.global_position))
	tween.tween_interval(Cage.FALL * (1.0 - CRUSH_AT))
	tween.tween_callback(_land_drop.bind(spot, cage))
	tween.tween_interval(0.4)
	tween.tween_callback(spot.queue_free)

func _jerk(cage: Cage) -> void:
	cage.rattle(0.16)
	Spot.play_at(get_parent(), chain_sound, cage.roof())
	_roof_dust(cage.roof(), 0.35, 0.6)

func _let_fall(cage: Cage, ground: float) -> void:
	_line.tear(cage)
	Spot.play_at(get_parent(), snap_sound, cage.roof())
	_strike_sparks(cage.roof() + Vector3.DOWN * 0.3, 16, 1.0)
	_roof_dust(cage.roof(), 0.6, 1.4)
	cage.fall(ground)

func _land_drop(spot: Node3D, cage: Cage) -> void:
	_drops.erase(spot)
	play_sound(crash_sound)
	dust(get_parent(), spot.global_position, 0.7, 0.0, 1.5)
	_strike_sparks(spot.global_position + Vector3.UP * 0.12, 18, 1.0)
	_kick(1.5)
	look.free_spirit(cage)

func _hurt_under(at: Vector3) -> void:
	var player := get_player() as Player
	if player == null or not player.is_alive() or player_calms_enemies():
		return
	var off := player.global_position - at
	if Vector2(off.x, off.z).length() <= DROP_RADIUS and absf(off.y) < 2.0:
		player.hurtbox.take_hit(DROP_DAMAGE, at, true)
		_push_hero(at, CRUSH_PUSH)

func _push_hero(from: Vector3, speed: float) -> void:
	var player := get_player() as Player
	if not player.is_alive() or player.state_machine.current_state.name != &"Hurt":
		return
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	var away := (player.global_position - from) * Vector3(1.0, 0.0, 1.0)
	if away.length() < 0.05:
		away = global_position.direction_to(player.global_position) * Vector3(1.0, 0.0, 1.0)
	player.velocity += away.normalized() * speed

## Stamps, and the hero is thrown clear of everything that swings while he changes
func clear_hero(there: Vector3) -> void:
	_shoved_to = Vector3.INF
	var player := get_player() as Player
	if player == null or not player.is_alive():
		return
	var at := player.global_position
	if sight.off_way(global_position, there, at) >= FREE_ROOM:
		return
	_shoved_to = sight.clear_spot(at, global_position, there, FREE_ROOM + 0.05)
	play_soft(thump_sound, 3.0)
	_kick(2.0)
	dust(get_parent(), global_position, 1.5, 0.7, 0.9)
	if player.is_talking:
		return
	player.hurtbox.last_hit_from = global_position
	player.play_hurt()
	player.state_machine.change_state(&"Hurt")
	player.velocity.x = 0.0
	player.velocity.z = 0.0

func keep_hero_clear(delta: float) -> void:
	var player := get_player() as Player
	if player == null or not player.is_alive():
		return
	var way := (_shoved_to - player.global_position) * Vector3(1.0, 0.0, 1.0)
	if _shoved_to != Vector3.INF and way.length() > 0.05:
		if player.move_and_collide(way.limit_length(clampf(way.length() * SHOVE_EASE, SHOVE_SLOW, SHOVE_FAST) * delta)) == null:
			return
	_shoved_to = Vector3.INF
	var off := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	if off.length() < FREE_ROOM and off.length() > 0.01:
		player.move_and_collide(off.normalized() * minf(FREE_ROOM - off.length(), HOLD_OFF * delta))

func _hero_goes_to() -> Vector3:
	return _shoved_to if _shoved_to != Vector3.INF else player_in(0.0)

func take_cage() -> void:
	play_sound(chain_sound)
	if is_instance_valid(flail):
		flail.take()

func lift_cage() -> void:
	play_sound(scrape_sound)
	dust(get_parent(), flail.at + Vector3.DOWN * 0.5, 0.5, 0.0, 0.6)

func swing_cage() -> void:
	if is_instance_valid(flail):
		flail.wind_up()

func fling_cage() -> void:
	play_sound(throw_sound)
	if is_instance_valid(flail):
		flail.fling()

func has_round_room() -> bool:
	return pillars.all(func(pillar: Pillar) -> bool: return pillar.broken or horizontal_distance_to(pillar.global_position) > ROUND_ROOM)

func middle() -> Vector3:
	return barrier.global_position if is_instance_valid(barrier) else _spawn.origin

func aim_smash() -> void:
	var toward := _hero_goes_to() - global_position
	var yaw := atan2(-toward.x, -toward.z)
	_smash_yaw = yaw + deg_to_rad(SMASH_ASIDE[0])
	for aside in SMASH_ASIDE:
		for side: float in [1.0, -1.0]:
			var turned := yaw + deg_to_rad(aside) * side
			if room_ahead(Vector3.FORWARD.rotated(Vector3.UP, turned), SMASH_AHEAD + SMASH_ROOM) >= SMASH_AHEAD + SMASH_ROOM - 0.05:
				_smash_yaw = turned
				return

func turn_to_smash(delta: float) -> void:
	rotation.y = rotate_toward(rotation.y, _smash_yaw, deg_to_rad(160.0) * delta)

func warn_smash() -> void:
	if is_instance_valid(_watch):
		return
	_mark_spot(global_position + Vector3.FORWARD.rotated(Vector3.UP, _smash_yaw) * SMASH_AHEAD, SMASH_WARN)

func whoosh() -> void:
	play_soft(throw_sound, -4.0)
	play_soft(strike_sound, 0.0)

func smash_cage() -> void:
	if is_instance_valid(flail):
		flail.smash()
	flail = null
	var at := global_position - global_basis.z * SMASH_AHEAD
	for spot in _drops:
		at = spot.global_position
		spot.queue_free()
	_drops.clear()
	play_sound(crash_sound)
	play_sound(smash_sound)
	play_soft(thump_sound, 3.0)
	_kick(7.0)
	dust(get_parent(), at, 1.3, 0.0, 1.5)
	dust(get_parent(), at, 3.2, 2.4, 0.6)
	_strike_sparks(at + Vector3.UP * 0.3, 54, 2.6)
	BrokenGround.spawn(get_parent(), at, Vector3.UP, 2.0, &"cave", _self_and_player(), [global_position, player_in(0.0)])
	_hurt_under(at)

func kindle() -> void:
	look.kindle(KINDLE_TIME)
	play_soft(ignite_sound, -12.0)

func ignite() -> void:
	look.set_horns_alight()
	play_sound(ignite_sound)
	play_soft(smash_sound, -4.0)
	_kick(5.0)
	dust(get_parent(), global_position, 1.6, 0.8, 0.9)
	dust(get_parent(), global_position, 3.4, 2.6, 0.6)

func scrape() -> void:
	play_sound(scrape_sound)
	dust(get_parent(), global_transform * Vector3(0.4, 0.0, 0.5), 0.35, 0.0, 0.9)

func _kick(degrees: float) -> void:
	if is_instance_valid(_watch):
		_watch.shake(degrees * 0.04)
	var player := get_player() as Player
	if player != null and horizontal_distance_to(player.global_position) < 12.0:
		player._kick_camera(Vector3.DOWN, degrees)

func reset_fight() -> void:
	super.reset_fight()
	if not is_alive():
		return
	_clear_fight()
	_clear_burnt()
	look.put_out(0.0)
	enter_phase(1)
	hurtbox.ignores_hits = false
	_far_for = 0.0
	_line.mend()
	for cage in cages:
		(cage as Cage).mend()
	for pillar in pillars:
		(pillar as Pillar).mend()
	if lock_cage != null:
		_lock_again()

func _lock_again() -> void:
	_met = false
	rounds.start_over()
	rotation.y = rounds.first_yaw()
	look.call_spirits()
	look.relight()
	for cage in cages:
		look.hide_spirit(cage, false)

func _clear_fight() -> void:
	if is_instance_valid(flail):
		flail.queue_free()
	flail = null
	if is_instance_valid(_watch):
		_watch.end()
	if is_instance_valid(_stage):
		_stage.bring_back()
	_stage = null
	if is_instance_valid(_fire_line):
		_fire_line.queue_free()
	_fire_line = null
	_hidden_for = 0.0
	_trail = null
	_hooked = null
	_shoved_to = Vector3.INF
	for left in _burns + _drops:
		if is_instance_valid(left):
			left.queue_free()
	_burns.clear()
	_drops.clear()

func _clear_burnt() -> void:
	for lane in _burnt:
		if is_instance_valid(lane):
			lane.queue_free()
	_burnt.clear()

func _on_died() -> void:
	_meet()
	look.free_spirits()
	look.relight()
	for burn in _burns:
		if is_instance_valid(burn):
			(burn as Burn).go_out()
	_burns.clear()
	_clear_fight()
	look.put_out(3.2)
	super._on_died()

func _exit_tree() -> void:
	super._exit_tree()
	_clear_fight()
	_clear_burnt()
	look.forget_spirits()

func raises_wall() -> void:
	barrier.call(&"_raise")

func play_entrance() -> float:
	velocity = Vector3.ZERO
	_seen_from = global_transform
	_in_scene = true
	if rounds != null:
		rounds.halt()
	super.play_anim(&"entrance", 0.45)
	anim_player.queue(&"idle")
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	cutscene.finished.connect(_on_entrance_seen, CONNECT_ONE_SHOT)
	var player := get_player()
	var turn := 0.0
	if player != null:
		var gap := player.global_position - global_position
		turn = angle_difference(rotation.y, atan2(-gap.x, -gap.z))
	var aside := sight.step_clear(global_position)
	_shot = _find_shots(global_position + aside)
	_light_face()
	_scene_tween().tween_method(func(t: float) -> void: cutscene.aim(_view(t), _lens(t)), 0.0, ENTRANCE, ENTRANCE)
	_at(LOOK_AT, _gaze.set.bind(&"target", player))
	var turning := _scene_tween()
	var waited := 0.0
	for step in STEPS:
		turning.tween_interval(step[0] - waited)
		turning.tween_property(self, ^"rotation:y", turn * step[2], step[1] - step[0]).as_relative().set_trans(Tween.TRANS_SINE)
		turning.parallel().tween_property(self, ^"global_position", aside * step[2], step[1] - step[0]).as_relative().set_trans(Tween.TRANS_SINE)
		waited = step[1]
		_at(step[1], _set_hoof.bind(cutscene))
	var late := HIDE_AT
	for cage in cages:
		_at(late, _hide_spirit.bind(cage))
		late += HIDE_STEP
	for onibi in blue_flames:
		_at(late, look.darken.bind(onibi))
		late += HIDE_STEP * 0.5
	_at(SNORT_AT, snort)
	_at(SLAM_AT, _bring_club_down.bind(cutscene))
	_at(WALL_AT, _raise_ring.bind(cutscene))
	return ENTRANCE

func _light_face() -> void:
	var lamp := OmniLight3D.new()
	lamp.light_cull_mask = BODY_LAYER
	lamp.light_color = FACE_LIGHT
	lamp.light_energy = 0.0
	lamp.omni_range = 7.0
	lamp.light_specular = 0.2
	lamp.top_level = true
	add_child(lamp)
	lamp.global_position = _shot[1].origin + Vector3.UP * 1.4
	var glow := _scene_tween()
	glow.tween_property(lamp, ^"light_energy", 1.6, 0.8).set_delay(TURN_AT - 0.6)
	glow.tween_property(lamp, ^"light_energy", 0.0, 0.9).set_delay(PULLED_BACK_AT - TURN_AT - 0.2)
	glow.tween_callback(lamp.queue_free)

func _hide_spirit(cage: Node3D) -> void:
	look.hide_spirit(cage, true)
	if out_sound != null:
		Spot.play_at(get_parent(), out_sound, cage.global_position, 45.0, -8.0)

func _set_hoof(cutscene: Cutscene) -> void:
	_put_hoof_down(2.0)
	cutscene.shake(0.05, 0.25)
	_show_dust(global_position, 0.4, 0.5)

func _roof_dust(at: Vector3, radius: float, strength: float) -> void:
	_darken_dust(dust(get_parent(), at + Vector3.DOWN * 0.4, radius, 0.0, strength))

func _darken_dust(burst: GroundBurst) -> void:
	(((burst.get_child(0) as GPUParticles3D).draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = SCENE_DUST

func _show_dust(at: Vector3, radius: float, strength: float, inner: float = 0.0) -> void:
	var burst := dust(get_parent(), at, radius, inner, strength)
	burst.process_mode = Node.PROCESS_MODE_ALWAYS
	_darken_dust(burst)

func _bring_club_down(cutscene: Cutscene) -> void:
	var at := global_transform * CLUB_LANDS
	play_sound(smash_sound)
	play_soft(thump_sound, 3.0)
	cutscene.shake(0.3, 0.8)
	_show_dust(at, 0.9, 1.6)
	BrokenGround.spawn(get_parent(), at, Vector3.UP, 1.5, &"cave", _self_and_player(), [global_position]).process_mode = Node.PROCESS_MODE_ALWAYS
	for i in WAVES:
		var out := 2.2 + 2.7 * i
		_at(WAVE_STEP * (i + 1), _show_dust.bind(at, out, 0.8, out - 0.9))

func _raise_ring(cutscene: Cutscene) -> void:
	raises_wall()
	cutscene.shake(0.12, 0.6)

func _on_entrance_seen() -> void:
	_in_scene = false
	sight.block_flights(false)
	_meet()
	_gaze.target = null
	anim_player.process_mode = Node.PROCESS_MODE_INHERIT
	play_anim(&"idle", 0.25)

func _scene_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _at(seconds: float, what: Callable) -> void:
	_scene_tween().tween_callback(what).set_delay(seconds)

func _choose_shot() -> void:
	_seen_from = global_transform
	if is_instance_valid(barrier) and barrier.has_node(^"Shot"):
		(barrier.get_node(^"Shot") as Node3D).global_transform = _beside_him(0.0)

func _view(t: float) -> Transform3D:
	if t < TURN_AT:
		return _beside_him(t)
	if t < PULL_BACK_AT:
		return _shot[0].interpolate_with(_shot[1], smoothstep(TURN_AT + 0.5, STARE_AT + 0.6, t))
	return _shot[1].interpolate_with(_shot[2], smoothstep(PULL_BACK_AT, PULLED_BACK_AT, t))

func _beside_him(t: float) -> Transform3D:
	var facing := _seen_from.basis
	var here := _seen_from.origin
	var player := get_player()
	var side := 1.0 if player == null or (facing.inverse() * (player.global_position - here)).x > 0.0 else -1.0
	var head := _seen_from * HIS_HEAD
	var eye := here
	for spot: Vector3 in [Vector3(3.1, 1.5, -0.4), Vector3(-3.1, 1.5, -0.4), Vector3(3.4, 1.0, -1.6), Vector3(-3.4, 1.0, -1.6), Vector3(2.4, 1.5, 0.4), Vector3(-2.4, 1.5, 0.4)]:
		eye = _seen_from * (spot * Vector3(side, 1.0, 1.0))
		if sight.is_room(eye) and sight.sees(eye, head, self):
			break
	var way := (here - eye) * Vector3(1.0, 0.0, 1.0)
	return Transform3D(Basis.IDENTITY, eye + way.normalized() * 0.3 * t).looking_at(here + facing * Vector3(0.0, 1.9, -0.75))

## Near, nearer and far, all from one side where no cage or pillar hides his face
func _find_shots(here: Vector3) -> Array[Transform3D]:
	var hero := get_player().global_position if get_player() != null else here - _seen_from.basis.z * 8.0
	var way := ((hero - here) * Vector3(1.0, 0.0, 1.0)).normalized()
	var head := here + way * -HIS_HEAD.z + Vector3.UP * HIS_HEAD.y
	var best: Array[Transform3D] = []
	var most := -INF
	for high in SHOT_HIGHS:
		for side in SHOT_SIDES:
			var out := way.rotated(Vector3.UP, side)
			var wide := WIDE_OFFS[-1]
			for off in WIDE_OFFS:
				if _shows_him(here + out * off + Vector3.UP * (high + 0.6), head):
					wide = off
					break
			var eyes: Array[Vector3] = [here + out * TURN_OFF + Vector3.UP * high, here + out * STARE_OFF + Vector3.UP * high, here + out * wide + Vector3.UP * (high + 0.6)]
			var good := -0.3 * absf(side) + 0.2 * wide
			for eye in eyes:
				good += 5.0 if _shows_him(eye, head) else 0.0
			if good > most:
				most = good
				best.clear()
				for i in 3:
					best.append(Transform3D(Basis.IDENTITY, eyes[i]).looking_at(here + Vector3.UP * [1.6, 1.8, 1.6][i]))
	return best

func _shows_him(eye: Vector3, head: Vector3) -> bool:
	return sight.is_room(eye) and [0.0, 0.35, 1.3].all(func(low: float) -> bool: return sight.sees(eye, head + Vector3.DOWN * low, self))

func _lens(t: float) -> float:
	var own := (get_player() as Player).camera.fov
	if t < TURN_AT:
		return lerpf(own, CLOSE_LENS, smoothstep(0.0, 1.1, t))
	if t < PULL_BACK_AT:
		return lerpf(TURN_LENS, STARE_LENS, smoothstep(TURN_AT + 0.5, STARE_AT + 0.6, t))
	return lerpf(STARE_LENS, own, smoothstep(PULL_BACK_AT, ENTRANCE - 0.3, t))

func _no_walls() -> Array[RID]:
	var skip := _self_and_player()
	if is_instance_valid(barrier) and barrier._wall != null:
		skip.append(barrier._wall.get_rid())
	return skip

## His knees go and the Gate Seal flies to the hero
func make_ending() -> BossEnding:
	return Ending.new()

func fade_away() -> void:
	if _leaving:
		return
	_leaving = true
	if is_instance_valid(torches):
		torches.light_all()
	Farewell.new().begin(self)

func warm_up(warmup: Node3D) -> void:
	var flame := MeshInstance3D.new()
	var burns := ShaderMaterial.new()
	burns.shader = Flame.LOOK
	flame.mesh = QuadMesh.new()
	flame.material_override = burns
	warmup.add_child(flame)
	var farewell := Farewell.new()
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		var copy := mesh.duplicate() as MeshInstance3D
		for child in copy.get_children():
			child.free()
		copy.show()
		farewell.add_child(copy)
		farewell._make_faint(copy)
	farewell._show(0.5)
	warmup.add_child(farewell)

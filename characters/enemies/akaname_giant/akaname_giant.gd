class_name AkanameGiant
extends ArenaBoss

const QUEST := &"foul_water"
const WaterFx := preload("res://systems/combat/water_fx.gd")
const RISE_FROM := 0.0
const HANDS_FROM := 0.1
const TONGUE_OUT := 1.35
const TONGUE_IN := 2.45
const FEELS_FOR := 1.7
const RISE_SPEED := 1.3
const HANDS_OUT := 1.25
const STAND_UP := 2.7
const ROAR := 3.3
const HEAD_RISES := Vector2(2.75, 3.35)
const LOOKS_UP := deg_to_rad(17.0)
const STIRS: Array[float] = [0.06, 0.34]
const STIR_LONG := 0.24
const STIR_HIGH := 0.13
const STIR_TURN := 0.16
const PEEPS := Vector2(0.62, 1.32)
const TILTS := Vector2(4.2, 4.95)
const HEAD_TILT := 0.7
const TUB_HEIGHT := 1.6
const WALL_CLEAR := 3.0
const WALL_HALF := 1.8
const SHAKE := 0.14
const CLAW_AHEAD := 1.9
const BURST_KICK := 5.0
const LAND_KICK := 3.5
const JOLT_REACH := 9.0
const BODY_LAYER := 2
const Fx := preload("res://characters/enemies/akaname_giant/giant_fx.gd")
const Tongue := preload("res://characters/enemies/akaname_giant/giant_tongue.gd")
const Ending := preload("res://characters/enemies/akaname_giant/giant_ending.gd")
const Puddle := preload("res://characters/enemies/akaname_giant/giant_puddle.gd")
const DRIP := preload("res://assets/sfx/world/drip_1.wav")
const Pose := preload("res://characters/enemies/akaname_giant/giant_pose.gd")
const Flesh := preload("res://characters/enemies/akaname_giant/giant_flesh.gd")
const Spew := preload("res://characters/enemies/akaname_giant/giant_spew.gd")
const Life := preload("res://characters/enemies/boss/boss_life.gd")
const JOINTS := {&"back": [&"spine", &"chest"], &"head": [&"neck", &"head"]}
const LIVELY := 0.6
const Steps := preload("res://characters/enemies/boss/boss_steps.gd")
const LEGS := {&"hips": &"hips", &"back": [&"spine", &"chest"], &"legs": [&"upperleg.l", &"lowerleg.l", &"foot.l", &"upperleg.r", &"lowerleg.r", &"foot.r"], &"arms": [&"upperarm.l", &"lowerarm.l", &"hand.l", &"upperarm.r", &"lowerarm.r", &"hand.r"]}
const OPENING_WHIP := preload("res://characters/enemies/akaname_giant/giant_double_whip.tres")
const THROAT := Vector3(0.0, 0.5, -0.4)
const SLIME_REACH := 13.0
const SPOTS := 5
const SPARE := 3.2
const SQUELCH := 0.36
const HEAD_TURN := 0.55
const MOST_TURN := 1.5
const DUCK_AHEAD := 0.8
const WOOD_KNOCK := preload("res://assets/sfx/world/chest_lid.wav")
const SLAP := preload("res://assets/sfx/enemies/akaname/lick_2.wav")
const CHAIN := preload("res://assets/sfx/enemies/mezu/chain_step.tres")
const Chains := preload("res://characters/enemies/akaname_giant/tub_chains.gd")
const BOUNCE := 5.5
const STICKS := 0.045
const Ease := preload("res://characters/enemies/akaname_giant/giant_ease.gd")
const GAITS: Array[StringName] = [&"run", &"crawl", &"prowl_l", &"prowl_r"]
const EASE_MORE := 1.8
const EASE_LEAST := 0.14
const EASE_MOST := 0.4
const TOUCHES := 0.7
const TONGUE_LOW := 0.09
const FOLLOW := 1.3
const FOLLOW_PULL := 6.0
const FOLLOW_EASE := 9.0
const BOUNCE_ROOM := 1.0
const BOUNCE_DROP := 0.7
const TUB_WOOD := Color(0.62, 0.36, 0.17)

@export var crawl_feet_speed: float = 7.0
@export var crawl_speed: float = 8.0
@export var prowl_speed: float = 2.4
@export var prowl_feet_speed: float = 1.8

@export_group("Phases")
@export var phase_two_health: float = 120.0
@export var phase_three_health: float = 60.0

@export_group("Tub")
@export var break_attack: BossAttack
@export var lash_attack: GiantAttack
@export var lash_first: float = 0.0
@export var lash_cooldown: float = 9.0
@export var lash_reach: float = 26.0

@export_group("Slime")
@export_range(0.0, 1.0) var slime_slow: float = 0.3
@export var slime_life: float = 18.0
@export var spit_damage: float = 12.0
@export var spit_radius: float = 1.5

@export_group("Pounce")
@export var pounce_attack: GiantAttack
@export var pounce_first: float = 2.5
@export var pounce_cooldown: float = 10.0
@export var pounce_reach: float = 9.0

@export_group("Sound")
@export var rise_sound: AudioStream
@export var roar_sound: AudioStream
@export var warn_sound: AudioStream
@export var climb_sound: AudioStream
@export var fall_sound: AudioStream
@export var shut_sound: AudioStream
@export var spew_sound: AudioStream
@export var spit_sound: AudioStream
@export var splat_sound: AudioStream
@export var squelch_sound: AudioStream
@export var leak_sound: AudioStream
@export var clonk_sound: AudioStream

@export_group("Walls")
@export var walls: Array[Node3D] = []
@export var drop_attack: BossAttack
@export var wall_cooldown: float = 13.0
@export var climb_height: float = 1.8
@export var cling_time: float = 0.9
@export var fall_time: float = 0.55
@export var arena_reach: float = 10.2

@onready var _skin: MeshInstance3D = $Model.find_child("akaname_giant_body")
@onready var _slime: GPUParticles3D = $TongueTip/Slime
@onready var tongue: Tongue = $Model/Armature/Skeleton3D/TongueGround
@onready var pose: Pose = $Model/Armature/Skeleton3D/Pose
@onready var _model: Node3D = $Model
@onready var tub_shape: CollisionShape3D = $TubShape

var phase := 1
var broken := false
var ends_opening := false
var slime: SlimeFloor
var globs: Array[SlimeGlob] = []
var _spew: Spew
var _lash_at := 0.0
var _pounce_at := 0.0
var _slowed: StatsComponent
var _slow := StatModifier.new()
var _squelch_in := 0.0
var _risen := false
var _pieces: Array[Node] = []
var _clock := 0.0
var _wall_at := 6.0
var _ready_at: Dictionary[BossAttack, float] = {}
var _body_height := 0.0
var _life: Life
var _ease: Ease
var _chains := Chains.new()
var _puddle: Puddle

func _ready() -> void:
	add_to_group(&"warm_up")
	_pieces = $Model.find_children("tub_piece_*", "MeshInstance3D")
	_body_height = (body_shape.shape as CapsuleShape3D).height
	_fit_body(TUB_HEIGHT)
	super._ready()
	add_child(_chains)
	_life = Life.on(self, $Model/Armature/Skeleton3D, JOINTS, true, LIVELY)
	Steps.on(self, $Model/Armature/Skeleton3D, LEGS)
	_ease = Ease.new()
	_ease.boss = self
	$Model/Armature/Skeleton3D.add_child(_ease)
	$Model/Armature/Skeleton3D.move_child(_ease, 0)
	_keep_marker_off_body()
	slime = SlimeFloor.new(SLIME_REACH)
	slime.position = arena_center() * Vector3(1.0, 0.0, 1.0) + Vector3.UP * (global_position.y + SlimeFloor.LIFT)
	_lay_slime.call_deferred()
	_slow.stat_name = "move_speed"
	_slow.type = StatModifier.ModifierType.PERCENT
	_slow.value = -slime_slow
	_start_clocks()
	_leave_if_cleared.call_deferred()

func _lay_slime() -> void:
	get_parent().add_child(slime)

func _keep_marker_off_body() -> void:
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	keep_off_bodies(marker)

func keep_off_bodies(of: Node) -> void:
	for decal: Decal in of.find_children("*", "Decal", true, false):
		decal.cull_mask &= ~BODY_LAYER

func _leave_if_cleared() -> void:
	if Missions.is_done(QUEST):
		queue_free()

func _physics_process(delta: float) -> void:
	_fit_tub()
	super._physics_process(delta)
	_clock += delta
	_drag_player(delta)

func wants_shift() -> bool:
	return wants_flood() or wants_break()

func is_changing() -> bool:
	var state := state_machine.current_state
	return super.is_changing() or state.name in [&"Break", &"Flood"] or (state.name == &"Wall" and state.call(&"is_flooding")) or (state.name == &"Pounce" and state.call(&"is_opening")) or (ends_opening and state.name == &"Attack" and state.call(&"has_hits_left"))

func _clonk() -> void:
	play_sound(clonk_sound)
	WaterFx.dust(get_parent(), global_position + Vector3.UP * 1.4, 0.7)

func get_lock_on_point() -> Vector3:
	return ($Flesh as Flesh).soft_spot()

func is_covered() -> bool:
	return is_alive() and _risen and pose.inside > 0.5

func ignores_blows() -> bool:
	return super.ignores_blows() or is_in_tub()

func tongue_struck(at: Vector3) -> void:
	_bounce_player(at)
	Spot.play_at(get_parent(), SLAP, at, 45.0, 4.0)
	Fx.slop(get_parent(), at, 0.6, 16)
	if state_machine.current_state.name == &"Lash":
		state_machine.current_state.call(&"slap_tongue")

func tub_struck(at: Vector3, touched := -1.0) -> void:
	_bounce_player(at, touched)
	if is_changing():
		_on_hit_ignored()
		return
	_knock_wood(at)

func _bounce_player(at: Vector3, touched := -1.0) -> void:
	var player := get_player() as Player
	if player == null or not player.is_alive():
		return
	var away := ((player.global_position - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	player.bounce_off(away * BOUNCE if player_has_room(away) else Vector3.ZERO, touched)

func player_has_room(away: Vector3) -> bool:
	var player := get_player() as Player
	var spot := player.global_position + away * BOUNCE_ROOM
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN * BOUNCE_DROP, player.collision_mask, _self_and_player())
	return player.is_on_floor() and not get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _knock_wood(at: Vector3) -> void:
	Spot.play_at(get_parent(), WOOD_KNOCK, at, 45.0, 9.0)
	Spot.play_at(get_parent(), CHAIN, at, 45.0, 4.0, 0.8)
	_chains.clank()
	blow_refused.emit()
	create_tween().tween_callback(pose.knock).set_delay(STICKS)
	var player := get_player() as Player
	var toward := (player.global_position - at).normalized() if player != null else Vector3.UP
	Fx.iron_sparks(get_parent(), at, toward)
	if player != null:
		player._kick_camera(toward, 1.6)

func is_in_tub() -> bool:
	return state_machine.current_state.name == &"Lash" and (state_machine.current_state.call(&"is_shut") or pose.inside > 0.5)

func _on_hit_parried(by: HurtboxComponent) -> void:
	if is_alive() and is_in_tub():
		play_sound(stun_sound)
		state_machine.current_state.call(&"daze")
		return
	super._on_hit_parried(by)

func _on_player_died() -> void:
	if is_alive() and is_in_tub():
		state_machine.current_state.call(&"hide_away")
		return
	super._on_player_died()

## The tongue lies along the mark itself, from his lips to its far end
func lay_tongue(from: Vector3, yaw: float, reach: float, lift: float) -> void:
	var way := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var near := maxf((lips() - from).dot(way), 0.0) + TOUCHES
	var line: PackedVector3Array = [tongue.mouth(), lips()]
	for i in range(1, 9):
		var k := i / 8.0
		var along := lerpf(minf(near, reach), reach, k)
		line.append(from + way * along + Vector3.UP * (TONGUE_LOW + lift * sin(PI * k)))
	tongue.follow(Tongue.smooth(line, 4))

func watch_hero(on: bool) -> void:
	_life.looks = on

func bump_tub() -> void:
	Spot.play_at(get_parent(), WOOD_KNOCK, pose.tub_place().origin, 30.0, -7.0)
	WaterFx.dust(get_parent(), pose.tub_place().origin + Vector3.UP * 0.1, 0.45)

func _start_clocks() -> void:
	_lash_at = _clock + lash_first
	_pounce_at = _clock + pounce_first

func is_licking() -> bool:
	return not _risen and is_fighting()

func keep_moving(always: bool) -> void:
	_model.process_mode = Node.PROCESS_MODE_ALWAYS if always else Node.PROCESS_MODE_INHERIT

func lips() -> Vector3:
	return pose.head_now * Vector3(0.0, 0.92, -0.2)

func mouth() -> Vector3:
	return pose.head_now * THROAT

func _drag_player(delta: float) -> void:
	var player := get_player() as Player
	var stuck := player != null and is_alive() and player.is_alive() and player.is_on_floor() and absf(player.global_position.y - slime.position.y) < 0.8 and slime.holds(player.global_position)
	_hold_back(player.stats if stuck else null)
	_squelch_in -= delta
	if stuck and _squelch_in <= 0.0 and player.get_real_velocity().length() > 1.0:
		_squelch_in = SQUELCH
		Fx.slop(get_parent(), player.global_position + Vector3.UP * 0.05, 0.4, 9)
		if squelch_sound != null:
			Spot.play_at(get_parent(), squelch_sound, player.global_position, 20.0)

func _hold_back(who: StatsComponent) -> void:
	if who == _slowed:
		return
	if is_instance_valid(_slowed):
		_slowed.remove_modifier(_slow)
	_slowed = who
	if who != null:
		who.add_modifier(_slow)

func _exit_tree() -> void:
	super()
	_hold_back(null)
	slime.queue_free()
	for glob in globs:
		if is_instance_valid(glob):
			glob.queue_free()

func _fit_body(height: float) -> void:
	(body_shape.shape as CapsuleShape3D).height = height
	body_shape.position.y = height / 2.0

func _fit_tub() -> void:
	tub_shape.disabled = _risen
	body_shape.disabled = not _risen
	if not _risen and pose.inside >= 1.0:
		tub_shape.global_transform = pose.tub_now.orthonormalized()

func duck(share: float) -> void:
	_fit_body(lerpf(_body_height, TUB_HEIGHT, share))
	body_shape.position.z = -DUCK_AHEAD * share
	shift_hurtbox(DUCK_AHEAD * share)

func sits_in_tub() -> bool:
	return anim_player.current_animation == &"entrance" and pose.inside > 0.5

func wake_in_tub() -> void:
	play_anim(&"entrance", 0.0, 0.0)
	duck(1.0)
	bump_tub()

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	if not _risen:
		if anim == &"idle":
			super.play_anim(&"entrance", 0.0, 0.0)
			return
		_risen = true
		_fit_body(_body_height)
		if is_introduced():
			$WashTub.crush()
	_join(anim, blend, speed)

## Clips the fight blends start from where his body is, in step if both walk
func _join(anim: StringName, blend: float, speed: float) -> void:
	var was := StringName(anim_player.current_animation)
	if blend <= 0.0 or was == anim or not has_anim(anim):
		super.play_anim(anim, blend, speed)
		return
	var walks := was in GAITS and anim in GAITS
	_ease.ease_from_here(EASE_MOST if walks else clampf(blend * EASE_MORE, EASE_LEAST, EASE_MOST))
	var stride := anim_player.current_animation_position / anim_player.current_animation_length if walks else 0.0
	super.play_anim(anim, 0.0, speed)
	if walks:
		anim_player.seek(stride * anim_player.current_animation_length)
	anim_player.advance(0.0)

func play_entrance() -> float:
	keep_moving(true)
	var before: float = $WashTub.swallow()
	if before <= 0.0:
		return _rise()
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_callback(_rise).set_delay(before)
	return before + (anim_player.get_animation(&"entrance").length - RISE_FROM) / RISE_SPEED

func _rise() -> float:
	play_anim(&"entrance", 0.0, RISE_SPEED)
	anim_player.seek(RISE_FROM)
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	cutscene.finished.connect(_on_entrance_seen, CONNECT_ONE_SHOT)
	var roar := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	play_sound(rise_sound)
	var shown := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	shown.tween_method(_reveal, RISE_FROM, TILTS.y, (TILTS.y - RISE_FROM) / RISE_SPEED)
	var stirs := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	for stir in STIRS:
		stirs.tween_callback(bump_tub).set_delay((stir + STIR_LONG) / RISE_SPEED)
	roar.tween_interval((HANDS_OUT - RISE_FROM) / RISE_SPEED)
	roar.tween_callback(_wet_ground.bind(0.7, 14))
	roar.tween_interval((STAND_UP - HANDS_OUT) / RISE_SPEED)
	roar.tween_callback(_wet_ground.bind(1.8, 46))
	roar.tween_interval((ROAR - STAND_UP) / RISE_SPEED)
	roar.tween_callback(play_sound.bind(roar_sound))
	roar.tween_callback(cutscene.shake.bind(SHAKE, 0.7))
	if cutscene.is_playing():
		var shot := (barrier.get_node(^"Shot") as Node3D).global_transform
		var looks_up := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		looks_up.tween_interval((HEAD_RISES.x - RISE_FROM) / RISE_SPEED)
		looks_up.tween_method(func(share: float) -> void: cutscene.aim(shot.rotated_local(Vector3.RIGHT, LOOKS_UP * share)), 0.0, 1.0, (HEAD_RISES.y - HEAD_RISES.x) / RISE_SPEED).set_trans(Tween.TRANS_SINE)
	return (anim_player.current_animation_length - RISE_FROM) / RISE_SPEED

func _reveal(at: float) -> void:
	pose.grip = clampf(inverse_lerp(HANDS_FROM, HANDS_OUT, at), 0.0, 1.0)
	var out := smoothstep(TONGUE_OUT, TONGUE_OUT + 0.3, at) * (1.0 - smoothstep(TONGUE_IN, TONGUE_IN + 0.2, at))
	var peeps := _bell(PEEPS, at)
	pose.open = 0.2 * smoothstep(0.0, 0.2, pose.grip) + 0.15 * out + 0.16 * peeps
	pose.peek = 0.9 * out + 0.5 * peeps
	pose.hop = 0.05 * absf(sin(at * 19.0)) * smoothstep(TONGUE_IN, STAND_UP, at)
	pose.yaw = 0.0
	for i in STIRS.size():
		var stir := sin(PI * clampf((at - STIRS[i]) / STIR_LONG, 0.0, 1.0))
		pose.hop += STIR_HIGH * stir
		pose.yaw += STIR_TURN * (1.0 if i % 2 == 0 else -1.0) * stir
	pose.shake = HEAD_TILT * _bell(TILTS, at)
	if at < TONGUE_OUT or at > STAND_UP + 0.25:
		tongue.release()
		return
	var place := pose.tub_place()
	var line: PackedVector3Array = [tongue.mouth(), lips()]
	for i in range(1, 6):
		var k := i / 5.0
		line.append(place * Vector3(0.35 * sin(k * 3.0 + at * 5.0) * k * out, 0.09 + (0.12 + 0.4 * maxf(sin(at * 9.0), 0.0) * k) * k * k * out, -1.15 - FEELS_FOR * k * out - 0.1 * k))
	tongue.follow(Tongue.smooth(line, 4))

func _bell(span: Vector2, at: float) -> float:
	return pow(sin(PI * clampf(inverse_lerp(span.x, span.y, at), 0.0, 1.0)), 2.0)

func _on_entrance_seen() -> void:
	pose.rest()
	tongue.release()
	keep_moving(false)
	anim_player.process_mode = Node.PROCESS_MODE_INHERIT
	play_anim(&"idle", 0.2)

func set_warning(amount: float) -> void:
	_skin.set_instance_shader_parameter(&"flare", amount)

func is_enraged() -> bool:
	return broken

func wants_flood() -> bool:
	return phase == 1 and stats.current_health <= phase_two_health

func wants_break() -> bool:
	return phase == 2 and not broken and break_attack != null and stats.current_health <= phase_three_health

func wants_lash() -> bool:
	return phase == 1 and lash_attack != null and _clock >= _lash_at and is_on_floor() and distance_to_player() <= lash_reach

func start_lash_cooldown() -> void:
	_lash_at = _clock + lash_cooldown

func wants_pounce() -> bool:
	return phase == 3 and pounce_attack != null and _clock >= _pounce_at and is_on_floor() and distance_to_player() <= pounce_reach

func start_pounce_cooldown() -> void:
	_pounce_at = _clock + pounce_cooldown

func whip_to_end_opening() -> void:
	use_attack(OPENING_WHIP)
	ends_opening = true
	state_machine.change_state(&"Attack")

func begin_flood() -> void:
	phase = 2

func flood_spots() -> Array[Vector3]:
	var center := arena_center()
	var player := get_player()
	var found: Array[Vector3] = []
	var turn := randf() * TAU
	for i in SPOTS:
		var spot := center + Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / SPOTS) * randf_range(4.8, 7.4)
		if player == null or Vector2(spot.x - player.global_position.x, spot.z - player.global_position.z).length() > SPARE:
			found.append(Vector3(spot.x, global_position.y, spot.z))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _side_of(a) < _side_of(b))
	return found

func _side_of(spot: Vector3) -> float:
	var off := to_local(spot)
	return atan2(off.x, -off.z)

func head_turn(spot: Vector3) -> float:
	return clampf(_side_of(spot) / HEAD_TURN, -MOST_TURN, MOST_TURN)

func spew_aim(first: Vector3) -> Vector3:
	return _spew.aims_at() if is_instance_valid(_spew) and _spew.is_pouring() else first

func clear_globs() -> void:
	for glob in globs:
		if is_instance_valid(glob):
			glob.queue_free()
	globs.clear()
	if is_instance_valid(_spew):
		_spew.stop()
		_spew.queue_free()

func spit_at(from: Vector3, to: Vector3, seconds: float) -> void:
	globs = globs.filter(func(glob: Variant) -> bool: return is_instance_valid(glob))
	globs.append(SlimeGlob.spit(self, from, to, seconds))
	play_sound(spit_sound)

func throw_planks(at: Vector3, push: Vector3, count: int, size: float, look: Color) -> void:
	Fx.planks(get_parent(), at, push, count, size, look, global_position.y)

func burst_tub() -> void:
	broken = true
	phase = 3
	_pounce_at = _clock + pounce_first
	slime.dry()
	var back := global_position + Vector3.UP * 2.3
	for side: float in [-1.0, 1.0]:
		throw_planks(back, global_basis.x * side * 3.0, 8, 1.0, TUB_WOOD)
		Fx.hoop(get_parent(), back + global_basis.x * side * 0.4, global_basis.x * side + global_basis.z * side * 0.5, global_position.y)
		Fx.slop(get_parent(), back + global_basis.x * side * 0.9, 2.2, 60)
	Fx.wave(get_parent(), global_position, SLIME_REACH * 0.7)
	_jolt(BURST_KICK)

func leak(side: float) -> void:
	Fx.slop(get_parent(), global_position + Vector3.UP * randf_range(1.5, 2.5) + global_basis.x * side * 0.9, 0.7, 14)
	play_sound(leak_sound)

func show_tub(whole: bool) -> void:
	for piece: MeshInstance3D in _pieces:
		piece.visible = whole

func reset_fight() -> void:
	super.reset_fight()
	if not is_alive():
		return
	phase = 1
	broken = false
	ends_opening = false
	slime.clear()
	clear_globs()
	_chains.loosen()
	tongue.release()
	pose.rest()
	duck(0.0)
	_fit_body(TUB_HEIGHT)
	_risen = false
	$WashTub.set_out()
	play_anim(&"idle")
	_start_clocks()
	show_tub(true)
	set_warning(0.0)
	_ready_at.clear()
	_wall_at = _clock + wall_cooldown / 2.0

func available_attacks() -> Array[BossAttack]:
	var found: Array[BossAttack] = []
	for attack: GiantAttack in super.available_attacks():
		var fits := attack.phase == GiantAttack.Phase.ANY or (attack.phase == GiantAttack.Phase.BROKEN) == broken
		if fits and _clock >= _ready_at.get(attack, 0.0):
			found.append(attack)
	return found

func _can_aim(attack: BossAttack) -> bool:
	if attack.area == BossAttack.Area.HALF:
		return _player_angle() <= FLANK_ANGLE
	return super._can_aim(attack)

func use_attack(attack: BossAttack) -> void:
	super.use_attack(attack)
	hitbox_shape.rotation = Vector3.ZERO
	var mine := attack as GiantAttack
	if mine == null:
		return
	_ready_at[attack] = _clock + mine.cooldown * (enrage_rest_scale if broken else 1.0)
	attack_duration = mine.when(mine.duration, current_pace)
	attack_hit_start = mine.when(mine.hit_start, current_pace)
	attack_hit_end = mine.when(mine.hit_end, current_pace)

## How fast a mark turns after the player: smooth, never faster than FOLLOW
func steer(turn: float, off: float, delta: float) -> float:
	return lerpf(turn, clampf(off * FOLLOW_PULL, -FOLLOW, FOLLOW), 1.0 - exp(-FOLLOW_EASE * delta))

func turn_hitbox(yaw: float, ahead := 0.0) -> void:
	hitbox_shape.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.FORWARD * ahead + current_attack.shape_position().rotated(Vector3.UP, yaw))

func wants_combo(combo_count: int) -> bool:
	return super.wants_combo(combo_count)

func on_strike(attack: BossAttack) -> void:
	var mine := attack as GiantAttack
	play_sound(mine.strike_sound)
	if attack.area == BossAttack.Area.CIRCLE:
		Fx.thud(get_parent(), global_position, attack.radius, 0.0, 1.6)
		_wet_ground(attack.radius * 0.7, 36)
		if attack != break_attack:
			Fx.strings(self, _model.find_child("Skeleton3D"))
		_jolt(LAND_KICK)
	elif not mine.uses_tongue:
		Fx.thud(get_parent(), global_position - hitbox_shape.global_basis.z * CLAW_AHEAD, 0.6, 0.0, 0.8)

func _wet_ground(size: float, amount: int) -> void:
	Fx.slop(get_parent(), global_position + Vector3.UP * 0.15, size, amount)

func _jolt(degrees: float) -> void:
	var player := get_player() as Player
	if player != null and horizontal_distance_to(player.global_position) < JOLT_REACH:
		player._kick_camera(Vector3.DOWN, degrees)

func spatter(on: bool) -> void:
	_slime.emitting = on

func play_sound(sound: AudioStream) -> void:
	if sound == null:
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = sound
	speaker.bus = &"SFX"
	speaker.unit_size = 14.0
	speaker.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()

func chase_speed(distance: float) -> float:
	return super.chase_speed(distance) * (crawl_speed / rush_speed if broken else 1.0)

func space_wait() -> float:
	return super.space_wait() * randf_range(0.8, 1.3)

func arena_center() -> Vector3:
	return (arena.get_child(0) as Node3D).global_position if arena != null else global_position

func inside_arena(spot: Vector3) -> Vector3:
	var center := arena_center()
	var off := ((spot - center) * Vector3(1.0, 0.0, 1.0)).limit_length(arena_reach)
	return Vector3(center.x + off.x, spot.y, center.z + off.z)

func wants_wall() -> bool:
	return phase == 2 and drop_attack != null and _clock >= _wall_at and not walls.is_empty() and is_on_floor() and pick_wall() != null

func start_wall_cooldown() -> void:
	_wall_at = _clock + wall_cooldown * (enrage_rest_scale if broken else 1.0)

func pick_wall() -> Node3D:
	var best: Node3D = null
	var nearest := INF
	var player := get_player()
	for wall in walls:
		var foot := wall_spot(wall, 2.6)
		var distance := horizontal_distance_to(foot)
		if player != null and Vector2(player.global_position.x - foot.x, player.global_position.z - foot.z).length() < WALL_CLEAR:
			continue
		if distance < nearest:
			nearest = distance
			best = wall
	return best

func wall_spot(wall: Node3D, gap: float) -> Vector3:
	var out := wall.global_basis.z.normalized()
	var along := wall.global_basis.x.normalized()
	var side := clampf((global_position - wall.global_position).dot(along), -WALL_HALF, WALL_HALF)
	var spot := wall.global_position + out * (gap + 0.14) + along * side
	spot.y = global_position.y
	return spot

func _on_died() -> void:
	set_warning(0.0)
	clear_globs()
	slime.dry(SlimeFloor.DRY_LOOK - 0.6)
	tongue.release()
	super._on_died()

## He staggers, topples on his belly, his tongue slaps into the hero's hands, and he melts into his slime
func make_ending() -> BossEnding:
	return Ending.new()

func warm_up(warmup: Node3D) -> void:
	var body := MeshInstance3D.new()
	body.mesh = _skin.mesh
	body.material_override = Puddle.melting(_skin.get_active_material(0), Puddle.SAG)
	warmup.add_child(body)

func melt() -> Puddle:
	if _puddle != null:
		return _puddle
	set_deferred(&"collision_layer", 0)
	($Head as BoneShapes).active = false
	($Mouth/Drool as GPUParticles3D).emitting = false
	var skeleton: Skeleton3D = $Model/Armature/Skeleton3D
	var spots: Array[Vector3] = []
	for bone: String in ["foot.l", "foot.r", "head"]:
		spots.append((skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin)
	_puddle = Puddle.new()
	get_parent().add_child(_puddle)
	_puddle.pour((spots[0] + spots[1]) / 2.0, spots[2], [get_rid()])
	_puddle.swallow(self, _skin, skeleton)
	_puddle.sink_sound = DRIP
	Spot.play_at(get_parent(), SLAP, _puddle.global_position, 45.0, 4.0, 0.45)
	Spot.play_at(get_parent(), rise_sound, _puddle.global_position, 45.0, -4.0, 0.8)
	return _puddle

func start_spew(spots: Array[Vector3], gap: float) -> void:
	_spew = Spew.new()
	add_child(_spew)
	_spew.start(self, spots, gap)

func stop_spew() -> void:
	if is_instance_valid(_spew):
		_spew.stop()

func shut_tub() -> void:
	play_sound(shut_sound)
	Fx.thud(get_parent(), global_position - global_basis.z * DUCK_AHEAD, 1.1, 0.7, 0.7)
	_wet_ground(0.9, 14)
	_jolt(1.2)

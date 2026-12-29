## Boss that guards an area and fights whoever walks into it, with no mission step needed.
## Its attacks are BossAttack resources. It picks a melee attack that fits the moment:
## one that reaches the player's distance, a heavy unblockable one when the player hides behind
## a shield, a spin when the player slips beside or behind it, and rarely the same one twice.
## It rushes a far-off player, charges down a lane shown on the ground (aimed a step ahead of the
## player, and only when they can't leave it by just keeping on), chains attacks into combos, and attacks
## faster once its health runs low.
## With a cut_off_attack it answers a player who sprints in circles round it: after a swing or two
## at where they are, it turns ahead of them and strikes where they will be.
## Keeps attacking through hits (no retreat, no flinch); a parry stuns it, and so does running
## into a wall mid-charge or an attack with stun_after.
## Gives up and resets to its spawn at full health only once the player has stayed out of its area for
## leave_grace seconds, and also whenever the player respawns.
## When beaten it removes the nodes in removed_on_defeat (a seal, a door),
## and WorldState keeps it and them gone after loading.
class_name ArenaBoss
extends Boss

## Emitted once when the boss dies, so WorldState can keep it gone
signal beaten

## Player counts as beside or behind the boss past this angle from its facing, in degrees
const FLANK_ANGLE := 60.0
const AIM_ANGLE := 10.0
## Weight kept by the attack just used, so it rarely repeats
const REPEAT_WEIGHT := 0.35
## Extra weight for an unblockable attack while the player blocks
const GUARD_BREAK_WEIGHT := 2.0
const LANE_LIFT := 0.25
const LANE_MARGIN := 0.3
const LANE_STEP := 0.6
const LANE_LOOK := 1.4
const LANE_BUMP := 0.12
const STRIKE_HEIGHT := 0.65
const STEEPEST_DIP := 0.7
const DIP_TIME := 0.12
const AIM_STEPS := 8
const PLAYER_REACH := 0.3
const TOUCH_SLACK := 0.25
const TURN_LIMIT := 2.5
const TURN_SMOOTHING := 0.3
const CIRCLE_SPEED := 4.5
const CIRCLE_TURN := 1.2
const CIRCLE_SLANT := 0.6
const LOOSE_AIM := 30.0
const AIM_EASE := 10.0
const CHARGE_LEAD := 0.1
const DRIFT_SETTLE := 0.1
const FAIR_WARNING := 0.65

## Ignores the player, untouchable, until this mission has started. Empty is always awake
@export var wakes_for: StringName = &""
## Shown each time the player walks in while it still ignores them
@export_multiline var asleep_notice: String = ""
## Melee attacks it chooses from
@export var attacks: Array[BossAttack] = []
## Runs straight at where the player is heading. hit_start is the brace before running,
## hit_end the end of the run, and the area is the hitbox at the boss's front while running
@export var charge_attack: BossAttack
## Nodes removed when the boss is beaten, and kept gone after loading
@export var removed_on_defeat: Array[Node3D] = []

@export_group("Charge Moves")
## Closest the player can be for the boss to start a charge
@export var charge_min_range: float = 3.5
## Playback speed of attackRun while charging, so the feet keep up with charge_speed
@export var charge_anim_speed: float = 1.0
## Seconds the boss stands after a charge before chasing again
@export var charge_recovery: float = 0.5
## Metres the charge carries on past the player before stopping, so it doesn't run off across the arena
@export var charge_overshoot: float = 1.5
## Share of the lane (0 to 1), from where the charge starts, in which it can be blocked or parried.
## Past that it has built up too much speed: unblockable, so the player has to get out of the way
@export_range(0.0, 1.0) var charge_parry_reach: float = 0.4
@export var charge_wall_stun: float = 1.5

@export_group("Aggression")
@export_range(0.0, 1.0) var attack_lead: float = 0.0
## Chase speed when the player is far. It eases from move_speed up to this
@export var rush_speed: float = 6.0
## Distance at which it chases at full rush_speed
@export var rush_distance: float = 8.0
## Metres per second the run clip's feet cover at playback speed 1, so the feet don't slide
@export var run_feet_speed: float = 2.0
## The same for a walk clip, used while it moves slowly. 0 always runs
@export var walk_feet_speed: float = 0.0
## Any value above 0 makes it turn on the spot while chasing a player who touches it, so circling
## right against it can't keep it from attacking. Its cut_off_attack then also answers one who
## only walks round it. 0 turns both off
@export var touch_turn_rate: float = 0.0
## Chance to chain straight into another attack while the player is still in reach.
## Halves for each attack already chained, so long strings are rare
@export_range(0.0, 1.0) var combo_chance: float = 0.4
## Most attacks chained in a row after the first
@export var max_combo: int = 1
## Seconds after a hit window ends before a chained attack starts
@export var combo_delay: float = 0.15
@export var combo_reach: float = 0.0
@export var combo_turn_rate: float = 0.0
@export var combo_attack: BossAttack
@export var combo_blend: float = 0.0

@export_group("Circling")
@export var cut_off_attack: BossAttack
@export var far_cut_off_attack: BossAttack
@export_range(0.0, 1.0) var far_cut_off_lead: float = 1.0
@export var cut_off_range: float = 4.5
@export var cut_off_reach: float = 2.9
@export var cut_off_delay: float = 1.0
@export var most_swings_before_cut_off: int = 2

@export_group("Weapon")
@export var weapon: StringName = &""

@export_group("Space")
@export var space_time: float = 0.0
@export var space_distance: float = 3.0

@export_group("Enrage")
## Share of health (0 to 1) at or below which it attacks faster and rests less
@export_range(0.0, 1.0) var enrage_fraction: float = 0.4
## Attack speed multiplier while enraged
@export var enrage_speed: float = 1.2
## Rest between attacks and charges is multiplied by this while enraged
@export var enrage_rest_scale: float = 0.5

@onready var hitbox_shape: CollisionShape3D = $HitboxComponent/CollisionShape3D
@onready var hurtbox_shape: CollisionShape3D = $HurtboxComponent/CollisionShape3D
@onready var body_shape: CollisionShape3D = $CollisionShape3D

## Attack being played now; its numbers are on the hitbox and the danger marker
var current_attack: BossAttack
## Playback speed of current_attack, including enrage
var current_pace: float = 1.0
var aims_ahead := false
var _last_attack: BossAttack
var _shapes: Dictionary[BossAttack, Shape3D] = {}
var _hurt_rest: Vector3
var _noticed_asleep := false
var _weapon: Node3D
var _weapon_rest: Basis
var _dip := 0.0
var _player_moving := Vector3.ZERO
var _player_turning := 0.0
var _player_drift := Vector3.ZERO
var _circled_for := 0.0
var _circling := 0.0
var _swings_left := 1

func _ready() -> void:
	super._ready()
	_hurt_rest = hurtbox_shape.position
	set_process(weapon != &"")
	if weapon != &"":
		_weapon = $Model.find_child(weapon)
		_weapon_rest = _weapon.basis
	for attack in attacks + [charge_attack]:
		if attack != null and not has_anim(attack.anim):
			push_error("%s: no animation %s for its attacks" % [name, attack.anim])

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_watch_player(delta)
	if wakes_for == &"":
		return
	hurtbox.monitorable = is_alive()
	var ignored := is_alive() and not is_awake() and player_in_arena()
	if ignored and not _noticed_asleep and asleep_notice != "":
		Missions.notice(asleep_notice)
	_noticed_asleep = ignored

func may_break_off(elapsed: float) -> bool:
	return is_blown() or elapsed < attack_hit_start - LAST_MOMENT or elapsed > attack_hit_end

func ignores_blows() -> bool:
	return super.ignores_blows() or (wakes_for != &"" and not is_awake())

func _process(delta: float) -> void:
	_dip = move_toward(_dip, 1.0 if _is_striking() else 0.0, delta / DIP_TIME)
	_weapon.basis = _weapon_rest
	var reach := -_weapon.global_basis.z
	var axis := reach.cross(Vector3.UP)
	if _dip <= 0.0 or axis.length_squared() < 0.001:
		return
	var low := global_position.y + STRIKE_HEIGHT - _weapon.global_position.y
	var turn := asin(clampf(low / reach.length(), -1.0, 1.0)) - asin(clampf(reach.y / reach.length(), -1.0, 1.0))
	_weapon.global_basis = Basis(axis.normalized(), clampf(turn, -STEEPEST_DIP, 0.0) * _dip) * _weapon.global_basis

func _is_striking() -> bool:
	var state := state_machine.current_state
	if state.name not in [&"Attack", &"Charge"]:
		return false
	var elapsed: float = state.get(&"_elapsed")
	if state.name == &"Charge":
		return elapsed < float(state.get(&"_run_end"))
	return elapsed >= attack_hit_start - DIP_TIME and elapsed <= attack_hit_end

func _watch_player(delta: float) -> void:
	var player := get_player() as CharacterBody3D
	var moving := player.get_real_velocity() * Vector3(1.0, 0.0, 1.0) if player != null else Vector3.ZERO
	var turning := 0.0
	if minf(moving.length(), _player_moving.length()) > MOVING_SPEED:
		turning = clampf(_player_moving.signed_angle_to(moving, Vector3.UP) / delta, -TURN_LIMIT, TURN_LIMIT)
	_player_turning = lerpf(_player_turning, turning, TURN_SMOOTHING)
	_player_moving = moving
	_player_drift = _player_drift.lerp(moving, 1.0 - exp(-delta / DRIFT_SETTLE))
	_watch_circling(player, delta)

func _watch_circling(player: Node3D, delta: float) -> void:
	var out := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0) if player != null else Vector3.ZERO
	var turning := 0.0
	var slowest := MOVING_SPEED if touch_turn_rate > 0.0 and player != null and touches_player() else CIRCLE_SPEED
	if _player_moving.length() > slowest and out.length() <= cut_off_range and out.length() > 0.1:
		if absf(out.normalized().dot(_player_moving.normalized())) < CIRCLE_SLANT:
			turning = out.cross(_player_moving).y / out.length_squared()
	var keeps_on := absf(turning) > CIRCLE_TURN and turning * _circling >= 0.0
	_circled_for = _circled_for + delta if keeps_on else 0.0
	_circling = lerpf(_circling, turning, TURN_SMOOTHING) if keeps_on else 0.0

func is_circled() -> bool:
	return cut_off_attack != null and _circled_for >= cut_off_delay

func wants_cut_off() -> bool:
	if not is_circled():
		return false
	var attack := _cut_off_with()
	if attack == charge_attack:
		return can_charge() and _lane_reaches(charge_aim(charge_brace_time()))
	return _swings_left <= 0 and _spans(attack, distance_to_player())

func _cut_off_with() -> BossAttack:
	return far_cut_off_attack if distance_to_player() > cut_off_reach else cut_off_attack

func cut_off_point() -> Vector3:
	var attack := _cut_off_with()
	if attack == charge_attack:
		return charge_aim(charge_brace_time())
	var strike := (attack.hit_start + attack.hit_end) / 2.0 / (attack.speed * attack_rate())
	if attack == far_cut_off_attack:
		strike *= far_cut_off_lead
	return global_position + (get_player().global_position - global_position).rotated(Vector3.UP, _circling * strike)

func start_cut_off() -> StringName:
	var attack := _cut_off_with()
	if attack == charge_attack:
		return gap_closer()
	use_attack(attack)
	aims_ahead = true
	_swings_left = randi_range(1, most_swings_before_cut_off)
	return &"Attack"

func is_awake() -> bool:
	return wakes_for == &"" or wakes_for in Missions.active() or Missions.is_done(wakes_for)

func is_fighting() -> bool:
	return is_alive() and is_awake()

func can_be_locked_on() -> bool:
	return is_fighting()

func reset_fight() -> void:
	super.reset_fight()
	_last_attack = null
	_swings_left = 1

func can_notice_target() -> bool:
	return is_alive() and is_awake() and player_in_arena() and super.can_notice_target()

func can_target_escorts() -> bool:
	return false

func is_enraged() -> bool:
	return stats.current_health <= stats.get_stat(StatNames.MAX_HEALTH) * enrage_fraction

## Attack speed multiplier on top of each attack's own speed
func attack_rate() -> float:
	return enrage_speed if is_enraged() else 1.0

## Seconds it rests after an attack before chasing again
func recovery_time() -> float:
	return attack_cooldown * (enrage_rest_scale if is_enraged() else 1.0)

func space_wait() -> float:
	return space_time * (enrage_rest_scale if is_enraged() else 1.0)

func start_charge_cooldown() -> void:
	_charge_wait = charge_cooldown * (enrage_rest_scale if is_enraged() else 1.0)

## Faster the farther away the player is, up to rush_speed
func chase_speed(distance: float) -> float:
	var walk := stats.get_stat(StatNames.MOVE_SPEED)
	var span := maxf(rush_distance - attack_range, 0.1)
	return lerpf(walk, maxf(rush_speed, walk), clampf((distance - attack_range) / span, 0.0, 1.0))

## Melee attacks unlocked at the current health that would reach the player from where it faces now.
## One started from the chase must also land on a player who keeps moving as they are
func available_attacks() -> Array[BossAttack]:
	var unlocked: Array[BossAttack] = []
	for attack in attacks:
		if attack != null and stats.current_health <= attack.unlock_health and _can_aim(attack) and (not attack.from_chase or _suits_chase(attack)):
			unlocked.append(attack)
	return unlocked

func _can_aim(attack: BossAttack) -> bool:
	var around := attack.area == BossAttack.Area.CIRCLE and is_zero_approx(attack.center_ahead)
	return (around and distance_to_player() <= attack.max_distance) or _player_angle() <= (LOOSE_AIM if is_circled() else AIM_ANGLE)

func _suits_chase(attack: BossAttack) -> bool:
	return distance_to_player() >= attack.min_distance and _spans(attack, distance_to_player()) if is_circled() else _will_land(attack)

func _will_land(attack: BossAttack) -> bool:
	if attack_lead <= 0.0:
		return _spans(attack, distance_to_player())
	var pace := attack.speed * attack_rate()
	var toward := (player_in(attack.hit_start / pace) - global_position) * Vector3(1.0, 0.0, 1.0)
	var turned := deg_to_rad(attack.turn_rate * attack.turn_time() / pace)
	var off := maxf((-global_basis.z).angle_to(toward) - turned, 0.0)
	var strip := attack.area == BossAttack.Area.STRIP
	var half := attack.width / 2.0 if strip else attack.radius
	var distance := toward.length()
	return _spans(attack, distance) and (off < PI / 2.0 and distance * sin(off) <= half + PLAYER_REACH or distance <= half)

func _spans(attack: BossAttack, distance: float) -> bool:
	var ahead := attack.near_edge + attack.length if attack.area == BossAttack.Area.STRIP else attack.center_ahead + attack.radius
	return distance <= ahead + attack.lunge + PLAYER_REACH

func _will_reach(attack: BossAttack) -> bool:
	var spot := player_in(attack.hit_start / (attack.speed * attack_rate()) * attack_lead)
	return _spans(attack, maxf(distance_to_player(), horizontal_distance_to(spot)))

func touches_player() -> bool:
	return distance_to_player() <= (body_shape.shape as CapsuleShape3D).radius + PLAYER_REACH + TOUCH_SLACK

func has_melee_attacks() -> bool:
	return not available_attacks().is_empty()

func attack_reaches(distance: float) -> bool:
	for attack in available_attacks():
		var chases := attack.from_chase and distance >= attack.min_distance
		if distance <= attack.max_distance and (distance <= attack_range or chases) and (_spans(attack, distance) if is_circled() else _will_land(attack)):
			return true
	return false

## Picks the attack that suits the moment and loads it. Does nothing if none is unlocked
func choose_melee_attack() -> void:
	var unlocked := available_attacks()
	if unlocked.is_empty():
		return
	if is_circled():
		_swings_left -= 1
	var distance := distance_to_player()
	var fits: Array[BossAttack] = []
	for attack in unlocked:
		if distance >= attack.min_distance and distance <= attack.max_distance and _will_land(attack):
			fits.append(attack)
	if fits.is_empty():
		fits = unlocked.filter(func(attack: BossAttack) -> bool: return distance <= attack.max_distance and _will_land(attack))
	if fits.is_empty():
		fits = unlocked.filter(func(attack: BossAttack) -> bool: return distance <= attack.max_distance and _spans(attack, distance))
	if fits.is_empty():
		fits = unlocked
	var blocking := player_is_blocking()
	var flanked := _player_flanks()
	var weights: Array[float] = []
	var total := 0.0
	for attack in fits:
		var weight := 1.0
		if blocking and attack.unblockable:
			weight += GUARD_BREAK_WEIGHT
		if flanked:
			weight += attack.flank_bonus
		if attack == _last_attack and fits.size() > 1:
			weight *= REPEAT_WEIGHT
		weights.append(weight)
		total += weight
	var roll := randf() * total
	var picked := fits[-1]
	for i in fits.size():
		roll -= weights[i]
		if roll <= 0.0:
			picked = fits[i]
			break
	use_attack(picked)

func combo_next() -> BossAttack:
	return combo_attack

func choose_combo_attack() -> void:
	var next := combo_next()
	if next != null:
		use_attack(next)
	else:
		choose_melee_attack()

## Loads an attack's clip, timing, damage and hit area onto the boss and its hitbox
func use_attack(attack: BossAttack) -> void:
	current_attack = attack
	_last_attack = attack
	aims_ahead = false
	current_pace = maxf(attack.speed * attack_rate(), 0.01)
	attack_anim = attack.anim
	attack_duration = attack.duration / current_pace
	attack_hit_start = attack.hit_start / current_pace
	attack_hit_end = attack.hit_end / current_pace
	hitbox.damage_override = attack.damage
	hitbox.unblockable = attack.unblockable
	if not _shapes.has(attack):
		_shapes[attack] = attack.make_shape()
	hitbox_shape.shape = _shapes[attack]
	hitbox_shape.position = attack.shape_position()
	hitbox_shape.rotation.y = deg_to_rad(attack.beside)

## Whether to chain another attack now, after combo_count chained so far
func wants_combo(combo_count: int) -> bool:
	var distance := distance_to_player()
	if combo_count >= max_combo or distance > attack_range + combo_reach or wants_shift():
		return false
	var next := combo_next()
	if not (attack_reaches(distance) if next == null else _will_reach(next)):
		return false
	return randf() < combo_chance * pow(0.5, combo_count)

func wants_charge(distance: float) -> bool:
	if charge_attack == null or not can_charge():
		return false
	if stats.current_health > charge_attack.unlock_health:
		return false
	if distance < charge_min_range or distance > charge_range:
		return false
	if not is_circled() and _charge_slip() > charge_attack.width / 2.0 + PLAYER_REACH:
		return false
	var turns_for := minf(charge_turn_time(), charge_brace_time() - FAIR_WARNING + _charge_gap() / charge_speed)
	if _angle_to(charge_aim(charge_brace_time())) > charge_attack.turn_rate * turns_for:
		return false
	return _lane_reaches(_charge_meeting(charge_brace_time()))

func _lane_reaches(point: Vector3) -> bool:
	var toward := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	return charge_lane_length(charge_clear_travel(toward.normalized())) >= maxf(charge_min_range, toward.length() + PLAYER_REACH)

## State the chase switches to when wants_charge says to close the gap
func gap_closer() -> StringName:
	return &"Charge"

## Called as an attack's hit window opens, for effects like dust where it lands
func on_strike(_attack: BossAttack) -> void:
	pass

## Seconds the charge braces before running; shorter while enraged
func charge_brace_time() -> float:
	return charge_attack.hit_start / attack_rate()

func charge_turn_time() -> float:
	return charge_attack.turn_time() / attack_rate()

## Seconds the charge runs after its brace
func charge_run_time() -> float:
	return maxf(charge_attack.hit_end - charge_attack.hit_start, 0.0)

## Metres the charge's front edge covers: the run plus the hit area ahead of the body
func charge_lane_length(travel: float) -> float:
	return travel + charge_attack.near_edge + charge_attack.length

func charge_must_lock(brace_left: float) -> bool:
	return brace_left + _charge_gap() / charge_speed < FAIR_WARNING

func charge_lane_aim(brace_left: float) -> Vector3:
	if is_circled():
		return charge_aim(brace_left)
	var till_lock := clampf(brace_left + _charge_gap() / charge_speed - FAIR_WARNING, 0.0, brace_left)
	return charge_aim(brace_left) + _player_drift * till_lock

func _charge_gap() -> float:
	return maxf(distance_to_player() - charge_lane_length(PLAYER_REACH), 0.0)

func _charge_touch_time() -> float:
	var gap := _charge_gap()
	var closing := maxf(charge_speed - _player_drift.dot(_to_player()), 0.1)
	return minf(maxf(FAIR_WARNING - gap / charge_speed, 0.0) + gap / closing, charge_run_time())

func _charge_slip() -> float:
	return absf(_to_player().cross(_player_drift).y) * (_charge_touch_time() - CHARGE_LEAD) / 2.0

func _to_player() -> Vector3:
	return ((player_in(0.0) - global_position) * Vector3(1.0, 0.0, 1.0)).normalized()

## Metres from the charge's start within which it can still be blocked or parried
func charge_parry_distance(travel: float) -> float:
	return charge_lane_length(travel) * charge_parry_reach

func charge_clear_travel(direction: Vector3) -> float:
	return room_ahead(direction, charge_speed * charge_run_time())

func room_ahead(direction: Vector3, most: float) -> float:
	var space := get_world_3d().direct_space_state
	var skip := _self_and_player()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body_shape.shape
	query.collision_mask = collision_mask
	query.exclude = skip
	var body := body_shape.global_transform.translated(Vector3.UP * LANE_LIFT - global_position)
	var at := global_position
	var room := 0.0
	while room < most:
		var step := minf(LANE_STEP, most - room)
		var next := at + direction * step
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(next + Vector3.UP * LANE_LOOK, next + Vector3.DOWN * LANE_LOOK, collision_mask, skip))
		var rise: float = ground.position.y - at.y if not ground.is_empty() else -INF
		var steepest := step * tan(floor_max_angle) + LANE_BUMP
		if rise < -steepest:
			return room
		if rise <= steepest:
			next.y = ground.position.y
		query.transform = body.translated(at)
		query.motion = next - at
		var safe := space.cast_motion(query)[0]
		if safe < 1.0:
			return maxf(room + step * safe - LANE_MARGIN, 0.0)
		at = next
		room += step
	return most

func charge_hit_wall() -> bool:
	var skip := _self_and_player()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_angle() > floor_max_angle and hit.get_collider_rid() not in skip:
			return true
	return false

func aim_toward(point: Vector3, degrees_per_second: float, delta: float) -> void:
	var toward := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	if toward.length_squared() < 0.001:
		return
	var most := deg_to_rad(degrees_per_second)
	rotation.y += clampf(angle_difference(rotation.y, atan2(-toward.x, -toward.z)) * AIM_EASE, -most, most) * delta

func shift_hurtbox(ahead: float) -> void:
	hurtbox_shape.position = _hurt_rest + Vector3.FORWARD * ahead

## True once the charge has carried charge_overshoot metres past the player
func charge_passed_player(direction: Vector3) -> bool:
	var player := get_player()
	if player == null:
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	return to_player.dot(direction) < -charge_overshoot

## Where the charge points: far enough ahead of the player to hit them whether they keep on or stop,
## or the full way ahead of one who sprints in circles
func charge_aim(wait: float) -> Vector3:
	return _charge_meeting(wait) if is_circled() else player_in(0.0) + _player_drift * (_charge_touch_time() / 2.0 + CHARGE_LEAD)

## Where the charge meets the player if they keep moving as they are and it starts running after wait
func _charge_meeting(wait: float) -> Vector3:
	var reach := charge_attack.near_edge + charge_attack.length / 2.0
	var aim := player_in(0.0)
	for i in AIM_STEPS:
		var run := maxf(horizontal_distance_to(aim) - reach, 0.0) / charge_speed
		aim = player_in(wait + minf(run, charge_run_time()))
	return aim

func player_in(seconds: float) -> Vector3:
	var player := get_player()
	if player == null:
		return global_position - global_basis.z
	var half := _player_turning * seconds / 2.0
	var bend := sin(half) / half if absf(half) > 0.001 else 1.0
	return player.global_position + _player_moving.rotated(Vector3.UP, half) * seconds * bend

## Restarts a clip at a new speed, even when it is already playing
func restart_anim(anim: StringName, speed: float, blend: float = 0.0) -> void:
	if blend > 0.0:
		play_anim(&"idle", blend)
		play_anim(anim, blend, speed)
	elif anim_player != null and anim_player.has_animation(anim):
		anim_player.stop(true)
		anim_player.play(anim, 0.0, speed)

## Keeps attacking through hits. Only a parry staggers it.
## Hit while standing idle with the player in its area, it turns and fights again
func _on_hit_received(_damage: float) -> void:
	if not is_alive() or not player_in_arena():
		return
	if state_machine.current_state.name == &"Idle":
		_target = get_player()
		state_machine.change_state(&"Chase")

func _on_hit_ignored() -> void:
	super._on_hit_ignored()
	if not is_awake() and asleep_notice != "" and not Missions.is_box_next():
		Missions.notice(asleep_notice)

func _on_died() -> void:
	super._on_died()
	_remove_defeat_nodes()
	beaten.emit()
	var ending := make_ending()
	if ending != null:
		ending.begin(self)

## The scene that ends the fight, none by default
func make_ending() -> BossEnding:
	return null

## Used by WorldState when loading a game where this boss was already beaten
func remove_beaten() -> void:
	_remove_defeat_nodes()
	queue_free()

func _remove_defeat_nodes() -> void:
	for node in removed_on_defeat:
		if is_instance_valid(node):
			node.queue_free()

func _player_flanks() -> bool:
	return _player_angle() > FLANK_ANGLE

func _player_angle() -> float:
	var player := get_player()
	if player == null:
		return 0.0
	return _angle_to(player.global_position)

func _angle_to(point: Vector3) -> float:
	var toward := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	return rad_to_deg((-global_basis.z).angle_to(toward)) if toward.length_squared() > 0.01 else 0.0

func is_aimed_at(point: Vector3) -> bool:
	return _angle_to(point) <= AIM_ANGLE

## Boss that guards an area and fights whoever walks into it, with no mission step needed.
## Its attacks are BossAttack resources. It picks a melee attack that fits the moment:
## one that reaches the player's distance, a heavy unblockable one when the player hides behind
## a shield, a spin when the player slips beside or behind it, and rarely the same one twice.
## It rushes a far-off player, charges down a lane shown on the ground (aimed where the player
## is heading), chains attacks into combos, and attacks faster once its health runs low.
## Keeps attacking through hits (no retreat, no flinch); only a parry stuns it.
## Gives up and walks home (healing there if heal_on_return) only once the player has stayed out of its area for
## leave_grace seconds; a player who comes back while it walks home gets the fight back as it was.
## When beaten it removes the nodes in removed_on_defeat (a seal, a door),
## and WorldState keeps it and them gone after loading.
class_name ArenaBoss
extends Boss

## Emitted once when the boss dies, so WorldState can keep it gone
signal beaten

## Player counts as beside or behind the boss past this angle from its facing, in degrees
const FLANK_ANGLE := 60.0
## Weight kept by the attack just used, so it rarely repeats
const REPEAT_WEIGHT := 0.35
## Extra weight for an unblockable attack while the player blocks
const GUARD_BREAK_WEIGHT := 2.0

## Id missions can use for this boss in DEFEAT steps
@export var enemy_id: StringName = &""
## Melee attacks it chooses from
@export var attacks: Array[BossAttack] = []
## Runs straight at where the player is heading. hit_start is the brace before running,
## hit_end the end of the run, and the area is the hitbox at the boss's front while running
@export var charge_attack: BossAttack
## Nodes removed when the boss is beaten, and kept gone after loading
@export var removed_on_defeat: Array[Node3D] = []
## Seconds the player can stay outside the area before the boss gives up the fight and walks
## home, so stepping over the edge (dodging, being chased) doesn't reset it
@export var leave_grace: float = 3.0

@export_group("Charge Moves")
## Closest the player can be for the boss to start a charge
@export var charge_min_range: float = 3.5
## Playback speed of attackRun while charging, so the feet keep up with charge_speed
@export var charge_anim_speed: float = 1.0
## Seconds the boss stands after a charge before chasing again
@export var charge_recovery: float = 0.5
## Seconds ahead of the player's movement the charge aims
@export var charge_lead: float = 0.35
## Metres the charge carries on past the player before stopping, so it doesn't run off across the arena
@export var charge_overshoot: float = 1.5
## Share of the lane (0 to 1), from where the charge starts, in which it can be blocked or parried.
## Past that it has built up too much speed: unblockable, so the player has to get out of the way
@export_range(0.0, 1.0) var charge_parry_reach: float = 0.4

@export_group("Aggression")
## Chase speed when the player is far. It eases from move_speed up to this
@export var rush_speed: float = 6.0
## Distance at which it chases at full rush_speed
@export var rush_distance: float = 8.0
## Metres per second the run clip's feet cover at playback speed 1, so the feet don't slide
@export var run_feet_speed: float = 2.0
## Chance to chain straight into another attack while the player is still in reach.
## Halves for each attack already chained, so long strings are rare
@export_range(0.0, 1.0) var combo_chance: float = 0.4
## Most attacks chained in a row after the first
@export var max_combo: int = 1
## Seconds after a hit window ends before a chained attack starts
@export var combo_delay: float = 0.15

@export_group("Enrage")
## Share of health (0 to 1) at or below which it attacks faster and rests less
@export_range(0.0, 1.0) var enrage_fraction: float = 0.4
## Attack speed multiplier while enraged
@export var enrage_speed: float = 1.2
## Rest between attacks and charges is multiplied by this while enraged
@export var enrage_rest_scale: float = 0.5

@onready var hitbox_shape: CollisionShape3D = $HitboxComponent/CollisionShape3D

## Attack being played now; its numbers are on the hitbox and the danger marker
var current_attack: BossAttack
## Playback speed of current_attack, including enrage
var current_pace: float = 1.0
var _last_attack: BossAttack
var _shapes: Dictionary[BossAttack, Shape3D] = {}
## Seconds the player has been outside the area without a break
var _outside_time: float = INF

func _ready() -> void:
	super._ready()
	for attack in attacks + [charge_attack]:
		if attack != null and not has_anim(attack.anim):
			push_error("%s: no animation %s for its attacks" % [name, attack.anim])

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var inside := player_in_arena()
	_outside_time = 0.0 if inside else _outside_time + delta
	# Back in the area before it got home: the fight goes on, with no heal
	if inside and is_fighting() and state_machine.current_state.name == &"Return":
		_target = get_player()
		state_machine.change_state(&"Chase")

## True once the player has been out of the area for leave_grace seconds,
## or at once when they put on gear that calms enemies (the Halo)
func player_gone() -> bool:
	return get_player() == null or player_calms_enemies() or _outside_time >= leave_grace

## The fight (boss bar, music) lasts through the grace time outside the area
func holds_player() -> bool:
	return not player_gone()

func can_notice_target() -> bool:
	return is_alive() and player_in_arena() and super.can_notice_target()

## Walks home when the player leaves the area
func can_leash() -> bool:
	return true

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

func start_charge_cooldown() -> void:
	_charge_wait = charge_cooldown * (enrage_rest_scale if is_enraged() else 1.0)

## Faster the farther away the player is, up to rush_speed
func chase_speed(distance: float) -> float:
	var walk := stats.get_stat(StatNames.MOVE_SPEED)
	var span := maxf(rush_distance - attack_range, 0.1)
	return lerpf(walk, maxf(rush_speed, walk), clampf((distance - attack_range) / span, 0.0, 1.0))

## Melee attacks unlocked at the current health
func available_attacks() -> Array[BossAttack]:
	var unlocked: Array[BossAttack] = []
	for attack in attacks:
		if attack != null and stats.current_health <= attack.unlock_health:
			unlocked.append(attack)
	return unlocked

func has_melee_attacks() -> bool:
	return not available_attacks().is_empty()

## Picks the attack that suits the moment and loads it. Does nothing if none is unlocked
func choose_melee_attack() -> void:
	var unlocked := available_attacks()
	if unlocked.is_empty():
		return
	var distance := distance_to_player()
	var fits: Array[BossAttack] = []
	for attack in unlocked:
		if distance >= attack.min_distance and distance <= attack.max_distance:
			fits.append(attack)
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

## Loads an attack's clip, timing, damage and hit area onto the boss and its hitbox
func use_attack(attack: BossAttack) -> void:
	current_attack = attack
	_last_attack = attack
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

## Whether to chain another attack now, after combo_count chained so far
func wants_combo(combo_count: int) -> bool:
	if combo_count >= max_combo or distance_to_player() > attack_range:
		return false
	return randf() < combo_chance * pow(0.5, combo_count)

func wants_charge(distance: float) -> bool:
	if charge_attack == null or not can_charge():
		return false
	if stats.current_health > charge_attack.unlock_health:
		return false
	return distance >= charge_min_range and distance <= charge_range

## State the chase switches to when wants_charge says to close the gap
func gap_closer() -> StringName:
	return &"Charge"

## Called as an attack's hit window opens, for effects like dust where it lands
func on_strike(_attack: BossAttack) -> void:
	pass

## Seconds the charge braces before running; shorter while enraged
func charge_brace_time() -> float:
	return charge_attack.hit_start / attack_rate()

## Seconds the charge runs after its brace
func charge_run_time() -> float:
	return maxf(charge_attack.hit_end - charge_attack.hit_start, 0.0)

## Metres the charge's front edge covers: the run plus the hit area ahead of the body
func charge_lane_length() -> float:
	return charge_speed * charge_run_time() + charge_attack.near_edge + charge_attack.length

## Metres from the charge's start within which it can still be blocked or parried
func charge_parry_distance() -> float:
	return charge_lane_length() * charge_parry_reach

## True once the charge has carried charge_overshoot metres past the player
func charge_passed_player(direction: Vector3) -> bool:
	var player := get_player()
	if player == null:
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	return to_player.dot(direction) < -charge_overshoot

## Where to aim a charge: a little ahead of where the player is moving
func charge_aim() -> Vector3:
	var player := get_player() as CharacterBody3D
	if player == null:
		return global_position - global_basis.z
	var moving := player.velocity
	moving.y = 0.0
	return player.global_position + moving * charge_lead

## Restarts a clip at a new speed, even when it is already playing
func restart_anim(anim: StringName, speed: float) -> void:
	if anim_player != null and anim_player.has_animation(anim):
		anim_player.stop(true)
		anim_player.play(anim, 0.0, speed)

## Keeps attacking through hits. Only a parry staggers it.
## Hit while walking home or standing idle with the player in its area, it turns and fights again
func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	if not is_alive() or not player_in_arena():
		return
	if state_machine.current_state.name in [&"Return", &"Idle"]:
		_target = get_player()
		state_machine.change_state(&"Chase")

func _on_died() -> void:
	super._on_died()
	if enemy_id != &"":
		Missions.defeated(enemy_id)
	_remove_defeat_nodes()
	beaten.emit()

## Used by WorldState when loading a game where this boss was already beaten
func remove_beaten() -> void:
	_remove_defeat_nodes()
	queue_free()

func _remove_defeat_nodes() -> void:
	for node in removed_on_defeat:
		if is_instance_valid(node):
			node.queue_free()

func _player_flanks() -> bool:
	var player := get_player()
	if player == null:
		return false
	var toward := player.global_position - global_position
	toward.y = 0.0
	if toward.length_squared() < 0.01:
		return false
	return rad_to_deg((-global_basis.z).angle_to(toward.normalized())) > FLANK_ANGLE

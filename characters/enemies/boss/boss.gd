class_name Boss

extends Enemy

## Name shown above the boss health bar
@export var boss_title: String = "Enma, King of Jigoku"
## Area the boss guards. The boss bar shows while the player is inside it and the boss is fighting
@export var arena: Area3D
## Flat damage taken off every hit, so stronger weapons matter (at least 15% always gets through)
@export var armor: float = 0.0
## Plays over the area's music while the boss fights and the player is in its arena
@export var fight_music: AudioStream
@export var fight_music_volume_db: float = 0.0

@export_group("Victory Heal")
## Health the boss gets back when it kills the player
@export var victory_heal: float = 40.0
## After killing the player it keeps healing this much every victory_regen_interval seconds,
## until the player hits it again. 0 turns this off
@export var victory_regen_amount: float = 2.0
@export var victory_regen_interval: float = 5.0

@export_group("Rest Heal")
## Seconds without being hurt before it starts healing on its own. 0 turns this off
@export var rest_heal_delay: float = 0.0
## Health it gets back every rest_heal_interval seconds once rest_heal_delay has passed
@export var rest_heal_amount: float = 2.0
@export var rest_heal_interval: float = 10.0

@export_group("Scratch")
@export var scratch_duration: float = 1.0
@export var scratch_hit_start: float = 0.4
@export var scratch_hit_end: float = 0.6
@export_group("Uppercut")
@export var upper_duration: float = 1.2
@export var upper_hit_start: float = 0.5
@export var upper_hit_end: float = 0.7
@export_group("Charge")
@export var charge_range: float = 6.0
@export var charge_cooldown: float = 5.0
@export var charge_speed: float = 5.0
@export var charge_duration: float = 0.92
@export var charge_hit_start: float = 0.3
@export var charge_hit_end: float = 0.8
@export_group("Retreat")
@export var hits_before_retreat: int = 3
@export var retreat_duration: float = 2.0
@export var retreat_speed: float = 4.0

var _hits_since_retreat: int = 0
var _use_upper_next: bool = false
var _charge_wait: float = 0.0
## Shows the player where each attack will land
var marker: DangerMarker
var _victory_regen: bool = false
var _victory_regen_wait: float = 0.0
var _since_hurt: float = 0.0
var _rest_heal_wait: float = 0.0
var _music_playing: bool = false

## The killing blow counts as this boss's when it came from within this many metres of it
const KILL_CREDIT_RANGE := 5.0

func _ready() -> void:
	super._ready()
	hurtbox.armor = armor
	marker = DangerMarker.new()
	marker.name = &"DangerMarker"
	add_child(marker)
	hurtbox.hit_received.connect(_on_struck)
	_watch_player_death.call_deferred()

func _watch_player_death() -> void:
	var player := get_player() as Player
	if player != null and not player.stats.died.is_connected(_on_player_died):
		player.stats.died.connect(_on_player_died)

## Killing the player heals the boss, and it keeps healing until the player hits it again
func _on_player_died() -> void:
	var player := get_player() as Player
	if player == null or not is_alive():
		return
	if horizontal_distance_to(player.hurtbox.last_hit_from) > KILL_CREDIT_RANGE:
		return
	stats.heal(victory_heal)
	_victory_regen = true
	_victory_regen_wait = 0.0
	print("%s won and healed to %s HP" % [name, stats.current_health])

func _on_struck(_damage: float) -> void:
	_victory_regen = false
	_since_hurt = 0.0
	_rest_heal_wait = 0.0

## Once it has gone rest_heal_delay seconds without being hurt, heals rest_heal_amount
## every rest_heal_interval seconds
func _update_rest_heal(delta: float) -> void:
	if rest_heal_delay <= 0.0 or not is_alive():
		return
	_since_hurt += delta
	if _since_hurt < rest_heal_delay or stats.current_health >= stats.get_stat(StatNames.MAX_HEALTH):
		_rest_heal_wait = 0.0
		return
	_rest_heal_wait += delta
	if _rest_heal_wait >= rest_heal_interval:
		_rest_heal_wait -= rest_heal_interval
		stats.heal(rest_heal_amount)

func _update_victory_regen(delta: float) -> void:
	if not _victory_regen or victory_regen_amount <= 0.0 or not is_alive():
		return
	_victory_regen_wait += delta
	if _victory_regen_wait >= victory_regen_interval:
		_victory_regen_wait -= victory_regen_interval
		stats.heal(victory_regen_amount)

func choose_melee_attack() -> void:
	if _use_upper_next:
		attack_anim = &"attackUpperpunch"
		attack_duration = upper_duration
		attack_hit_start = upper_hit_start
		attack_hit_end = upper_hit_end
	else:
		attack_anim = &"attackScratch"
		attack_duration = scratch_duration
		attack_hit_start = scratch_hit_start
		attack_hit_end = scratch_hit_end
	_use_upper_next = not _use_upper_next
	
func can_leash() -> bool:
	return false

## False while the player wears the Halo, so the boss leaves them alone and walks home
func player_in_arena() -> bool:
	var player := get_player()
	if player == null or player_calms_enemies():
		return false
	return arena == null or arena.overlaps_body(player)

## True while the player is in this boss's fight, so its bar and fight music show
func holds_player() -> bool:
	return player_in_arena()

## True while the boss is in a fight, so the boss bar shows. Bosses that sleep override this
func is_fighting() -> bool:
	return is_alive()

## True while the player holds their guard up, so bosses can pick attacks that break it
func player_is_blocking() -> bool:
	var player := get_player() as Player
	return player != null and player.is_blocking

func can_target_escorts() -> bool:
	return false
	
func _physics_process(delta: float) -> void:
	_charge_wait = maxf(_charge_wait - delta, 0.0)
	_update_victory_regen(delta)
	_update_rest_heal(delta)
	_update_fight_music()

## Starts fight_music when the fight is on with the player in the arena, and hands the
## area's music back when they leave or the boss falls
func _update_fight_music() -> void:
	if fight_music == null:
		return
	var wanted := is_fighting() and holds_player()
	if wanted == _music_playing:
		return
	var music := get_tree().get_first_node_in_group(&"biome_music")
	if music == null:
		return
	_music_playing = wanted
	if wanted:
		music.play_override(fight_music, fight_music_volume_db)
	else:
		music.clear_override()

func _exit_tree() -> void:
	if _music_playing:
		_music_playing = false
		var music := get_tree().get_first_node_in_group(&"biome_music")
		if music != null:
			music.clear_override()

func can_charge() -> bool:
	return _charge_wait <= 0.0

func start_charge_cooldown() -> void:
	_charge_wait = charge_cooldown
	
func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	if not is_alive() or state_machine.current_state.name == &"Stunned":
		return
	_hits_since_retreat += 1
	if _hits_since_retreat >= hits_before_retreat:
		_hits_since_retreat = 0
		state_machine.change_state(&"Retreat")

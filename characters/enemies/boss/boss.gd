class_name Boss

extends Enemy

const EDGE_SLACK := 0.5

## Name shown above the boss health bar
@export var boss_title: String = "Enma, King of Jigoku"
## Area the boss guards. The boss bar shows while the player is inside it and the boss is fighting
@export var arena: Area3D
## Seconds the player can stay outside the area before the boss gives up the fight and resets,
## so stepping over the edge (dodging, being chased) doesn't reset it
@export var leave_grace: float = 3.0
## Flat damage taken off every hit, so stronger weapons matter (at least 15% always gets through)
@export var armor: float = 0.0
## Plays over the area's music while the boss fights and the player is in its arena
@export var fight_music: AudioStream
@export var fight_music_volume_db: float = 0.0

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
var _spawn: Transform3D
var _since_hurt: float = 0.0
var _rest_heal_wait: float = 0.0
var _music_playing: bool = false
## Seconds the player has been outside the area without a break
var _outside_time: float = INF

func _ready() -> void:
	super._ready()
	hurtbox.armor = armor
	_spawn = global_transform
	marker = DangerMarker.new()
	marker.name = &"DangerMarker"
	add_child(marker)
	hurtbox.hit_received.connect(_on_struck)
	_watch_player_respawn.call_deferred()

func _watch_player_respawn() -> void:
	var player := get_player() as Player
	if player != null and not player.respawned.is_connected(reset_fight):
		player.respawned.connect(reset_fight)
		player.stats.died.connect(_on_player_died)

func _on_player_died() -> void:
	if not is_alive():
		return
	_target = null
	hitbox.deactivate()
	marker.hide_marker()
	state_machine.change_state(&"Idle")

func reset_fight() -> void:
	if not is_alive():
		return
	global_transform = _spawn
	velocity = Vector3.ZERO
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	_target = null
	_hits_since_retreat = 0
	_use_upper_next = false
	_charge_wait = 0.0
	_since_hurt = 0.0
	_rest_heal_wait = 0.0
	hitbox.deactivate()
	marker.hide_marker()
	state_machine.change_state(&"Idle")

func give_up_chase() -> void:
	reset_fight()

func _on_struck(_damage: float) -> void:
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

## False while the player wears the Halo, so the boss leaves them alone and resets
func player_in_arena() -> bool:
	var player := get_player()
	if player == null or player_calms_enemies():
		return false
	if arena == null:
		return true
	var center := player.global_position + Vector3.UP
	var slack := 0.0 if state_machine.current_state.name == &"Idle" else EDGE_SLACK
	for child in arena.get_children():
		var shape := child as CollisionShape3D
		if shape != null and _shape_holds(shape, center, slack):
			return true
	return false

func _shape_holds(shape: CollisionShape3D, point: Vector3, slack: float) -> bool:
	var local := shape.global_transform.affine_inverse() * point
	if shape.shape is CylinderShape3D:
		var cylinder := shape.shape as CylinderShape3D
		return Vector2(local.x, local.z).length() <= cylinder.radius + slack and absf(local.y) <= cylinder.height / 2.0
	if shape.shape is BoxShape3D:
		var half := (shape.shape as BoxShape3D).size / 2.0
		return absf(local.x) <= half.x + slack and absf(local.y) <= half.y and absf(local.z) <= half.z + slack
	return false

func can_notice_target() -> bool:
	if arena == null:
		return super.can_notice_target()
	if not player_in_arena() or player_is_down():
		return false
	_target = get_player()
	return true

## True once the player has been out of the area for leave_grace seconds,
## or at once when they put on gear that calms enemies (the Halo)
func player_gone() -> bool:
	return get_player() == null or player_calms_enemies() or _outside_time >= leave_grace

## True while the player is in this boss's fight, so its bar and fight music show.
## The fight lasts through the grace time outside the area, but an idle boss holds the
## player only while they are inside it
func holds_player() -> bool:
	if state_machine.current_state.name == &"Idle":
		return player_in_arena()
	return not player_gone()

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
	_outside_time = 0.0 if player_in_arena() else _outside_time + delta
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
	
func _on_hit_received(_damage: float) -> void:
	if not is_alive() or state_machine.current_state.name == &"Stunned":
		return
	_hits_since_retreat += 1
	if _hits_since_retreat >= hits_before_retreat:
		_hits_since_retreat = 0
		state_machine.change_state(&"Retreat")

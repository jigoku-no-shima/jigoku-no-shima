## The Cedar Spirit, boss of the forest.
## Unlocks harder attacks as its health drops and cycles through every attack it has unlocked:
## scratch always, stomp at stomp_unlock_health or lower, upper punch at upper_unlock_health or lower.
## When the player hides behind a shield it switches to the stomp or upper punch, which break guards.
## Only fights while the player is inside arena (Boss.arena), and slowly heals if the player stops hurting it.
class_name CedarBoss
extends Boss

const SCRATCH := &"attackScratch"
const STOMP := &"attackStomp"
const UPPER := &"attackUpperpunch"
## Seconds the stomp's marker stays after the foot lands
const STOMP_MARK_LINGER := 0.2

@onready var hitbox_shape: CollisionShape3D = $HitboxComponent/CollisionShape3D

const BEATEN_BY := &"sticky_situation"
## Id missions use for this boss. It only fights while a mission says to defeat it
@export var enemy_id: StringName = &"cedar"

@export_group("Dialogue")
@export var speaker_name: String = "Cedar"
## Said when talked to before any mission brings him an offering, one per visit.
## After the last one he keeps repeating it
@export var dormant_lines: Array[String] = [
	"Uhh? I don't know you. My problem is with the villagers. I suggest you leave now.",
	"LEAVE NOW!",
	"LEAVE ME ALONE, DRIFTWOOD!",
	"You're really starting to get under my roots.",
	"Can't you see I'm busy!",
	"Okay, now you're just starting to get annoying.",
	"Bro...",
	"Seriously?",
	"Come on, man, just leave me alone.",
	"Look, you don't understand. The villagers are keeping a secret from you. If you knew, you would feel the same way I do. I wasn't always like this. I used to be happy until I discovered the truth behind this island. It just isn't fair...",
	"Sup",
]
## Said when a mission step is to talk to him, then the player replies and he wakes up angry
@export_multiline var offering_line: String = "Oooooo, Tree Sap for me!? Thank you!"
@export var offering_reply: String = "Yeah, it's so tasty"
@export_multiline var angry_line: String = "Ewwwww, this is so nasty! You will pay for this!"

## Playback speed of every attack clip; all attack times are divided by it
@export var attack_speed: float = 1.0

@export_group("Scratch Damage")
@export var scratch_damage: float = 30.0

@export_group("Stomp")
## Health at or below which the stomp joins the attack cycle
@export var stomp_unlock_health: float = 50.0
@export var stomp_damage: float = 20.0
## Ground ring the stomp hits. The player avoids it by being in the air at impact
@export var stomp_radius: float = 8.0
@export var stomp_duration: float = 2.42
## Seconds into the animation when the foot hits the ground
@export var stomp_impact_time: float = 1.65

@export_group("Upper Punch")
## Health at or below which the upper punch joins the attack cycle
@export var upper_unlock_health: float = 40.0
@export var upper_damage: float = 60.0
## Ignores blocking and can't be parried
@export var upper_unblockable: bool = true

@export_group("Regeneration")
## Seconds without taking damage before it starts healing
@export var regen_delay: float = 60.0
@export var regen_amount: float = 2.0
## Seconds between each heal
@export var regen_interval: float = 5.0

var _attack_index: int = 0
var _since_damaged: float = 0.0
var _regen_wait: float = 0.0
# Conversation in progress: each page is [text, button]
var _talk_pages: Array = []
var _talk_page: int = 0
var _talk_player: Player
var _talk_wakes: bool = false
# Visits so far before the offering, to pick the next dormant line
var _dormant_talks: int = 0

func _ready() -> void:
	super._ready()
	# Remembers how many times the player has bothered him
	Save.register("cedar_spirit", self)
	_leave_if_beaten.call_deferred()

func _leave_if_beaten() -> void:
	if Missions.is_done(BEATEN_BY):
		queue_free()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Player attacks pass through him until he wakes up
	var awake := is_awake()
	if hurtbox.monitorable != awake:
		hurtbox.monitorable = awake
	if awake:
		_update_regen(delta)
	if awake and player_in_arena() and state_machine.current_state.name == &"Return":
		state_machine.change_state(&"Chase")

## Fighting only while a mission step says to defeat him
func is_awake() -> bool:
	return is_alive() and _current_step_kind() == MissionStep.Kind.DEFEAT

func is_fighting() -> bool:
	return is_awake()

func _current_step_kind() -> int:
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step != null and step.target == enemy_id:
			return step.kind
	return -1

func can_be_locked_on() -> bool:
	return is_awake()

## Can be talked to while dormant
func is_interactable() -> bool:
	return is_alive() and not is_awake() and _talk_player == null

func start_dialogue(player: Player) -> void:
	if not is_interactable() or Dialogue.active:
		return
	_talk_player = player
	_talk_wakes = _current_step_kind() == MissionStep.Kind.TALK
	if _talk_wakes:
		_talk_pages = [[offering_line, offering_reply], [angry_line, "..."]]
	else:
		_talk_pages = [[_next_dormant_line(), "Goodbye"]]
	_talk_page = 0
	player.enter_dialogue()
	_show_talk_page()

func _show_talk_page() -> void:
	var page: Array = _talk_pages[_talk_page]
	var options: Array[String] = [page[1]]
	Dialogue.choice_made.connect(_on_talk_choice, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(page[0], options, speaker_name)

func _on_talk_choice(_index: int) -> void:
	_talk_page += 1
	if _talk_page < _talk_pages.size():
		_show_talk_page()
		return
	var player := _talk_player
	_talk_player = null
	player.exit_dialogue()
	if _talk_wakes:
		# Moves the mission on to defeating him, which wakes him up
		Missions.talked_to(enemy_id)
		_target = player
		state_machine.change_state(&"Alert")

## Each visit before the offering gets the next line, then the last one forever
func _next_dormant_line() -> String:
	if dormant_lines.is_empty():
		return "..."
	var line := dormant_lines[mini(_dormant_talks, dormant_lines.size() - 1)]
	_dormant_talks += 1
	return line

func save_state() -> Dictionary:
	return {"dormant_talks": _dormant_talks}

func load_state(data: Dictionary) -> void:
	_dormant_talks = int(data.get("dormant_talks", 0))

func _on_died() -> void:
	super._on_died()
	Missions.defeated(enemy_id)

## Attacks unlocked at the current health, in the order they take turns
func available_attacks() -> Array[StringName]:
	var health := stats.current_health
	var attacks: Array[StringName] = [SCRATCH]
	if health <= stomp_unlock_health:
		attacks.append(STOMP)
	if health <= upper_unlock_health:
		attacks.append(UPPER)
	return attacks

func choose_melee_attack() -> void:
	var attacks := available_attacks()
	attack_anim = attacks[_attack_index % attacks.size()]
	_attack_index += 1
	# A raised guard gets a guard breaker when one is unlocked
	if player_is_blocking() and attacks.size() > 1 and attack_anim == SCRATCH:
		attack_anim = attacks[1 + randi() % (attacks.size() - 1)]
	hitbox.unblockable = false
	match attack_anim:
		STOMP:
			attack_duration = stomp_duration / attack_speed
			# No hitbox window. The stomp hits through stomp() at impact
			attack_hit_start = INF
			attack_hit_end = INF
		UPPER:
			attack_duration = upper_duration / attack_speed
			attack_hit_start = upper_hit_start / attack_speed
			attack_hit_end = upper_hit_end / attack_speed
			hitbox.damage_override = upper_damage
			hitbox.unblockable = upper_unblockable
		_:
			attack_duration = scratch_duration / attack_speed
			attack_hit_start = scratch_hit_start / attack_speed
			attack_hit_end = scratch_hit_end / attack_speed
			hitbox.damage_override = scratch_damage

## Seconds into the stomp, at attack_speed, when the foot lands
func stomp_time() -> float:
	return stomp_impact_time / attack_speed

func is_stomping() -> bool:
	return attack_anim == STOMP

## Ground slam. Hits a grounded player in range, and blocking doesn't help, only jumping
func stomp() -> void:
	var player := get_player() as Player
	if player == null or not player.is_on_floor() or player_calms_enemies():
		return
	if horizontal_distance_to(player.global_position) > stomp_radius:
		return
	if absf(player.global_position.y - global_position.y) > 3.0:
		return
	player.hurtbox.take_hit(stomp_damage, global_position, true)

## Roots bursting from the ground around him as the stomp lands. Visual only
func burst_roots() -> void:
	RootBurst.spawn(get_parent(), global_position, stomp_radius, _self_and_player())

## Danger marker for the attack just chosen: the stomp's ring, or the hitbox box
func show_attack_marker() -> void:
	if is_stomping():
		marker.show_circle(0.0, stomp_radius, stomp_time(), stomp_time() + STOMP_MARK_LINGER)
	else:
		marker.show_box_shape(hitbox_shape, attack_hit_start, attack_hit_end)

func can_notice_target() -> bool:
	return is_awake() and player_in_arena() and super.can_notice_target()

func can_leash() -> bool:
	return true

func can_target_escorts() -> bool:
	return false

## Keeps attacking through hits, like the world boss. Only a parry staggers it
func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	_since_damaged = 0.0
	_regen_wait = 0.0

func _update_regen(delta: float) -> void:
	if not is_alive():
		return
	_since_damaged += delta
	if _since_damaged < regen_delay or stats.current_health >= stats.get_stat(StatNames.MAX_HEALTH):
		_regen_wait = 0.0
		return
	_regen_wait += delta
	if _regen_wait >= regen_interval:
		_regen_wait -= regen_interval
		stats.heal(regen_amount)

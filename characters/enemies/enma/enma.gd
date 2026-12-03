## Enma, King of Jigoku: the final boss, fought on the summit arena.
## Belly flops onto the player after lunging in, and stomps a wide ring around himself that
## only a jump clears; both hit hard and can't be blocked. From range he leaps to land beside
## the player, then goes straight into an attack from the new angle.
## Heals regen_amount every regen_interval seconds he goes without being hurt,
## and victory_heal every time the player dies.
## Waits on his throne, untouchable, until the player talks to him. His speech starts the
## mission story_mission, whose Defeat step wakes him and starts the fight.
class_name EnmaBoss
extends ArenaBoss

@export_group("Talk")
@export var speaker_name: String = "Enma"
## Mission his speech starts. He fights while its step to defeat him is current
@export var story_mission: StringName = &"jigoku_no_shima"
## His speech, one page each. Fit each page in the dialogue box
@export_multiline var speech: Array[String] = []
## Button under each page of speech. Pages past the end of this list get "..."
@export var speech_replies: Array[String] = []

@export_group("Leap")
## Jump that lands beside the player. hit_start and hit_end are the landing's hit window
## (touchdown), and the area is the landing hit around his feet
@export var leap_attack: BossAttack
## Seconds into the leap clip when his feet leave the ground
@export var leap_takeoff: float = 1.1
## Seconds after landing before he attacks or chases
@export var leap_recovery: float = 0.2
@export var leap_cooldown: float = 7.0
## Closest and farthest the player can be for him to leap
@export var leap_min_range: float = 7.0
@export var leap_max_range: float = 24.0
## Metres to the side of the player he lands, so he comes down beside them, not on top
@export var leap_side_offset: float = 3.5
## Farthest from the arena's centre he lands, so he never jumps into the lava
@export var leap_max_from_center: float = 10.0

@export_group("Regeneration")
## Health he gets back every regen_interval seconds without being hurt
@export var regen_amount: float = 2.0
@export var regen_interval: float = 15.0

var _leap_wait: float = 0.0
var _regen_wait: float = 0.0
var _talk_player: Player
var _talk_page: int = 0

func _ready() -> void:
	super._ready()
	if leap_attack != null and not has_anim(leap_attack.anim):
		push_error("%s: no animation %s for its leap" % [name, leap_attack.anim])

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Player attacks pass through him until he wakes up
	var awake := is_awake()
	if hurtbox.monitorable != awake:
		hurtbox.monitorable = awake
	if not awake:
		return
	_leap_wait = maxf(_leap_wait - delta, 0.0)
	_update_regen(delta)

## Fighting only while the story mission says to defeat him
func is_awake() -> bool:
	if not is_alive():
		return false
	var step := Missions.current_step(story_mission)
	return step != null and step.kind == MissionStep.Kind.DEFEAT and step.target == enemy_id

func is_fighting() -> bool:
	return is_awake()

func can_notice_target() -> bool:
	return is_awake() and super.can_notice_target()

func can_be_locked_on() -> bool:
	return is_awake()

## Talkable on his throne until his speech has started the fight
func is_interactable() -> bool:
	return is_alive() and not is_awake() and _talk_player == null and not Missions.is_done(story_mission)

func start_dialogue(player: Player) -> void:
	if not is_interactable() or Dialogue.active or speech.is_empty():
		return
	_talk_player = player
	_talk_page = 0
	player.enter_dialogue()
	_show_talk_page()

func _show_talk_page() -> void:
	var reply := speech_replies[_talk_page] if _talk_page < speech_replies.size() else "..."
	var options: Array[String] = [reply]
	Dialogue.choice_made.connect(_on_talk_choice, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(speech[_talk_page], options, speaker_name)

func _on_talk_choice(_index: int) -> void:
	_talk_page += 1
	if _talk_page < speech.size():
		_show_talk_page()
		return
	var player := _talk_player
	_talk_player = null
	player.exit_dialogue()
	# The mission's Defeat step wakes him, and he goes straight for the player
	Missions.talked_to(enemy_id)
	Missions.start(story_mission)
	_target = player
	state_machine.change_state(&"Alert")

func _update_regen(delta: float) -> void:
	if not is_alive():
		return
	_regen_wait += delta
	if _regen_wait >= regen_interval:
		_regen_wait -= regen_interval
		stats.heal(regen_amount)

func _on_struck(damage: float) -> void:
	super._on_struck(damage)
	_regen_wait = 0.0

## Every death of the player heals him, wherever it happened
func _on_player_died() -> void:
	if not is_alive():
		return
	stats.heal(victory_heal)
	print("%s healed to %s HP as the player fell" % [name, stats.current_health])

func gap_closer() -> StringName:
	return &"Leap"

func wants_charge(distance: float) -> bool:
	if leap_attack == null or _leap_wait > 0.0:
		return false
	if stats.current_health > leap_attack.unlock_health:
		return false
	return distance >= leap_min_range and distance <= leap_max_range

func start_leap_cooldown() -> void:
	_leap_wait = leap_cooldown * (enrage_rest_scale if is_enraged() else 1.0)

## Seconds into the leap, at its pace, when he takes off
func leap_takeoff_time() -> float:
	return leap_takeoff / current_pace

## Where to land: beside the player, on whichever side keeps him well inside the arena
func leap_target() -> Vector3:
	var player := get_player()
	if player == null:
		return global_position
	var across := player.global_position - global_position
	across.y = 0.0
	var side := Vector3(-across.z, 0.0, across.x).normalized() * leap_side_offset
	if randf() < 0.5:
		side = -side
	var center := arena_center()
	var best := _inside_arena(player.global_position + side, center)
	var other := _inside_arena(player.global_position - side, center)
	if best.distance_to(player.global_position + side) > other.distance_to(player.global_position - side):
		best = other
	best.y = global_position.y
	return best

## Middle of the arena's floor, or his own spot without an arena
func arena_center() -> Vector3:
	if arena == null:
		return global_position
	for child in arena.get_children():
		if child is CollisionShape3D:
			return (child as CollisionShape3D).global_position
	return arena.global_position

func _inside_arena(spot: Vector3, center: Vector3) -> Vector3:
	var off := spot - center
	off.y = 0.0
	if off.length() > leap_max_from_center:
		off = off.normalized() * leap_max_from_center
	return Vector3(center.x + off.x, spot.y, center.z + off.z)

## Dust and earth thrown up where a flop, stomp or landing hits the ground
func on_strike(attack: BossAttack) -> void:
	var ahead := attack.center_ahead if attack.area == BossAttack.Area.CIRCLE else attack.near_edge + attack.length / 2.0
	var size := attack.radius if attack.area == BossAttack.Area.CIRCLE else attack.width / 2.0
	var at := global_position - global_basis.z * ahead
	GroundBurst.spawn(get_parent(), at, size, size * 0.5 if attack.area == BossAttack.Area.CIRCLE else 0.0, 2.0)

## The Cedar Spirit, boss of the forest.
## Outside a fight he sits with his arms round his sapling and the trees round him sway with his breath.
## Fights in three phases, each with its own attacks, drawn so none comes twice in a row:
## slow branches and roots, then thorns that take the edge of the arena at phase_two_health,
## then an open chest at phase_three_health, whose heart takes more damage from the front.
## His ground attacks are CedarStrikes: what the marker shows is what hits.
## When the player hides behind a shield it switches to an attack that breaks guards.
## Only fights while the player is inside arena (Boss.arena), resets once they stay out of it for leave_grace,
## and slowly heals if the player stops hurting it.
class_name CedarBoss
extends Boss

const SCRATCH := &"attackScratch"
const STOMP := &"attackStomp"
const UPPER := &"attackUpperpunch"
## Seconds the stomp's marker stays after the foot lands
const STOMP_MARK_LINGER := 0.2
const BODY_LAYER := 2
const ROOT_RUN := &"rootRun"
const ROOT_CHASE := &"rootChase"
const THORN_FAN := &"thornFan"
const GALE := &"gale"
const LUNGE := &"lunge"
const PULSE := &"pulse"
const FIXED_PACES := {ROOT_CHASE: 1.0, LUNGE: 1.0, GALE: 1.0, PULSE: 1.0}
const LATE_WARNINGS := {SCRATCH: [1.0, 0.84], UPPER: [1.55, 0.88], PULSE: [1.7, 0.76], LUNGE: [0.92, 0.74]}
const SAPLING_ROOM := 1.8
const SAPLING_LANE := 1.3
const CLIPS := {ROOT_RUN: &"plant", ROOT_CHASE: &"plant", THORN_FAN: &"plant"}
const NEAR_ATTACKS: Array[Array] = [[SCRATCH, STOMP, ROOT_CHASE, ROOT_RUN], [GALE, SCRATCH, UPPER, STOMP, THORN_FAN], [PULSE, SCRATCH, UPPER, LUNGE, THORN_FAN]]
const FAR_ATTACKS: Array[Array] = [[ROOT_RUN, ROOT_CHASE], [THORN_FAN, ROOT_CHASE], [LUNGE, THORN_FAN]]
const GUARD_BREAKERS: Array[StringName] = [STOMP, UPPER, PULSE, ROOT_CHASE]
const LUNGE_BOX := 3.7
const FARTHEST := {ROOT_RUN: 11.0, THORN_FAN: 10.0, LUNGE: 9.5}
const HEART_ANGLE := 65.0
const ENTRANCE := 9.9
const CRACKS: Array[float] = [1.4, 1.87, 2.35]
const CRUSH_AT := 2.62
const OPENS_HAND := 3.5
const SAP_FALLS := 2.86
const LEAN_AT := 7.9
const PULLS: Array[float] = [4.2, 6.15]
const UPROOTS: Array[float] = [5.15, 7.05]
const LANDS: Array[float] = [6.0, 7.8]
const WALL_AT := 8.3
const CLOSE_LENS := 40.0
const FIST_FROM := Vector3(-0.25, 2.65, -3.35)
const FIST_AT := Vector3(0.42, 2.52, -1.55)
const Look := preload("res://characters/enemies/cedar/cedar_look.gd")
const Life := preload("res://characters/enemies/boss/boss_life.gd")
const Turns := preload("res://characters/enemies/boss/boss_steps.gd")
const LOOMS := deg_to_rad(9.0)
const Trees := preload("res://characters/enemies/cedar/cedar_trees.gd")
const Ending := preload("res://characters/enemies/cedar/cedar_ending.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const RootField := preload("res://characters/enemies/cedar/root_field.gd")
const Care := preload("res://characters/enemies/cedar/cedar_care.gd")
const Rooted := preload("res://characters/enemies/cedar/cedar_rooted.gd")
const Gift := preload("res://characters/enemies/cedar/cedar_gift.gd")
const Steps := preload("res://characters/enemies/cedar/cedar_steps.gd")
const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const Ooze := preload("res://characters/enemies/cedar/sap_ooze.gd")
const Debris := preload("res://systems/combat/debris.gd")
const CLAY := Color(0.5, 0.27, 0.17)
const SHARD := Vector3(0.09, 0.03, 0.07)
const CRACK := preload("res://assets/sfx/secrets/bottle_strain.wav")
const TASTED := 0.65
const AFTER_JAR := 3.95
const REPLANT := &"replant"
const REPLANT_PACE := 1.15
const REPLANT_AFTER := 0.1
const REPLANT_TURNS := 0.52
const REPLANT_LANDS := 1.48
const REPLANT_LENGTH := 2.7
const TURN_PACE := 230.0
const CHASE_LEADS: Array[float] = [0.35, 0.8, 0.8]
const CHASE_LOCKS := 0.5
const FASTEST_PACE := 4.8
const CHASE_APART := 0.45
const CHASE_FIRST := 1.2
const CHASE_WARNING := 0.9
const PACE_EASE := 6.0
const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const SleepingTree := preload("res://characters/enemies/cedar/cedar_tree.gd")
const TURN_SECONDS := 5.3
const ROOTING := 3.9
const SAP := Color(0.96, 0.56, 0.06)
## Gaps between his closed fingers, seen from the bone of his right hand
const SAP_WELLS: Array[Vector3] = [Vector3(-0.0108, 0.2756, -0.1098), Vector3(0.0846, 0.2802, -0.0547), Vector3(0.0370, 0.2856, -0.0840), Vector3(-0.0583, 0.2159, -0.1478), Vector3(0.1145, 0.2548, -0.0202), Vector3(0.0476, 0.2188, -0.1555), Vector3(-0.0360, 0.2483, -0.1320), Vector3(0.0618, 0.2681, -0.0737), Vector3(0.0090, 0.2773, -0.0938)]
const CLODS_LIE := 16.0
const OWN_CLIPS := preload("res://characters/enemies/cedar/cedar_clips.res")

@onready var hitbox_shape: CollisionShape3D = $HitboxComponent/CollisionShape3D

const BEATEN_BY := &"sticky_situation"

@export_group("Dialogue")
@export var speaker_name: String = "Cedar"
## Said when talked to before any mission brings him an offering, one per visit.
## After the last one he keeps repeating it
@export var dormant_lines: Array[String] = [
	"Uhh? I don't know you. My problem is with the villagers. I suggest you leave now.",
	"Everyone else was sent here for something. Me? I never did anything.",
	"LEAVE NOW!",
	"LEAVE ME ALONE, DRIFTWOOD!",
	"You're really starting to get under my roots.",
	"Can't you see I'm busy!",
	"Okay, now you're just starting to get annoying.",
	"You again...",
	"Seriously?",
	"Please. Just leave me alone.",
	"Look, you don't understand. The villagers are keeping a secret from you. If you knew, you would feel the same way I do. I wasn't always like this. I used to be happy until I discovered the truth behind this island. It just isn't fair...",
	"Go. Leave me with my trees.",
]
## Said when a mission step is to talk to him, then the player replies and he wakes up angry
@export_multiline var offering_line: String = "Oooooo, Tree Sap for me!? Thank you!"
@export var offering_reply: String = "Yeah, it's so tasty"
@export_multiline var angry_line: String = "Ewwwww, this is so nasty! You will pay for this!"

## Playback speed of attack clips; their attack times are divided by it. Attacks in FIXED_PACES ignore it
@export var attack_speed: float = 1.0

@export_group("Scratch Damage")
@export var scratch_damage: float = 30.0

@export_group("Phases")
@export var phase_two_health: float = 175.0
@export var phase_three_health: float = 90.0
@export var move_speeds: PackedFloat32Array = [3.5, 3.9, 5.0]
@export var paces: PackedFloat32Array = [1.0, 1.0, 1.0]
@export var rests: PackedFloat32Array = [0.9, 0.75, 0.55]
@export var far_waits: PackedFloat32Array = [1.3, 1.1, 0.8]
@export var far_distance: float = 4.6
@export var thorns_inner: float = 7.6
@export var thorns_outer: float = 10.0
@export var thorns_damage: float = 8.0
@export var heart_multiplier: float = 1.4
@export var open_heart_multiplier: float = 2.0

@export_group("Roots")
@export var root_run_damage: float = 25.0
@export var root_chase_damage: float = 18.0
@export var thorn_fan_damage: float = 22.0
@export var strike_warning: float = 0.9

@export_group("Gale")
@export var gale_damage: float = 25.0
@export var gale_radius: float = 4.6

@export_group("Lunge")
@export var lunge_damage: float = 40.0
@export var lunge_farthest: float = 7.0

@export_group("Pulse")
@export var pulse_damage: float = 22.0
@export var pulse_inner: float = 4.0
@export var pulse_outer: float = 8.0

@export_group("Sound")
@export var crush_sound: AudioStream
@export var strain_sound: AudioStream
@export var root_sound: AudioStream = preload("res://assets/sfx/secrets/earth.tres")
@export var land_sound: AudioStream
@export var trees_sound: AudioStream
@export var leaves_sound: AudioStream
@export var thorn_sound: AudioStream
@export var tear_sound: AudioStream
@export var gale_sound: AudioStream
@export var lunge_sound: AudioStream
@export var beat_sound: AudioStream
@export var heart_hit_sound: AudioStream

@export_group("Stomp")
@export var stomp_damage: float = 20.0
## Ground ring the stomp hits. The player avoids it by being in the air at impact
@export var stomp_radius: float = 8.0
@export var stomp_duration: float = 2.42
## Seconds into the animation when the foot hits the ground
@export var stomp_impact_time: float = 1.65

@export_group("Upper Punch")
@export var upper_damage: float = 60.0
## Ignores blocking and can't be parried
@export var upper_unblockable: bool = true

@export_group("Regeneration")
## Seconds without taking damage before it starts healing
@export var regen_delay: float = 60.0
@export var regen_amount: float = 2.0
## Seconds between each heal
@export var regen_interval: float = 5.0

var phase: int = 1
var look: Look
var trees: Trees
var rooted: Rooted
## What stays of him, asleep in the map until he falls
var tree: SleepingTree
var thorns: ThornRing
var resting: float = 0.0
var heart_open: bool = false
var lunge_reach: float = 0.0
var _met := false
var _lean_tween: Tween
var _last_attack: StringName = &""
var _fresh_phase := true
var _far_for: float = 0.0
var _strikes: Array[CedarStrike] = []
var _cues: Array[Array] = []
var _turning_until: float = 0.0
var _player_pace := Vector3.ZERO
var _entrance_from: float = 0.0
var _since_damaged: float = 0.0
var _regen_wait: float = 0.0
# Conversation in progress: each page is [text, button]
var _talk_pages: Array = []
var _talk_page: int = 0
var _talk_player: Player
var _gift: Gift
var _talk_wakes: bool = false
# Visits so far before the offering, to pick the next dormant line
var _dormant_talks: int = 0

func _ready() -> void:
	_take_own_clips()
	super._ready()
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	keep_off_bodies(marker)
	look = Look.new()
	add_child(look)
	trees = Trees.new()
	add_child(trees)
	rooted = Rooted.new()
	add_child(rooted)
	add_child(Care.new())
	var steps := Steps.new()
	add_child(steps)
	Turns.on(self, look._skeleton).stepped.connect(func(side: int, _place: Vector3) -> void: steps._land(Steps.FEET[side]))
	var life: Life = Life.on(self, look._skeleton)
	life.looms = LOOMS
	play_anim(&"idle")
	# Remembers how many times the player has bothered him
	Save.register("cedar_spirit", self)
	_leave_if_beaten.call_deferred()

func _take_own_clips() -> void:
	var player := $Model.find_child("AnimationPlayer") as AnimationPlayer
	var clips := player.get_animation_library(&"").duplicate() as AnimationLibrary
	for clip in OWN_CLIPS.get_animation_list():
		clips.remove_animation(clip)
		clips.add_animation(clip, OWN_CLIPS.get_animation(clip))
	player.remove_animation_library(&"")
	player.add_animation_library(&"", clips)

func _leave_if_beaten() -> void:
	if Missions.is_done(BEATEN_BY):
		queue_free()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Player attacks pass through him until he wakes up
	var awake := is_awake()
	if hurtbox.monitorable != awake:
		hurtbox.monitorable = awake
	resting = maxf(resting - delta, 0.0)
	var player := get_player() as CharacterBody3D
	if player != null:
		_player_pace = _player_pace.lerp((player.velocity * Vector3(1.0, 0.0, 1.0)).limit_length(FASTEST_PACE), 1.0 - exp(-PACE_EASE * delta))
	if awake:
		_update_regen(delta)
		_guard_heart()
		if not _met:
			_choose_shot()

func move_toward_point(point: Vector3, speed: float) -> void:
	super.move_toward_point(_round_sapling(point), speed)

func _round_sapling(point: Vector3) -> Vector3:
	if not is_instance_valid(trees.sapling):
		return point
	var gap := (trees.sapling.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	var way := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	var away := gap.length()
	if way.length() < 0.01 or gap.dot(way) <= 0.0 or away - way.length() > SAPLING_ROOM:
		return point
	var side := gap.cross(way.normalized()).y
	if absf(side) >= SAPLING_ROOM:
		return point
	var turn := asin(minf(SAPLING_ROOM / maxf(away, 0.01), 1.0)) + maxf(1.0 - away / SAPLING_ROOM, 0.0)
	return global_position + gap.normalized().rotated(Vector3.UP, turn if side >= 0.0 else -turn) * way.length()

func keep_off_bodies(of: Node) -> void:
	for decal: Decal in of.find_children("*", "Decal", true, false):
		decal.cull_mask &= ~BODY_LAYER

func _self_and_player() -> Array[RID]:
	var exclude := super()
	if is_instance_valid(rooted):
		exclude.append_array(rooted.bodies())
	if is_instance_valid(trees) and trees.sapling is CollisionObject3D:
		exclude.append((trees.sapling as CollisionObject3D).get_rid())
	return exclude

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	if not _met:
		if anim == &"idle":
			if look != null and look.holds_sap():
				return
			super.play_anim(&"tend", blend, speed)
			return
		if has_anim(anim):
			_met = true
	super.play_anim(anim, blend, speed)

func _guard_heart() -> void:
	var player := get_player()
	var bared := phase == 3 and player != null and _faces(player.global_position, HEART_ANGLE)
	hurtbox.armor = 0.0 if bared else armor
	hurtbox.damage_multiplier = (open_heart_multiplier if heart_open else heart_multiplier) if bared else 1.0

func _faces(point: Vector3, degrees: float) -> bool:
	var toward := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	return toward.length_squared() < 0.01 or (-global_basis.z).angle_to(toward) <= deg_to_rad(degrees)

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
	if _talk_wakes:
		_gift = Gift.new()
		add_child(_gift)
		_gift.held_out.connect(_show_talk_page, CONNECT_ONE_SHOT)
		_gift.given.connect(_show_talk_page, CONNECT_ONE_SHOT)
		_gift.begin(self, player)
	else:
		_show_talk_page()

func _show_talk_page() -> void:
	var page: Array = _talk_pages[_talk_page]
	var options: Array[String] = [page[1]]
	Dialogue.choice_made.connect(_on_talk_choice, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(page[0], options, speaker_name)

func _on_talk_choice(_index: int) -> void:
	_talk_page += 1
	if _talk_page < _talk_pages.size():
		if _talk_wakes:
			_gift.go_on()
		else:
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

func pace() -> float:
	return attack_speed * paces[phase - 1]

func clip() -> StringName:
	return CLIPS.get(attack_anim, attack_anim)

func clip_pace() -> float:
	return FIXED_PACES.get(attack_anim, pace())

func warning_pace() -> float:
	return clip_pace() * (LATE_WARNINGS[attack_anim][1] if _warns_longer() else 1.0)

func _warns_longer() -> bool:
	return phase > 1 and LATE_WARNINGS.has(attack_anim)

func _when(clip_time: float) -> float:
	var slow: float = minf(clip_time, LATE_WARNINGS[attack_anim][0]) if _warns_longer() else 0.0
	return slow / warning_pace() + (clip_time - slow) / clip_pace()

func _quicken() -> void:
	anim_player.play(anim_player.current_animation, -1.0, clip_pace())

func wants_shift() -> bool:
	return (phase == 1 and stats.current_health <= phase_two_health) or (phase == 2 and stats.current_health <= phase_three_health)

func wants_far_attack(delta: float) -> bool:
	_far_for = _far_for + delta if distance_to_player() >= far_distance else 0.0
	return resting <= 0.0 and _far_for >= far_waits[phase - 1] and not _far_attacks().is_empty()

func _far_attacks() -> Array:
	var away := distance_to_player()
	return FAR_ATTACKS[phase - 1].filter(func(attack: StringName) -> bool: return away <= FARTHEST.get(attack, INF) and (attack != LUNGE or _lunge_arrives()))

func choose_melee_attack() -> void:
	var choices: Array = NEAR_ATTACKS[phase - 1].duplicate()
	if player_is_blocking():
		var breakers := choices.filter(func(attack: StringName) -> bool: return attack in GUARD_BREAKERS)
		if randf() < 0.7:
			choices = breakers
	if not _lunge_arrives():
		choices.erase(LUNGE)
	_choose(choices)

func choose_far_attack() -> void:
	_far_for = 0.0
	_choose(_far_attacks())

func _choose(choices: Array) -> void:
	if choices.size() > 1:
		choices.erase(_last_attack)
	use_attack(choices[0] if _fresh_phase else choices.pick_random())
	_fresh_phase = false

func use_attack(attack: StringName) -> void:
	attack_anim = attack
	_last_attack = attack
	hitbox.unblockable = false
	attack_hit_start = INF
	attack_hit_end = INF
	var speed := clip_pace()
	match attack:
		STOMP:
			attack_duration = stomp_duration / speed
		UPPER:
			attack_duration = _when(upper_duration)
			attack_hit_start = _when(upper_hit_start)
			attack_hit_end = _when(upper_hit_end)
			hitbox.damage_override = upper_damage
			hitbox.unblockable = upper_unblockable
		SCRATCH:
			attack_duration = _when(scratch_duration)
			attack_hit_start = _when(scratch_hit_start)
			attack_hit_end = _when(scratch_hit_end)
			hitbox.damage_override = scratch_damage
		LUNGE:
			attack_duration = _when(3.4)
			attack_hit_start = _when(1.0)
			attack_hit_end = _when(1.42)
			hitbox.damage_override = lunge_damage
		GALE:
			attack_duration = 2.5 / speed
		PULSE:
			attack_duration = _when(2.7)
		ROOT_RUN:
			attack_duration = 1.3 / speed + REPLANT_AFTER + REPLANT_LENGTH / REPLANT_PACE
		_:
			attack_duration = 3.0 / speed

func begin_attack() -> void:
	clear_strikes()
	heart_open = false
	_turning_until = 0.0
	var speed := clip_pace()
	if _warns_longer():
		_cue(_when(LATE_WARNINGS[attack_anim][0]), _quicken)
	match attack_anim:
		SCRATCH, UPPER:
			marker.show_box_shape(hitbox_shape, attack_hit_start, attack_hit_end, false, hitbox.unblockable)
		STOMP:
			marker.show_circle(0.0, stomp_radius, stomp_time(), stomp_time() + STOMP_MARK_LINGER, true, true)
		ROOT_RUN:
			var first := 1.3 / speed
			_cue(0.0, _mark_run.bind(first))
			_cue(first + REPLANT_AFTER, _replant)
			_cue(first + REPLANT_AFTER + REPLANT_TURNS, _mark_run.bind(first + REPLANT_AFTER + REPLANT_LANDS / REPLANT_PACE))
		ROOT_CHASE:
			for i in CHASE_LEADS.size():
				var lands := CHASE_FIRST + CHASE_APART * i
				_cue(lands - CHASE_WARNING, _mark_chase.bind(lands, CHASE_LEADS[i]))
		THORN_FAN:
			var opening := 1.3 / speed
			_cue(0.0, _mark_fan.bind(opening, 0.0))
			_cue(opening - 0.1, _mark_fan.bind(opening + strike_warning - 0.1, 16.0))
		GALE:
			add_strike(CedarStrike.Kind.DISC, 1.12 / speed, _here(), Vector2(gale_radius, 0.0), gale_damage, 0.0, false)
			_cue(1.1 / speed, _blow_leaves)
		PULSE:
			add_strike(CedarStrike.Kind.DISC, _when(1.06), _here(), Vector2(pulse_inner, 0.0), pulse_damage)
			add_strike(CedarStrike.Kind.RING, _when(1.76), _here(), Vector2(pulse_inner, pulse_outer), pulse_damage)
			_cue(_when(1.06) - RootField.UP, _beat.bind(pulse_inner))
			_cue(_when(1.76) - RootField.UP, _beat.bind(pulse_outer))
		LUNGE:
			var player := get_player()
			var gap := horizontal_distance_to(player.global_position) if player != null else lunge_farthest
			lunge_reach = _room_ahead(clampf(gap - 0.6, 2.0, lunge_farthest))
			marker.show_strip(4.0, 0.0, lunge_reach + LUNGE_BOX, attack_hit_start, attack_hit_end, false)
			_cue(_when(0.92), play_sound.bind(lunge_sound))
			_cue(_when(1.42), _land_lunge)
			_cue(_when(2.7), func() -> void: heart_open = false)

func _here() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, global_rotation.y), global_position)

func _aimed(point: Vector3, turn: float = 0.0) -> Transform3D:
	var toward := point - global_position
	return Transform3D(Basis(Vector3.UP, atan2(-toward.x, -toward.z) + deg_to_rad(turn)), global_position)

func _lunge_arrives() -> bool:
	var player := get_player()
	if player == null:
		return true
	var toward := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	return _room_ahead(minf(toward.length(), lunge_farthest), toward.normalized()) + LUNGE_BOX >= toward.length()

func _room_ahead(wanted: float, ahead := -global_basis.z) -> float:
	var center := arena_center()
	var most := (thorns.inner if thorns != null else thorns_outer) - 0.6
	var room := wanted
	while room > 0.0 and ((global_position + ahead * room - center) * Vector3(1.0, 0.0, 1.0)).length() > most:
		room -= 0.25
	if is_instance_valid(trees.sapling):
		var gap := (trees.sapling.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		var along := gap.dot(ahead)
		if along > 0.0 and absf(gap.cross(ahead).y) < SAPLING_LANE:
			room = minf(room, along - SAPLING_ROOM)
	return maxf(room, 0.0)

func _cue(at: float, what: Callable) -> void:
	_cues.append([at, what])

func add_strike(kind: CedarStrike.Kind, at: float, place: Transform3D, size: Vector2, damage: float, warned_at: float = 0.0, on_ground := true) -> CedarStrike:
	var strike := CedarStrike.new()
	strike.kind = kind
	strike.at = at
	strike.place = place
	strike.size = size
	strike.damage = damage
	strike.on_ground = on_ground
	strike.marker = Node3D.new()
	strike.marker.top_level = true
	add_child(strike.marker)
	strike.marker.global_transform = place
	var mark: DangerMarker = RingMarker.new() if kind == CedarStrike.Kind.RING else DangerMarker.new()
	strike.marker.add_child(mark)
	keep_off_bodies(mark)
	var left := at - warned_at
	match kind:
		CedarStrike.Kind.DISC:
			mark.show_circle(0.0, size.x, left, left + 0.15, true, on_ground)
		CedarStrike.Kind.RING:
			mark.call(&"show_ring", size.x, size.y, left, left + 0.15)
		_:
			mark.show_strip(size.x, 0.0, size.y, left, left + 0.15, true, true)
	_strikes.append(strike)
	return strike

func _replant() -> void:
	play_anim(REPLANT, 0.12, REPLANT_PACE)
	_turning_until = _elapsed_now() + REPLANT_TURNS
	play_sound(strain_sound)
	for bone: StringName in [&"mixamorig_LeftHand", &"mixamorig_RightHand"]:
		GroundBurst.spawn(get_parent(), ground_at(look.bone_place(bone)), 0.45, 0.0, 0.7)

func _mark_run(at: float) -> void:
	var place := _here()
	add_strike(CedarStrike.Kind.STRIP, at, place, Vector2(2.4, 12.0), root_run_damage, _elapsed_now())
	_cue(at - RootField.UP, _grow_line.bind(place, 12.0, 0.75))

func _mark_fan(at: float, turn: float) -> void:
	var player := get_player()
	if player == null:
		return
	var turns: Array[float] = [-32.0, 0.0, 32.0]
	if turn > 0.0:
		turns = [-16.0, 16.0]
	var aim := player.global_position if turn == 0.0 else global_position - global_basis.z
	for side in turns:
		var place := _aimed(aim, side)
		add_strike(CedarStrike.Kind.STRIP, at, place, Vector2(1.7, 11.0), thorn_fan_damage, _elapsed_now())
		_cue(at - RootField.UP, _grow_line.bind(place, 11.0, 0.5))

func _mark_chase(at: float, lead: float) -> void:
	var now := _elapsed_now()
	var circle := add_strike(CedarStrike.Kind.DISC, at, Transform3D(Basis(), _next_spot(at - now, lead)), Vector2(1.7, 0.0), root_chase_damage, now)
	circle.lead = lead
	circle.hunts_until = at - CHASE_LOCKS
	_cue(at - RootField.UP, _grow_circle.bind(circle))
	_creep(circle, now)

func _next_spot(seconds: float, lead: float) -> Vector3:
	var player := get_player()
	if player == null:
		return global_position - global_basis.z * 3.0
	var spot := player.global_position + _player_pace * seconds * lead
	var most := (thorns.inner if thorns != null else thorns_outer) - 0.5
	var off := ((spot - arena_center()) * Vector3(1.0, 0.0, 1.0)).limit_length(most)
	return Vector3(arena_center().x + off.x, spot.y, arena_center().z + off.z)

func _hunt(elapsed: float, delta: float) -> void:
	for strike in _strikes:
		if elapsed < strike.hunts_until:
			var mark := strike.marker.get_child(0) as DangerMarker
			strike.place.origin = mark.glide_to(_next_spot(strike.at - elapsed, strike.lead), delta)

## Earth cracks from his hands to the circle, so it shows where the roots come from
func _creep(circle: CedarStrike, now: float) -> void:
	var from := global_position - global_basis.z * 2.0
	var steps := clampi(roundi(from.distance_to(circle.place.origin) / 1.1), 1, 6)
	for i in range(1, steps + 1):
		_cue(lerpf(now, circle.at - 0.2, float(i) / steps), func() -> void:
			GroundBurst.spawn(get_parent(), ground_at(from.lerp(circle.place.origin, float(i) / steps)), 0.22, 0.0, 0.4))

func _grow_line(place: Transform3D, length: float, spread: float) -> void:
	var spots: Array[Vector3] = []
	for i in roundi((length - 1.9) / 0.8):
		spots.append(place * Vector3(randf_range(-0.3, 0.3), 0.0, -2.2 - 0.8 * i))
	RootField.grow_at(get_parent(), spots, place.origin, spread, _self_and_player())
	play_sound(RootBurst.SOUND)

func _grow_circle(circle: CedarStrike) -> void:
	if circle.at >= 0.0:
		_grow_spot(circle.place.origin)

func _drop_circles() -> void:
	for strike in _strikes:
		if strike.at >= 0.0:
			strike.at = -1.0
			(strike.marker.get_child(0) as DangerMarker).hide_marker()

func _grow_spot(spot: Vector3) -> void:
	RootField.fill(get_parent(), spot, 0.0, 1.6, _self_and_player())

func _blow_leaves() -> void:
	play_sound(gale_sound)
	LeafBurst.spawn(get_parent(), global_position + Vector3.UP * 1.6, 150, Vector3(0.8, 1.2, 0.8), Vector2(7.0, 12.0), 0.75)
	GroundBurst.spawn(get_parent(), global_position, gale_radius * 0.8, gale_radius * 0.4, 0.9)

func _beat(reach: float) -> void:
	look.flare = 1.6
	play_sound(beat_sound)
	RootField.fill(get_parent(), global_position, 1.4 if reach < pulse_outer else pulse_inner, reach - 0.1, _self_and_player())

func _land_lunge() -> void:
	heart_open = true
	look.flare = 1.0
	play_sound(land_sound)
	GroundBurst.spawn(get_parent(), global_position - global_basis.z * 1.8, 1.4, 0.0, 1.4)

func _elapsed_now() -> float:
	return state_machine.current_state.get(&"_elapsed")

func turn_for_next(elapsed: float, delta: float) -> void:
	var player := get_player()
	if elapsed < _turning_until and player != null:
		turn_toward(player.global_position, TURN_PACE, delta)
	_hunt(elapsed, delta)

func lined_up(delta: float) -> bool:
	var player := get_player()
	if player == null or _faces(player.global_position, 5.0):
		return true
	turn_toward(player.global_position, TURN_PACE * 1.4, delta)
	return false

func update_strikes(elapsed: float) -> void:
	for cue in _cues.duplicate():
		if elapsed >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	for strike in _strikes.duplicate() as Array[CedarStrike]:
		if strike.at >= 0.0 and elapsed >= strike.at:
			strike.at = -1.0
			_land(strike)

func _land(strike: CedarStrike) -> void:
	var player := get_player() as Player
	if player == null or not player.is_alive() or player_calms_enemies() or (strike.on_ground and not player.is_on_floor()):
		return
	if absf(player.global_position.y - strike.place.origin.y) > 3.0 or not strike.holds(player.global_position):
		return
	if player.hurtbox.take_hit(strike.damage, global_position, strike.on_ground):
		_on_hit_parried(player.hurtbox)
	if attack_anim == ROOT_CHASE:
		_drop_circles()

func threatens(point: Vector3, slack: float) -> bool:
	return _strikes.any(func(strike: CedarStrike) -> bool: return strike.at >= 0.0 and strike.holds(point, slack))

func is_landing(elapsed: float, within: float) -> bool:
	return _strikes.any(func(strike: CedarStrike) -> bool: return strike.at >= 0.0 and strike.at - elapsed < within)

func clear_strikes() -> void:
	for strike in _strikes:
		strike.marker.queue_free()
	_strikes.clear()
	_cues.clear()

func rest_time() -> float:
	return rests[phase - 1]

func shed_leaves() -> void:
	look.lose_leaves(2.4)
	play_sound(strain_sound)
	play_sound(leaves_sound)
	LeafBurst.spawn(get_parent(), global_position + Vector3.UP * 3.2, 90, Vector3(1.3, 0.8, 1.0), Vector2(1.0, 3.5), 0.4)

func grow_thorns(warning: float) -> void:
	thorns = ThornRing.spawn(self, arena_center(), thorns_inner, thorns_outer, thorns_damage, warning)

func throw_arms_out() -> void:
	play_sound(tear_sound)
	LeafBurst.spawn(get_parent(), global_position + Vector3.UP * 2.8, 120, Vector3(1.0, 0.8, 0.9), Vector2(4.0, 8.0), 0.8)
	_shake_earth()

func bare_heart() -> void:
	look.tear_open(0.45)
	play_sound(tear_sound)
	play_sound(heart_hit_sound)
	_shake_earth()

## The ground jumps round him as he changes
func _shake_earth() -> void:
	play_sound(land_sound)
	_burst_ground(global_position, 1.3, 1.2)
	_kick(5.0)

func _kick(degrees: float) -> void:
	var player := get_player() as Player
	if player != null and horizontal_distance_to(player.global_position) < 12.0:
		player._kick_camera(Vector3.DOWN, degrees)

func play_sound(sound: AudioStream) -> void:
	if sound != null:
		Spot.play_at(get_parent(), sound, global_position + Vector3.UP * 2.0)

func _choose_shot() -> void:
	if not is_instance_valid(barrier) or not barrier.has_node(^"Shot"):
		return
	(barrier.get_node(^"Shot") as Node3D).global_transform = _view(0.0 if look.holds_sap() else AFTER_JAR)

func _view(t: float) -> Transform3D:
	var player := get_player()
	var side := 1.0
	var way := -_spawn.basis.z
	if player != null:
		side = -1.0 if (_spawn.affine_inverse() * player.global_position).x > 0.0 else 1.0
		way = ((player.global_position - _spawn.origin) * Vector3(1.0, 0.0, 1.0)).normalized()
	var fist := _spawn * FIST_FROM
	var near := _spawn * Vector3(2.5 * side, 1.75, -3.7)
	var turned := way.rotated(Vector3.UP, side * -0.95)
	var low := _spawn.origin + turned * 3.9 + Vector3.UP * 0.65
	var last := _spawn.origin + way.rotated(Vector3.UP, side * -0.45) * 5.6 + Vector3.UP * 1.0
	var eye := _keyed([[0.0, fist], [2.5, fist - _spawn.basis.z * -0.35], [3.2, fist - _spawn.basis.z * -0.35], [4.0, near], [4.7, low], [7.8, low - turned * 0.35], [8.8, last], [ENTRANCE, last]], t)
	var at := _keyed([[0.0, FIST_AT], [3.2, FIST_AT], [4.0, Vector3(0.0, 1.95, -1.0)], [4.7, Vector3(0.0, 1.35, 0.0)], [7.7, Vector3(0.0, 1.5, 0.0)], [8.8, Vector3(0.0, 2.9, 0.0)], [ENTRANCE, Vector3(0.0, 3.1, 0.0)]], t)
	eye.y = maxf(eye.y, ground_at(eye).y + 0.6)
	return Transform3D(Basis.IDENTITY, eye).looking_at(_spawn * at)

## Close for the jar in his fist, then the player's own lens
func _lens(t: float) -> float:
	var player := get_player() as Player
	return lerpf(CLOSE_LENS, player.camera.fov if player != null else CLOSE_LENS, smoothstep(3.2, 4.4, t))

func _keyed(keys: Array[Array], t: float) -> Vector3:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]

func raises_wall() -> void:
	barrier.call(&"_raise")

func play_entrance() -> float:
	global_transform = _spawn
	var jar := look.holds_sap()
	_entrance_from = TASTED if jar else AFTER_JAR
	play_anim(&"entrance", 0.25)
	anim_player.seek(_entrance_from)
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	cutscene.finished.connect(_on_entrance_seen, CONNECT_ONE_SHOT)
	_scene_tween().tween_method(func(t: float) -> void: cutscene.aim(_view(t), _lens(t)), _entrance_from, ENTRANCE, ENTRANCE - _entrance_from)
	_at(0.1, play_sound.bind(strain_sound))
	if jar:
		look.squeeze_sap(0.0)
		for i in CRACKS.size():
			_at(CRACKS[i], _crack_sap.bind(i))
		_at(CRUSH_AT, _crush_sap)
		_at(OPENS_HAND, _drop_shards)
	_at(LEAN_AT, _lean_trees)
	for foot in 2:
		_at(PULLS[foot], _pull_foot.bind(foot))
		_at(UPROOTS[foot], _tear_foot.bind(foot, cutscene))
		_at(LANDS[foot], _set_foot.bind(foot, cutscene))
	_at(WALL_AT, raises_wall)
	_at(WALL_AT, cutscene.shake.bind(0.16, 0.8))
	var player := get_player()
	if player != null:
		var gap := player.global_position - global_position
		var turn := angle_difference(rotation.y, atan2(-gap.x, -gap.z))
		for foot in 2:
			var tween := _scene_tween()
			tween.tween_interval(UPROOTS[foot] + 0.1 - _entrance_from)
			tween.tween_property(self, ^"rotation:y", turn * 0.5, LANDS[foot] - UPROOTS[foot] - 0.15).as_relative().set_trans(Tween.TRANS_SINE)
	return ENTRANCE - _entrance_from

func _scene_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _at(seconds: float, what: Callable) -> void:
	_scene_tween().tween_callback(what).set_delay(maxf(seconds - _entrance_from, 0.0))

## The jar gives way in his fist, sap wells up between his fingers
func _crack_sap(which: int) -> void:
	_scene_tween().tween_method(look.squeeze_sap, which / 3.0, (which + 1) / 3.0, 0.22)
	Spot.play_at(get_parent(), CRACK, look.sap_place(), 12.0, -3.0 + 2.0 * which)
	Fall.throw(get_parent(), look.sap_place(), _shards(4, Vector2(0.4, 1.2), 0.05))
	for i: int in [which * 2, which * 2 + 1]:
		_ooze(i, 0.1 + 0.05 * which)

func _crush_sap() -> void:
	var at := look.sap_place()
	look.hold_sap(false)
	play_sound(crush_sound)
	Fall.throw(get_parent(), at, _sap_drops(9, Vector2(0.6, 1.8), 0.5))
	Fall.throw(get_parent(), at, _shards(14, Vector2(0.9, 2.4), 0.06))
	for i in range(6, SAP_WELLS.size()):
		_ooze(i, 0.3)

func _ooze(which: int, sooner: float) -> void:
	var past := anim_player.current_animation_position
	Ooze.run(get_parent(), look.sap().get_parent(), SAP_WELLS[which], 0.2 + 0.09 * (which * 5 % 4), 1.5 - sooner, SAP_FALLS + 0.05 * (which * 3 % 4) - past, 0.017 + 0.004 * (which * 3 % 3))

func _drop_shards() -> void:
	Fall.throw(get_parent(), look.bone_place(&"mixamorig_RightHandMiddle1"), _shards(12, Vector2(0.2, 0.9), 0.09, 0.0))

func _shards(count: int, speed: Vector2, spread: float, rising := 0.8) -> GPUParticles3D:
	return Fall.heavy(Debris.pick(Debris.Kind.CHIP, SHARD), Debris.look(CLAY), count, CLODS_LIE, speed, Vector3.ONE * spread, rising, 0.012)

static func _sap_drops(count: int, speed: Vector2, rising: float, size := 1.0) -> GPUParticles3D:
	var drop := SphereMesh.new()
	drop.radius = 0.012 * size
	drop.height = 0.028 * size
	drop.radial_segments = 10
	drop.rings = 6
	var amber := StandardMaterial3D.new()
	amber.albedo_color = SAP
	amber.roughness = 0.08
	amber.emission_enabled = true
	amber.emission = SAP * 0.15
	return Fall.heavy(drop, amber, count, 2.6, speed, Vector3.ONE * 0.06, rising, 0.0)

func _lean_trees() -> void:
	play_sound(trees_sound)
	_lean_to(1.0, 2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _lean_to(amount: float, seconds: float) -> PropertyTweener:
	if _lean_tween != null:
		_lean_tween.kill()
	_lean_tween = _scene_tween()
	return _lean_tween.tween_property(trees, ^"lean", amount, seconds)

func meet_again() -> void:
	if _met or not is_introduced():
		return
	_met = true
	for foot in 2:
		rooted.break_up(foot)
	_lean_to(1.0, 2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The earth cracks and rises round a foot that still holds
func _pull_foot(foot: int) -> void:
	var seconds := UPROOTS[foot] - PULLS[foot]
	play_sound(strain_sound)
	rooted.heave(foot, seconds)
	for i in 3:
		var crack := _scene_tween()
		crack.tween_interval(seconds * (0.2 + 0.28 * i))
		crack.tween_callback(func() -> void:
			play_sound(root_sound)
			var off := Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
			_burst_ground(rooted.foot_ground(foot) + off, 0.35, 0.45 + 0.12 * i))

func _tear_foot(foot: int, cutscene: Cutscene) -> void:
	play_sound(tear_sound)
	play_sound(strain_sound)
	play_sound(RootBurst.SOUND)
	rooted.break_up(foot)
	_burst_ground(rooted.foot_ground(foot), 1.1, 1.5)
	cutscene.shake(0.12, 0.4)

func _set_foot(foot: int, cutscene: Cutscene) -> void:
	play_sound(land_sound)
	_burst_ground(look.bone_place(Rooted.FEET[foot]), 0.9, 1.1)
	cutscene.shake(0.09, 0.35)

func _burst_ground(at: Vector3, size: float, strength: float) -> void:
	var ground := ground_at(at)
	var dust := GroundBurst.spawn(get_parent(), ground, size, 0.0, strength)
	dust.process_mode = Node.PROCESS_MODE_ALWAYS
	(dust.get_child(1) as GPUParticles3D).hide()
	Fall.throw(get_parent(), ground + Vector3.UP * 0.05, Fall.clods(roundi(20 * strength * maxf(size, 0.5)), CLODS_LIE, GroundBurst.CLOD_SIZE * lerpf(0.45, 0.72, minf(size, 1.0)), Vector2(1.6, 4.6) * sqrt(strength), Vector3(size, 0.05, size) * 0.8))

func _on_entrance_seen() -> void:
	anim_player.process_mode = Node.PROCESS_MODE_INHERIT
	play_anim(&"idle", 0.25)

## Seconds into the stomp, at attack_speed, when the foot lands
func stomp_time() -> float:
	return stomp_impact_time / pace()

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
	RootField.fill(get_parent(), global_position, 1.4, stomp_radius - 0.1, _self_and_player())

func can_notice_target() -> bool:
	return is_awake() and player_in_arena() and super.can_notice_target()

func can_target_escorts() -> bool:
	return false

## Keeps attacking through hits, like the world boss. Only a parry staggers it
func _on_hit_received(_damage: float) -> void:
	_since_damaged = 0.0
	_regen_wait = 0.0
	if phase == 3:
		look.weaken(stats.current_health / phase_three_health)
	if phase == 3 and hurtbox.damage_multiplier > 1.0 and is_alive():
		look.flare = 1.4
		play_sound(heart_hit_sound)

func _on_died() -> void:
	clear_strikes()
	_clear_thorns()
	look.go_out(2.6)
	_lean_to(0.0, 2.6).set_trans(Tween.TRANS_SINE)
	tree = get_parent().get_node_or_null(^"CedarTree")
	if tree != null:
		tree.take_place(global_position, get_player())
	super._on_died()
	var ending := make_ending()
	ending.begin(self)
	if ending.is_queued_for_deletion():
		turn_alone()

func make_ending() -> Ending:
	return Ending.new()

## The tree in the map takes over where he stands, so a loaded game finds the clearing just like this
func become_tree() -> void:
	if tree != null:
		tree.stand()
	rooted.leave_behind()
	queue_free()

## Without his last scene
func turn_alone() -> void:
	state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	collision_layer = 0
	hurtbox.set_deferred(&"monitorable", false)
	play_anim(Look.ASLEEP, 0.3)
	var turning := create_tween().set_parallel()
	turning.tween_method(look.grow_tree, 0.0, 1.0, TURN_SECONDS - ROOTING).set_delay(ROOTING)
	turning.tween_property(look, ^"wither", Look.DRY, TURN_SECONDS)
	turning.chain().tween_callback(become_tree)

func _clear_thorns() -> void:
	if is_instance_valid(thorns):
		thorns.process_mode = PROCESS_MODE_ALWAYS
		thorns.wither()
	thorns = null

func reset_fight() -> void:
	super.reset_fight()
	if not is_alive():
		return
	phase = 1
	_fresh_phase = true
	_last_attack = &""
	_far_for = 0.0
	resting = 0.0
	heart_open = false
	clear_strikes()
	_clear_thorns()
	look.restore()
	hurtbox.ignores_hits = false
	_since_damaged = 0.0
	_regen_wait = 0.0
	_met = false
	rooted.settle()
	_lean_to(0.0, 2.6).set_trans(Tween.TRANS_SINE)
	play_anim(&"idle", 0.3)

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

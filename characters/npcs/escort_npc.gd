class_name EscortNPC
extends NPC

signal escort_started
signal escort_ended(arrived: bool)

const SafeZone := preload("res://characters/enemies/safe_zone.gd")

@export_multiline var faint_text: String = "Himeko got too scared and ran back into the mountains. Find her and try again."
@export_multiline var player_down_text: String = "You went down, and Himeko ran back into the mountains to hide. Find her and try again."
@export var escort_barks: Array[String] = []
@export var hurt_barks: Array[String] = ["Ow!", "Help!", "Eek!"]
@export var anim_player: AnimationPlayer
@export var idle_anim: StringName = &"idle"
@export var walk_anim: StringName = &"walk"
@export var run_anim: StringName = &"run"

@export_group("After Rescue")
@export var rescued_spot: Node3D
@export var rescued_conversation: Array[String] = []
## Said on later talks after rescue. Empty repeats rescued_conversation
@export_multiline var rescued_repeat_line: String = ""
## Speech bubbles once home. With gives_mission set, only while that mission is on offer
@export var rescued_barks: Array[String] = []

@export_group("While Lost")
## Animation played while lost and standing still. Empty uses idle_anim
@export var lost_anim: StringName = &""
## Plays once when the player talks to the NPC after a mission sends them to find this NPC
@export var stranger_sound: AudioStream
## Loops near the NPC while a mission asks the player to find them
@export var lost_sound: AudioStream
## Also loop lost_sound before any mission asks for this NPC
@export var lost_sound_before_mission: bool = false
## How far away the player can hear it. It gets louder as the player gets closer
@export var lost_sound_range: float = 15.0
## Volume when the player is right next to the NPC
@export var lost_sound_volume_db: float = 0.0
## Seconds of silence between each play of the sound
@export var lost_sound_gap: float = 0.0
## How fast it gets quiet with distance. 1 is even, higher is quieter when far away
@export var lost_sound_falloff: float = 1.0

@export_group("Escort Movement")
@export var escort_speed: float = 3.2
@export var catch_up_speed: float = 6.5
@export var run_distance: float = 5.0
@export var warp_distance: float = 16.0
@export var stuck_time: float = 2.5

@export_group("Hit Reaction")
@export var knockback_force: float = 5.0
@export var knockback_friction: float = 9.0
@export var stagger_duration: float = 0.35

@onready var stats: StatsComponent = $StatsComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent

var lost_position: Vector3
var lost_yaw: float
var rescued: bool = false
var stagger_left: float = 0.0

var _escorting: bool = false
var _lost_barks: Array[String] = []
var _hurt_bark_wait: float = 0.0
var _player_watched: Player
var _lost_audio: AudioStreamPlayer3D
var _lost_gap_left: float = 0.0
var _stranger_audio: AudioStreamPlayer3D
# Found by the player: stops crying and stands calmly until she runs off lost again
var _calmed: bool = false

func _ready() -> void:
	super._ready()
	if lost_sound != null:
		_lost_audio = AudioStreamPlayer3D.new()
		_lost_audio.stream = lost_sound
		_lost_audio.bus = &"SFX"
		# Volume is set by distance in _update_lost_sound. The 3D player still pans it left or right
		_lost_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		_lost_audio.position.y = 0.5
		_lost_audio.finished.connect(_on_lost_sound_finished)
		# Talking pauses the game, and the crying should carry on through the conversation
		_lost_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_lost_audio)
	if stranger_sound != null:
		_stranger_audio = AudioStreamPlayer3D.new()
		_stranger_audio.stream = stranger_sound
		_stranger_audio.bus = &"SFX"
		_stranger_audio.position.y = 0.5
		# Plays as the conversation opens, which pauses the game
		_stranger_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_stranger_audio)
	lost_position = global_position
	lost_yaw = rotation.y
	_lost_barks = bark_lines.duplicate()
	track_range = 0.0
	stats.died.connect(_on_fainted)
	hurtbox.hit_received.connect(_on_hit_received)
	Missions.changed.connect(_sync_escort)
	Missions.changed.connect(_refresh_rescued_barks)
	_sync_escort.call_deferred()

func is_escorting() -> bool:
	return _escorting

func can_be_attacked() -> bool:
	return _escorting and stats.current_health > 0.0

func _process(delta: float) -> void:
	super._process(delta)
	_hurt_bark_wait = maxf(_hurt_bark_wait - delta, 0.0)
	_watch_player()
	_update_anim()
	_update_lost_sound(delta)

## Play the lost sound while a mission step is to find this NPC, louder the closer the player is
func _update_lost_sound(delta: float) -> void:
	if _lost_audio == null:
		return
	_lost_gap_left = maxf(_lost_gap_left - delta, 0.0)
	var distance := distance_to_player()
	var wanted := not _calmed and (_being_searched_for() or (lost_sound_before_mission and is_lost()))
	if not wanted or distance > lost_sound_range:
		_lost_audio.stop()
		_lost_gap_left = 0.0
		return
	var closeness := pow(1.0 - distance / lost_sound_range, lost_sound_falloff)
	_lost_audio.volume_db = lost_sound_volume_db + linear_to_db(maxf(closeness, 0.001))
	if not _lost_audio.playing and _lost_gap_left <= 0.0:
		_lost_audio.play()

func _on_lost_sound_finished() -> void:
	_lost_gap_left = lost_sound_gap
	# Restart right away, since _process doesn't run while a conversation pauses the game
	if lost_sound_gap <= 0.0 and is_lost() and not _calmed and get_tree().paused:
		_lost_audio.play()

## Not yet found and brought home
func is_lost() -> bool:
	return not _escorting and not rescued

func start_dialogue(player: Player) -> void:
	var was_talking := _talking
	super.start_dialogue(player)
	# Only once a mission has sent the player to find her, when she notices what they brought
	if _stranger_audio != null and _talking and not was_talking and _being_searched_for():
		_stranger_audio.play()
		_calm_down()

## Found at last: the startle replaces the crying, and she stands still instead of crying
func _calm_down() -> void:
	_calmed = true
	if _lost_audio != null:
		_lost_audio.stop()
	# The conversation has paused the game, so switch the clip now rather than in _process
	if anim_player != null and anim_player.has_animation(idle_anim):
		anim_player.play(idle_anim, 0.2)

func _being_searched_for() -> bool:
	if _escorting or rescued or npc_id == &"":
		return false
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step != null and step.target == npc_id:
			return true
	return false

func _physics_process(_delta: float) -> void:
	if _escorting and SafeZone.covers(get_tree(), global_position):
		Missions.escort_arrived(npc_id)

func _sync_escort() -> void:
	var now: bool = npc_id != &"" and Missions.escorting(npc_id)
	if now == _escorting:
		return
	_escorting = now
	if now:
		_begin_escort()
	else:
		_end_escort()

func _begin_escort() -> void:
	following = true
	interactable = false
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	add_to_group(Enemy.TARGET_GROUP)
	bark_lines = escort_barks.duplicate()
	if not _talking:
		state_machine.change_state(&"Chase")
	escort_started.emit()

func _end_escort() -> void:
	following = false
	interactable = true
	remove_from_group(Enemy.TARGET_GROUP)
	var arrived := stats.current_health > 0.0 and SafeZone.covers(get_tree(), global_position)
	if arrived:
		if rescued_spot != null:
			_set_rescued(rescued_spot.global_position, rescued_spot.global_rotation.y)
		else:
			_set_rescued(global_position, rotation.y)
		if not rescued_conversation.is_empty():
			_heard_conversation = false
	else:
		bark_lines = _lost_barks.duplicate()
	if not _talking:
		state_machine.change_state(&"Return" if arrived else &"Idle")
	escort_ended.emit(arrived)

func _set_rescued(spot: Vector3, yaw: float) -> void:
	rescued = true
	home_position = spot
	home_yaw = yaw
	if not rescued_conversation.is_empty():
		conversation = rescued_conversation.duplicate()
		# The lost repeat line (like "a stranger, don't hurt me") no longer fits once home
		repeat_line = rescued_repeat_line
	_refresh_rescued_barks()

## Once home, say rescued_barks. An NPC that offers a mission (gives_mission) says them only
## while that offer is open, so a hint like "Psst... can you help me?" stops once it's taken
func _refresh_rescued_barks() -> void:
	if not rescued or _escorting:
		return
	var offer_open := can_offer_mission() and not _offer_locked()
	if gives_mission == &"" or offer_open:
		bark_lines = rescued_barks.duplicate()
	else:
		bark_lines.clear()

func fail_escort(reason: String) -> void:
	if not _escorting:
		return
	Missions.escort_failed(npc_id, reason)
	_send_back()

func _send_back() -> void:
	velocity = Vector3.ZERO
	stagger_left = 0.0
	global_position = lost_position
	rotation.y = lost_yaw
	home_position = lost_position
	home_yaw = lost_yaw
	# Lost again, so she cries until found again
	_calmed = false
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	if not _talking:
		state_machine.change_state(&"Idle")

func _on_fainted() -> void:
	fail_escort(faint_text)
	if stats.current_health <= 0.0:
		_send_back()

func _on_hit_received(_damage: float) -> void:
	if stats.current_health <= 0.0:
		return
	var away := global_position - hurtbox.last_hit_from
	away.y = 0.0
	if away.length_squared() > 0.0001:
		away = away.normalized()
		velocity.x = away.x * knockback_force
		velocity.z = away.z * knockback_force
	stagger_left = stagger_duration
	if _hurt_bark_wait <= 0.0 and not hurt_barks.is_empty() and bubble != null:
		bubble.say(hurt_barks.pick_random(), 1.2)
		_hurt_bark_wait = 2.5

func _watch_player() -> void:
	var player := get_player() as Player
	if player == null or player == _player_watched:
		return
	_player_watched = player
	player.stats.died.connect(_on_player_died)

func _on_player_died() -> void:
	fail_escort(player_down_text)

func warp_behind_player() -> void:
	var player := get_player() as Player
	if player == null:
		return
	var back := global_position - player.global_position
	back.y = 0.0
	back = back.normalized() * 1.5 if back.length_squared() > 0.01 else Vector3.BACK * 1.5
	var spot := player.global_position + back
	var exclude: Array[RID] = [get_rid(), player.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 4.0, collision_mask, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	global_position = hit["position"] if not hit.is_empty() else player.global_position
	velocity = Vector3.ZERO
	stagger_left = 0.0

func _update_anim() -> void:
	if anim_player == null:
		return
	# Keep the lost animation (crying) going through conversations, which pause the game
	var keep_going := is_lost() and lost_anim != &""
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS if keep_going else Node.PROCESS_MODE_INHERIT
	var flat := Vector2(velocity.x, velocity.z).length()
	var anim := idle_anim
	if is_lost() and lost_anim != &"" and not _calmed:
		anim = lost_anim
	if flat > (escort_speed + catch_up_speed) * 0.5 and anim_player.has_animation(run_anim):
		anim = run_anim
	elif flat > 0.4:
		anim = walk_anim
	if anim_player.has_animation(anim) and anim_player.current_animation != anim:
		anim_player.play(anim, 0.2)

func save_state() -> Dictionary:
	var data := super.save_state()
	data["rescued"] = rescued
	if rescued:
		data["home"] = [home_position.x, home_position.y, home_position.z]
		data["yaw"] = home_yaw
	return data

func load_state(data: Dictionary) -> void:
	super.load_state(data)
	var home: Variant = data.get("home")
	if data.get("rescued", false) == true and home is Array and home.size() == 3:
		_set_rescued(Vector3(home[0], home[1], home[2]), float(data.get("yaw", lost_yaw)))
		global_position = home_position
		rotation.y = home_yaw
	else:
		rescued = false
		_send_back()
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))

class_name EscortNPC
extends NPC

signal escort_started
signal escort_ended(arrived: bool)
signal stepped

const Homecoming := preload("res://characters/npcs/homecoming.gd")
const BOWS_AT := 2.6
const PUSH_OFF := 7.0
const BRAKE := 5.0
const REPATH := 0.3
const CORNER := 0.45
const STUCK := 0.9
const STEP_WAIT := 0.12
const STEP_HIGH := 0.55
const ROUND_HIM := 1.15
const CLEAR_OF_HIM := 0.75
const HOP_LONG := 1.3
const HOP_HIGH := 0.38
const HOP_SECONDS := 0.5
const FOE_NEAR := 7.0
const TOO_FAR_TO_SEE := 50.0
const HOME_IN_SIGHT := 14.0

@export_multiline var faint_text: String = "Himeko took too many hits.\nShe got scared and ran back into the mountains."
@export_multiline var player_down_text: String = "You fell, and Himeko was left alone.\nShe ran back into the mountains to hide."
## Where the player starts again
@export_multiline var again_text: String = "Find her in the mountains again, then bring her home."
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

## Where the last run home begins in the homecoming scene: aside and ahead of the home spot
@export var home_run: Vector2 = Vector2(-2.3, 1.05)
## Where that scene is watched from: aside and ahead of the family
@export var home_eye: Vector2 = Vector2(2.21, 1.55)

@export_group("While Lost")
## Animation played while lost and standing still. Empty uses idle_anim
@export var lost_anim: StringName = &""

@export_group("Escort Movement")
@export var moves: AnimationLibrary
@export var catch_up_speed: float = 6.5
@export var homecoming_speed: float = 3.4
@export var warp_distance: float = 18.0
## Way behind the player at which they call after him
@export var call_distance: float = 9.0
@export var call_lines: Array[String] = []
@export var stops_to_call: bool = false
@export var catch_up_at: Array[float] = [7.0, 9.0, 12.0, 5.5]
@export var family: Array[NPC] = []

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
# Found by the player: stops crying and stands calmly until she runs off lost again
var _calmed: bool = false
var coming_home := false
var _moves: EscortMoves
var _way := PackedVector3Array()
var _way_at := 0
var _way_goal := Vector3.INF
var _way_old := 0.0
var _stuck := 0.0
var _hop_time := -1.0
var _hops := 0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _glance_in := 2.0
var _side := 0.0
var _turned_back := false
var _leaves := false
var _faints := false
var _wave: EscortWave
var _call: EscortCall
var calls_made := 0

func _ready() -> void:
	super._ready()
	lost_position = global_position
	lost_yaw = rotation.y
	_lost_barks = bark_lines.duplicate()
	track_range = 0.0
	floor_snap_length = 0.3
	stats.died.connect(_on_fainted)
	hurtbox.hit_received.connect(_on_hit_received)
	Missions.changed.connect(_sync_escort)
	Missions.changed.connect(_refresh_rescued_barks)
	Missions.failure_covers.connect(_on_failure_covers)
	if moves != null:
		anim_player.add_animation_library(&"moves", moves)
		_moves = EscortMoves.new()
		_moves.name = "Moves"
		_moves.npc = self
		_moves.player = anim_player
		add_child(_moves)
		var feet := EscortFeet.new()
		feet.name = "Feet"
		feet.npc = self
		_moves.skeleton.add_child(feet)
		_wave = EscortWave.new()
		_wave.name = "Wave"
		_wave.npc = self
		_moves.skeleton.add_child(_wave)
	_call = EscortCall.new()
	_call.name = "Call"
	_call.npc = self
	add_child(_call)
	_sync_escort.call_deferred()
	_go_home_if_brought.call_deferred()

func is_escorting() -> bool:
	return _escorting

func can_be_attacked() -> bool:
	return _escorting and stats.current_health > 0.0

func _process(delta: float) -> void:
	super._process(delta)
	_hurt_bark_wait = maxf(_hurt_bark_wait - delta, 0.0)
	_watch_player()
	_update_anim()

## Not yet found and brought home
func is_lost() -> bool:
	return not _escorting and not rescued

func is_crying() -> bool:
	return is_lost() and lost_anim != &"" and not _calmed

func turns_to_player() -> bool:
	return super.turns_to_player() and not is_crying()

func begin_talking() -> void:
	_hop_time = -1.0
	super.begin_talking()
	if anim_player != null:
		anim_player.process_mode = Node.PROCESS_MODE_ALWAYS

func start_dialogue(player: Player) -> void:
	var was_talking := _talking
	super.start_dialogue(player)
	# Only once a mission has sent the player to find her, when she notices what they brought
	if is_crying() and _talking and not was_talking and _being_searched_for():
		_calm_down()

## Found at last: she stands still instead of crying
func _calm_down() -> void:
	_calmed = true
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
	if _faints and not is_seen(global_position):
		_send_back()
	if _leaves and (_player_watched.is_alive() or not is_seen(global_position)):
		_send_back()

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
	var arrived := _was_brought_home()
	if arrived:
		if rescued_spot != null:
			_set_rescued(rescued_spot.global_position, rescued_spot.global_rotation.y)
		else:
			_set_rescued(global_position, rotation.y)
		if not rescued_conversation.is_empty():
			_heard_conversation = false
	else:
		_hop_time = -1.0
		bark_lines = _lost_barks.duplicate()
	coming_home = arrived
	if arrived:
		for relative in family:
			_ask_welcome(relative)
		Homecoming.begin(self)
	if not _talking:
		state_machine.change_state(&"Return" if arrived else &"Idle")
	escort_ended.emit(arrived)

func _go_home_if_brought() -> void:
	if rescued or _escorting or not _was_brought_home():
		return
	var spot := rescued_spot.global_transform if rescued_spot != null else global_transform
	_set_rescued(spot.origin, spot.basis.get_euler().y)
	place_at(home_position)
	rotation.y = home_yaw

func _was_brought_home() -> bool:
	if npc_id == &"":
		return false
	for id in Missions.active() + Missions.done():
		var steps := Missions.get_mission(id).steps
		for i in steps.size():
			if steps[i].kind == MissionStep.Kind.ESCORT and steps[i].target == npc_id and Missions.step_number(id) > i:
				return true
	return false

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
	Missions.escort_failed(npc_id, reason, again_text)
	interactable = false
	_leaves = true

func _send_back() -> void:
	if _leaves or _faints:
		interactable = true
	_leaves = false
	_faints = false
	coming_home = false
	place_at(lost_position)
	rotation.y = lost_yaw
	home_position = lost_position
	home_yaw = lost_yaw
	# Lost again, so she cries until found again
	_calmed = false
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	if not _talking:
		state_machine.change_state(&"Idle")

func _on_fainted() -> void:
	if rescued:
		stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
		return
	if not _escorting:
		_send_back()
		return
	Missions.escort_failed(npc_id, faint_text, again_text)
	interactable = false
	_faints = true

func _on_failure_covers() -> void:
	if _faints or _leaves:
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
		_call.say(hurt_barks.pick_random(), 1.2)
		_hurt_bark_wait = 2.5

func _watch_player() -> void:
	var player := get_player() as Player
	if player == null or player == _player_watched:
		return
	_player_watched = player
	player.stats.died.connect(_on_player_died)

func _on_player_died() -> void:
	fail_escort(player_down_text)

func place_at(spot: Vector3) -> void:
	global_position = spot
	velocity = Vector3.ZERO
	stagger_left = 0.0
	_hop_time = -1.0
	_way_goal = Vector3.INF
	reset_physics_interpolation()

func way_to(goal: Vector3) -> float:
	_way_old += get_physics_process_delta_time()
	if _way_goal == Vector3.INF or (_way_old > REPATH and _way_goal.distance_to(goal) > 0.3) or _way_old > REPATH * 6.0:
		_find_way(goal)
	while _way_at < _way.size() - 1 and horizontal_distance_to(_way[_way_at]) < CORNER:
		_way_at += 1
	var length := horizontal_distance_to(_way[_way_at])
	for i in range(_way_at + 1, _way.size()):
		length += _way[i].distance_to(_way[i - 1])
	return length

func sees_home() -> bool:
	return rescued_spot != null and horizontal_distance_to(rescued_spot.global_position) < HOME_IN_SIGHT and absf(rescued_spot.global_position.y - global_position.y) < 3.0

func way_arrives(goal: Vector3) -> bool:
	var off := goal - _way[_way.size() - 1]
	return Vector2(off.x, off.z).length() < 1.0 and absf(off.y) < 1.5

func _find_way(goal: Vector3) -> void:
	_way_goal = goal
	_way_old = randf() * 0.05
	_way = _ask_way(global_position, goal)
	if _way.is_empty():
		_way = PackedVector3Array([goal])
	_way_at = mini(1, _way.size() - 1)
	if _way[_way.size() - 1].distance_to(goal) < 0.8:
		_way[_way.size() - 1] = goal

func _ask_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var paths := get_tree().get_first_node_in_group(&"people_paths") as NavigationRegion3D
	if paths == null:
		return PackedVector3Array()
	var query := NavigationPathQueryParameters3D.new()
	query.map = paths.get_navigation_map()
	query.start_position = from
	query.target_position = to
	query.path_search_max_polygons = 0
	query.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_NONE
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	return result.path

func go_along(speed: float, delta: float) -> void:
	var way := _round_player((_way[_way_at] - global_position) * Vector3(1.0, 0.0, 1.0))
	var point := global_position + way
	turn_to(yaw_to(point), 0.0, 0.0, WALK_TURN)
	speed *= clampf(1.6 - absf(angle_difference(rotation.y, yaw_to(point))), 0.15, 1.0)
	_push(way.normalized() * speed, delta)
	_glance(delta)
	var real := get_real_velocity()
	_stuck = _stuck + delta if Vector2(real.x, real.z).length() < minf(speed, 1.0) * 0.35 else 0.0
	if _side != 0.0 and _stuck > STUCK * 0.4 and not _turned_back:
		_turned_back = true
		_side = -_side
		_stuck = 0.0
	elif _stuck > STUCK or (_stuck > STEP_WAIT and _faces_step(way)):
		_start_hop((_way[_way_at] - global_position) * Vector3(1.0, 0.0, 1.0))

func _round_player(way: Vector3) -> Vector3:
	var player := get_player()
	var to := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0) if player != null else Vector3.INF
	if to.length() > minf(ROUND_HIM, way.length() + 0.3) or absf(player.global_position.y - global_position.y) > 1.0 or to.normalized().dot(way.normalized()) < 0.3:
		_side = 0.0
		_turned_back = false
		return way
	var across := to.normalized().cross(Vector3.UP)
	if _side == 0.0:
		_side = -1.0 if across.dot(way) < 0.0 else 1.0
	return (across * _side + to.normalized() * clampf(to.length() - 0.75, -0.3, 0.4)).normalized() * maxf(way.length(), 0.5)

func _faces_step(way: Vector3) -> bool:
	var ahead := global_position + way.normalized() * 0.45
	var skip: Array[RID] = [get_rid()]
	var player := get_player() as Player
	if player != null:
		skip.append(player.get_rid())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * STEP_HIGH, ahead + Vector3.UP * 0.06, 1, skip))
	return not hit.is_empty() and (hit.normal as Vector3).y > 0.7

func slow_down(delta: float) -> void:
	_stuck = 0.0
	_push(Vector3.ZERO, delta)

func step_aside(way: Vector3, delta: float) -> void:
	_stuck = 0.0
	_push(way * 1.8, delta)

func _push(wanted: Vector3, delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(wanted, (PUSH_OFF if wanted.length() > flat.length() else BRAKE * 1.4) * delta)
	velocity.x = flat.x
	velocity.z = flat.z

func _glance(delta: float) -> void:
	_glance_in -= delta
	if _glance_in < 0.0:
		_watched_at = Engine.get_physics_frames()
		if _glance_in < -1.2:
			_glance_in = randf_range(2.5, 6.0)

func look_up() -> void:
	_glance_in = 0.0

func watch_the_way(delta: float) -> void:
	_glance_in -= delta
	if _glance_in < 0.0:
		_watched_at = Engine.get_physics_frames()
		if _glance_in < -2.4:
			_glance_in = randf_range(4.0, 8.0)
	turn_to(yaw_to(get_player().global_position), NOTICE_SLACK)

func pace() -> float:
	var real := get_real_velocity()
	return minf(Vector2(velocity.x, velocity.z).length(), Vector2(real.x, real.z).length() + 0.3)

func is_waiting() -> bool:
	return _escorting and not _talking and not is_watching()

func is_hopping() -> bool:
	return _hop_time >= 0.0

func _start_hop(way: Vector3) -> void:
	_stuck = 0.0
	_hops = _hops + 1 if global_position.distance_to(_hop_to) < HOP_LONG else 1
	var far := HOP_LONG * _hops
	var goal := global_position + way.limit_length(far)
	if way.length() < far and _way_at < _way.size() - 1:
		goal = _way[_way_at] + (_way[_way_at + 1] - _way[_way_at]).limit_length(far - way.length())
	var skip: Array[RID] = [get_rid()]
	var player := get_player() as Player
	if player != null:
		skip.append(player.get_rid())
		var off := goal - player.global_position
		if Vector2(off.x, off.z).length() < CLEAR_OF_HIM and absf(off.y) < 1.2:
			var to := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
			var short := global_position + to.limit_length(maxf(to.length() - CLEAR_OF_HIM, 0.0))
			goal = Vector3(short.x, goal.y, short.z)
	var query := PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 1.2, goal + Vector3.DOWN * 2.0, 1, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	_hop_from = global_position
	_hop_to = hit.position
	_hop_time = 0.0
	velocity = Vector3.ZERO

func update_hop(delta: float) -> bool:
	if _hop_time < 0.0:
		return false
	_hop_time += delta
	var done := minf(_hop_time / HOP_SECONDS, 1.0)
	var high := HOP_HIGH + maxf(_hop_to.y - _hop_from.y, 0.0) * 0.5
	global_position = _hop_from.lerp(_hop_to, done) + Vector3.UP * sin(done * PI) * high
	turn_to(yaw_to(_hop_to), 0.0, 0.0, WALK_TURN)
	if done >= 1.0:
		_hop_time = -1.0
		_way_goal = Vector3.INF
		velocity = (_hop_to - _hop_from) * Vector3(1.0, 0.0, 1.0)
	return true

func call_after_him() -> void:
	calls_made += 1
	if _wave != null:
		_wave.wave()
	if not call_lines.is_empty():
		_call.say(call_lines[(calls_made - 1) % call_lines.size()], 2.4)
	_bark_cooldown_left = maxf(_bark_cooldown_left, bark_cooldown * 0.5)

func shelter_from_foes(at: Vector3) -> Vector3:
	var worst := foe_near(at)
	if worst == null:
		return at
	var away := (at - worst.global_position) * Vector3(1.0, 0.0, 1.0)
	var spot := at + away.normalized() * follow_distance
	var way := _ask_way(at, spot)
	return way[way.size() - 1] if not way.is_empty() else at

func foe_near(at: Vector3) -> Enemy:
	var worst: Enemy = null
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var foe := node as Enemy
		if foe != null and foe.is_alive() and foe.is_moving() and foe.global_position.distance_to(at) < FOE_NEAR:
			if worst == null or foe.global_position.distance_to(global_position) < worst.global_position.distance_to(global_position):
				worst = foe
	return worst

func is_seen(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var eye := camera.global_position
	if eye.distance_to(at) > TOO_FAR_TO_SEE:
		return false
	var exclude: Array[RID] = [get_rid()]
	var player := get_player() as Player
	if player != null:
		exclude.append(player.get_rid())
	for part: Vector3 in [Vector3.UP * 0.1, Vector3.UP * 0.9, Vector3.UP * 0.5 + camera.global_basis.x * 0.7, Vector3.UP * 0.5 - camera.global_basis.x * 0.7]:
		if camera.is_position_in_frustum(at + part):
			if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at + part, 1, exclude)).is_empty():
				return true
	return false

func catch_up_unseen() -> bool:
	var player := get_player() as Player
	var camera := get_viewport().get_camera_3d()
	var paths := get_tree().get_first_node_in_group(&"people_paths") as NavigationRegion3D
	if player == null or camera == null or paths == null or not player.is_on_floor() or is_seen(global_position):
		return false
	var back := (camera.global_basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
	for far in catch_up_at:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4]:
			var wish := player.global_position + back.rotated(Vector3.UP, turn) * far
			var spot := NavigationServer3D.map_get_closest_point(paths.get_navigation_map(), wish)
			if Vector2(spot.x - wish.x, spot.z - wish.z).length() > 2.0 or absf(spot.y - player.global_position.y) > 5.0 or is_seen(spot):
				continue
			var way := _ask_way(spot, player.global_position)
			if way.is_empty() or way[way.size() - 1].distance_to(player.global_position) > 1.5 or _length(way) > far * 2.0 + 3.0:
				continue
			place_at(spot)
			rotation.y = yaw_to(way[mini(1, way.size() - 1)])
			velocity = global_basis.z * 2.5
			return true
	return false

func _length(way: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
	return length

func be_glad(time: float) -> void:
	if gestures == null or _talking:
		return
	var delta := get_physics_process_delta_time()
	var thanks := time > 2.3
	if not thanks and not family.is_empty():
		turn_to(yaw_to(family[0].global_position), 0.0, 0.0)
	elif distance_to_player() < 12.0:
		turn_to(yaw_to(get_player().global_position), 0.0, 0.0)
	for moment: Array in [[0.25, &"happy"], [BOWS_AT, &"bow"]]:
		if time - delta < (moment[0] as float) and time >= (moment[0] as float):
			gesture(self, moment[1])

func gesture(who: NPC, move: StringName) -> void:
	if who.gestures != null:
		who.gestures._queue.append({"move": move, "at": who.gestures._clock})

func _ask_welcome(relative: NPC) -> void:
	var greeting := relative.state_machine.get_node_or_null(^"Welcome") as WelcomeState
	if greeting != null and relative.state_machine.current_state.name in [&"Idle", &"Return", &"Work"]:
		greeting.guest = self
		relative.state_machine.change_state(&"Welcome")

func _update_anim() -> void:
	if anim_player == null:
		return
	if _moves != null and _moves.is_walking():
		return
	# Keep the lost animation (crying) going through conversations, which pause the game
	var keep_going := is_lost() and lost_anim != &""
	anim_player.process_mode = Node.PROCESS_MODE_ALWAYS if keep_going else Node.PROCESS_MODE_INHERIT
	var flat := Vector2(velocity.x, velocity.z).length()
	var anim := idle_anim
	if is_crying():
		anim = lost_anim
	if _moves != null:
		if String(anim_player.current_animation).begins_with("moves/"):
			return
	elif flat > catch_up_speed * 0.75 and anim_player.has_animation(run_anim):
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
		if rescued_spot != null:
			_set_rescued(rescued_spot.global_position, rescued_spot.global_rotation.y)
		else:
			_set_rescued(Vector3(home[0], home[1], home[2]), float(data.get("yaw", lost_yaw)))
		place_at(home_position)
		rotation.y = home_yaw
	else:
		rescued = false
		_send_back()
		_go_home_if_brought()
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))

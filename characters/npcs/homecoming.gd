## Somebody is home again: a cut, the family together, a bow for the hero, then their talk opens by itself
extends Node

const Pose := preload("res://systems/talk/talk_pose.gd")
const TalkView := preload("res://systems/talk/talk_view.gd")
const TalkScene := preload("res://systems/talk/talk_scene.gd")
const STANDS: Array[float] = [1.65, 1.9, 1.4]
const TURNS: Array[float] = [0.0, 20.0, -20.0, 40.0, -40.0, 65.0, -65.0]
const BESIDE := 0.7
const RUN_FOV := 44.0
const BOW_FOV := 40.0
const LONGEST_RUN := 1.5
const TO_BOW := 1.7
const BOW_AFTER := 0.55
const BOW_LASTS := 2.7
const NOD_AFTER := 1.2
## Longer than the wait for the cut
const SPARED := 1.5

var friend: EscortNPC
var speaker: NPC

var _player: Player
var _cutscene: Cutscene
var _placed := false
var _view: RefCounted
var _met := -1.0
var _time := 0.0
var _bows := false
var _nodded := false
var _pose: SkeletonModifier3D
var _stand := Vector3.ZERO
var _began := false
var _picture := Transform3D.IDENTITY


static func begin(who: EscortNPC) -> void:
	for relative in who.family:
		if not Missions.talk_lines(relative.npc_id).is_empty():
			var scene: Node = load("res://characters/npcs/homecoming.gd").new()
			scene.name = "Homecoming"
			scene.friend = who
			scene.speaker = relative
			who.add_child(scene)
			return


func _ready() -> void:
	_player = friend.get_player() as Player
	_cutscene = get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	_look_out()


func _process(delta: float) -> void:
	if _began:
		if _placed and _cutscene.is_playing():
			_follow(delta)
		elif not _placed and not _player.is_alive():
			_give_up()
		return
	_look_out()


## Waits for a hero who is busy, gives up on one who fell
func _look_out() -> void:
	if _cutscene == null or _player == null or not _player.is_alive() or Missions.talk_lines(speaker.npc_id).is_empty() or speaker.is_talking():
		queue_free()
	elif not _player.is_talking and not Dialogue.active and not get_tree().paused and not _cutscene.is_playing() and not _cutscene.is_waiting():
		_begin()


func _begin() -> void:
	_began = true
	process_mode = PROCESS_MODE_ALWAYS
	_player.lock_on.release()
	_player.enter_dialogue()
	_player.hurtbox.spare(SPARED)
	_cutscene.play_cut(_set_up, _film, _finish_now)
	_cutscene.finished.connect(_talk, CONNECT_ONE_SHOT)


## He fell before the cut, so they talk later, when he comes by
func _give_up() -> void:
	_cutscene.cancel(_film)
	queue_free()


## Behind black: everyone in place. Returns the first picture
func _set_up() -> Transform3D:
	_placed = true
	_player.process_mode = PROCESS_MODE_ALWAYS
	var work := speaker.get_node_or_null(^"Work")
	if work != null and work.has_method(&"start_over"):
		work.start_over()
		speaker.home_yaw = friend.home_yaw
	_put(speaker, speaker.home_position, speaker.home_yaw)
	var out := speaker.global_basis.z.normalized()
	_stand = _find_stand(out)
	_player.global_position = _stand
	_player.velocity = Vector3.ZERO
	_player.armature.rotation.y = _player.yaw_toward(speaker.global_position)
	_player.spring_arm_pivot.rotation.y = _player.yaw_toward(speaker.global_position)
	_player.reset_physics_interpolation()
	_player.settle_camera()
	_player.get(&"_camera_rig").show_body()
	_pose = Pose.on(_player, _family_face)
	var home := friend.home_position
	var side := _flat(home - speaker.global_position).normalized()
	var next := home + side * BESIDE - out * 0.1
	for relative in friend.family:
		if relative != speaker:
			relative.state_machine.change_state(&"Idle")
			_put(relative, _ground(next), speaker.home_yaw)
			next += side * BESIDE
	var start := _ground(home + out * friend.home_run.y + out.cross(Vector3.DOWN) * friend.home_run.x)
	_put(friend, start, atan2(home.x - start.x, home.z - start.z))
	friend.coming_home = true
	_enter(friend, &"Return")
	for relative in friend.family:
		var welcome := relative.state_machine.get_node(^"Welcome") as WelcomeState
		welcome.guest = friend
		_enter(relative, &"Welcome")
		welcome.stays = true
		relative.rotation.y = relative.yaw_to(start)
		relative.reset_physics_interpolation()
	_hush()
	_view = TalkView._begin(_player, speaker, TalkScene.HERO_HEAD, TalkScene.head_of(speaker), true, out, TalkView.things_near(speaker))
	_aim_run(start, out)
	_cutscene.aim(_picture, RUN_FOV)
	return _picture


func _aim_run(start: Vector3, out: Vector3) -> void:
	var middle := friend.home_position.lerp(speaker.global_position, 0.4)
	var eye := middle + out * friend.home_eye.y + out.cross(Vector3.DOWN) * friend.home_eye.x + Vector3.UP * 0.75
	_picture = Transform3D(Basis.IDENTITY, eye).looking_at(middle.lerp(start, 0.2) + Vector3.UP * 0.5)


func _aim_bow() -> void:
	var middle := Vector3.ZERO
	for one: NPC in [friend] + friend.family:
		middle += one.global_position
	middle = middle / (friend.family.size() + 1) + Vector3.UP * 0.55
	var back := _flat(_player.global_position - middle).normalized()
	var eyes: Array[Vector3] = []
	for turn: float in [32.0, -32.0, 45.0, -45.0, 20.0, -20.0]:
		eyes.append(_player.global_position + back.rotated(Vector3.UP, deg_to_rad(turn)) * 1.25 + Vector3.UP * 1.15)
	_cutscene.aim(_clear_picture(eyes, middle), BOW_FOV)


## The first of these places that sees everybody
func _clear_picture(eyes: Array[Vector3], to: Vector3) -> Transform3D:
	var best := eyes[0]
	var most := -100
	for eye in eyes:
		var seen := 0
		for one: Node3D in [friend, _player] + friend.family:
			for high: float in [0.3, 0.7]:
				if not _view.is_blocked(eye, one.global_position + Vector3.UP * high):
					seen += 1
		if _view._is_stuck(eye):
			seen -= 4
		if seen > most:
			most = seen
			best = eye
	return Transform3D(Basis.IDENTITY, best).looking_at(to)


## No words over their heads: a bubble that hung there would stay in the picture
func _hush() -> void:
	for one: NPC in [friend] + friend.family:
		if one.bubble != null:
			one.bubble.hide_now()


func _find_stand(out: Vector3) -> Vector3:
	for turn in TURNS:
		for far in STANDS:
			var at := _ground(speaker.global_position + out.rotated(Vector3.UP, deg_to_rad(turn)) * far)
			if absf(at.y - speaker.global_position.y) < 0.5 and not _player.test_move(Transform3D(_player.global_basis, at + Vector3.UP * 0.1), Vector3.UP * 0.02):
				return at
	return _ground(speaker.global_position + out * STANDS[0])


func _ground(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.5, 1, [_player.get_rid(), friend.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else at


func _flat(way: Vector3) -> Vector3:
	return way * Vector3(1.0, 0.0, 1.0)


func _put(who: NPC, at: Vector3, yaw: float) -> void:
	who.global_position = at
	who.velocity = Vector3.ZERO
	who.rotation.y = yaw
	who.reset_physics_interpolation()
	who.gestures._steps.hand_over_feet()
	if who == friend:
		friend.place_at(at)


## Starts a state afresh, also when it already runs
func _enter(who: NPC, state: StringName) -> void:
	if who.state_machine.current_state.name == state:
		who.state_machine.change_state(&"Idle")
	who.state_machine.change_state(state)


func _family_face() -> Vector3:
	return TalkScene.head_of(friend if not _bows else speaker)


func _film() -> float:
	if not _placed:
		_set_up()
	return LONGEST_RUN + TO_BOW + BOW_LASTS


func _follow(delta: float) -> void:
	_hush()
	if _bows:
		_met += delta
		if not _nodded and _met > TO_BOW + NOD_AFTER:
			_nodded = true
			_pose.nod()
		return
	_time += delta
	if _met < 0.0 and (not friend.coming_home or _time > LONGEST_RUN):
		_met = 0.0
	if _met >= 0.0:
		_met += delta
		if _met >= TO_BOW:
			_bows = true
			_bow()
			_aim_bow()


func _bow() -> void:
	if friend.coming_home:
		friend.place_at(friend.home_position)
	for one: NPC in [friend] + friend.family:
		one.gestures.stop()
		var state := one.state_machine.current_state
		if state.has_method(&"bow_in"):
			state.bow_in(BOW_AFTER)
			one.reset_physics_interpolation()


func _finish_now() -> void:
	if not _placed:
		_set_up()


func _talk() -> void:
	_player.process_mode = PROCESS_MODE_INHERIT
	if is_instance_valid(_pose):
		_pose.finish()
	friend.coming_home = false
	for one: NPC in [friend] + friend.family:
		_put(one, one.home_position, one.home_yaw)
		one.gestures.stop()
		one.state_machine.change_state(&"Idle")
	speaker.dialogue_camera.current = true
	speaker.start_dialogue(_player)
	if speaker.is_talking():
		speaker.begin_talking()
	else:
		_player.exit_dialogue()
	queue_free()

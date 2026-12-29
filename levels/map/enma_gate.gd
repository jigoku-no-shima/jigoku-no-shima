extends StaticBody3D

const MISSION := &"the_summit"
const GATE_ID := &"enma_gate"
const OPEN_ANGLE := PI / 2.0
const SEALED_TEXT := "The great gate is sealed shut."
const STAND_OFF := 0.43
const WALK_PACE := 2.3
const SPARE_TIME := 0.7
const FADE_OUT := 0.25
const FADE_IN := 0.3
const GLANCE := 0.12
const CLOSE_ENOUGH := 0.03
const LOOK_AHEAD := 0.5
const TURN_SPEED := 9.0
const GLOW_SECONDS := 0.8
const SIGN_GLOW := 2.0
const GLOW := Color(1.0, 0.45, 0.2)
const SealAct := preload("res://levels/map/seal_act.gd")
const FadeCover := preload("res://levels/map/fade_cover.gd")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const FAR_SIDE := AABB(Vector3(-40, -20, -75), Vector3(80, 60, 75))

@export var open_seconds: float = 3.0
@export var settle_seconds: float = 0.6
@export var shake_strength: float = 0.12
@export var open_sound: AudioStream
@export var press_sound: AudioStream
@export var lock_sound: AudioStream
@export var take_sound: AudioStream
@export var touch_sound: AudioStream
@export var turn_sound: AudioStream
@export var interact_prompt: String = "Press {key} to open the gate"

@onready var _left: Node3D = $"../LeftHinge"
@onready var _right: Node3D = $"../RightHinge"
@onready var _shot: Marker3D = $"../Shot"
@onready var _seal_shot: Marker3D = $"../SealShot"
@onready var _slot: Node3D = $"../LeftHinge/Slot"
@onready var _seal: Node3D = $"../LeftHinge/Slot/Seal"
@onready var _seal_rest: Transform3D = _seal.transform

var spot_id := GATE_ID
var _open := false
var _audio: AudioStreamPlayer3D
var _player: Player
var _act: SealAct
var _seated := false
var _walk_left := 0.0
var _tween: Tween
var _sign: StandardMaterial3D

func _ready() -> void:
	add_to_group(&"mission_spot")
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 30.0
	add_child(_audio)
	set_physics_process(false)
	_turn(0.0)
	_match_mission.call_deferred()

func is_interactable() -> bool:
	return not _open

func start_dialogue(player: Player) -> void:
	if not _waiting_for_seal():
		Dialogue.show_dialogue(SEALED_TEXT, ["Leave"])
		return
	_open = true
	_player = player
	if player.is_holding():
		player.drop_held_item()
	player.enter_dialogue()
	player.lock_on.release()
	_tell_prompt()
	var way := _spot() - player.global_position
	_walk_left = Vector2(way.x, way.z).length() / WALK_PACE + SPARE_TIME
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if not _player.is_alive():
		set_physics_process(false)
		_open = false
		_free_player()
		return
	var gap := (_spot() - _player.global_position) * Vector3(1.0, 0.0, 1.0)
	var facing := _player.yaw_toward(_slot.global_position)
	_walk_left -= delta
	if gap.length() > LOOK_AHEAD:
		facing = _player.yaw_toward(_player.global_position + gap)
	_player.armature.rotation.y = rotate_toward(_player.armature.rotation.y, facing, delta * TURN_SPEED)
	var step := gap.limit_length(WALK_PACE * delta) / delta
	var there := gap.length() <= CLOSE_ENOUGH
	if there:
		step = Vector3.ZERO
	_player.velocity.x = step.x / (1.0 - Player.LERP_VAL)
	_player.velocity.z = step.z / (1.0 - Player.LERP_VAL)
	if there and absf(angle_difference(_player.armature.rotation.y, facing)) < GLANCE:
		set_physics_process(false)
		_bring_seal()
	elif _walk_left <= 0.0:
		set_physics_process(false)
		var cover := FadeCover.new()
		add_child(cover)
		cover.fade_through(FADE_OUT, FADE_IN, _stand_there).tween_callback(cover.queue_free)

func _spot() -> Vector3:
	return _slot.global_position + _slot.global_basis.z.normalized() * STAND_OFF

## Something was in his way, so he is there when the picture comes back
func _stand_there() -> void:
	if not _player.is_alive():
		set_physics_process(true)
		return
	var spot := _spot()
	_player.global_position = Vector3(spot.x, _player.global_position.y, spot.z)
	_player.velocity = Vector3.ZERO
	_player.armature.rotation.y = _player.yaw_toward(_slot.global_position)
	_player.settle_camera()
	_bring_seal()

func _bring_seal() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_act = SealAct.begin(_player, _slot, _seal_rest)
	_act.at(&"grab", _play.bind(take_sound))
	_act.at(&"touch", _play.bind(touch_sound))
	_act.at(&"home", _press)
	_act.at(&"turn", _play.bind(turn_sound))
	_act.at(&"locked", _seat)
	var cutscene := _cutscene()
	if cutscene == null:
		_act.ended.connect(_free_player.unbind(1))
		return
	cutscene.play_act(_seal_shot.global_transform, _film, _finish_now)
	cutscene.finished.connect(_free_player, CONNECT_ONE_SHOT)

func _free_player() -> void:
	_player.exit_dialogue()
	_tell_prompt()

func _tell_prompt() -> void:
	_player.get_node(^"InteractionArea")._update_prompt()

func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene

func _film() -> float:
	var until_seated := 0.0
	if not _seated:
		if is_instance_valid(_act):
			until_seated = maxf(_act.mark(&"locked") - _act.time, 0.0)
		else:
			_seat()
	return until_seated + GLOW_SECONDS + _cutscene().fade_seconds + open_seconds + settle_seconds

func _press() -> void:
	_play(press_sound)
	var cutscene := _cutscene()
	if cutscene != null:
		cutscene.shake(0.012, 0.2)
	WaterFx.dust(self, _slot.global_position, 0.25)

## The seal locks and glows, then the doors open
func _seat() -> void:
	if _seated:
		return
	_show_seated()
	if is_instance_valid(_act) and is_instance_valid(_act.seal):
		_act.seal.hide()
	_lock()
	_tween = create_tween()
	_tween.tween_interval(GLOW_SECONDS)
	var cutscene := _cutscene()
	if cutscene != null:
		_tween.tween_callback(cutscene.cut_to.bind(_shot.global_transform))
		_tween.tween_interval(cutscene.fade_seconds)
	_tween.tween_callback(_swing)

func _show_seated() -> void:
	_seated = true
	_seal.transform = _seal_rest
	_seal.show()
	_sign = (_seal.get_node(^"SignTop") as MeshInstance3D).mesh.surface_get_material(0)
	_sign.emission_energy_multiplier = SIGN_GLOW

func _lock() -> void:
	_play(lock_sound)
	var cutscene := _cutscene()
	if cutscene != null:
		cutscene.shake(0.02, 0.3)
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.omni_range = 5.0
	light.light_energy = 0.0
	_slot.add_child(light)
	light.position.z = 0.6
	var tween := create_tween()
	tween.tween_property(light, ^"light_energy", 1.6, 0.12)
	tween.parallel().tween_property(_sign, ^"emission_energy_multiplier", SIGN_GLOW * 3.0, 0.12)
	tween.tween_property(light, ^"light_energy", 0.7, 0.5)
	tween.parallel().tween_property(_sign, ^"emission_energy_multiplier", SIGN_GLOW, 0.5)
	tween.tween_interval(5.0)
	tween.tween_property(light, ^"light_energy", 0.0, 1.0)
	tween.tween_callback(light.queue_free)
	var sparks := WaterFx.glints(Vector3(0.22, 0.22, 0.05), 26, GLOW, 0.05)
	sparks.process_mode = Node.PROCESS_MODE_ALWAYS
	sparks.explosiveness = 0.9
	_slot.add_child(sparks)
	sparks.position.z = 0.12
	sparks.finished.connect(sparks.queue_free)
	sparks.restart()

func _play(sound: AudioStream) -> void:
	if sound != null:
		_audio.stream = sound
		_audio.play()

func _finish_now() -> void:
	if _tween != null:
		_tween.kill()
	if is_instance_valid(_act):
		_act.stop()
	_show_seated()
	Missions.talked_to(GATE_ID)
	_turn(1.0)

func _waiting_for_seal() -> bool:
	var step := Missions.current_step(MISSION)
	return step != null and step.target == GATE_ID

func _match_mission() -> void:
	if Missions.is_done(&"jigoku_no_shima"):
		Missions.talked_to(GATE_ID)
		Missions.talked_to(&"enma")
	if _waiting_for_seal() and _player_is_past():
		Missions.talked_to(GATE_ID)
	if Missions.step_number(MISSION) > 0:
		_open = true
		_show_seated()
		_turn(1.0)

## Saves from before the gate closed can hold a player already at the arena
func _player_is_past() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and FAR_SIDE.has_point(get_parent_node_3d().to_local(player.global_position))

func _swing() -> float:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Missions.talked_to(GATE_ID)
	if open_sound != null:
		_audio.stream = open_sound
		_audio.play()
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene != null:
		cutscene.shake(shake_strength, open_seconds)
	_tween = create_tween()
	_tween.tween_method(_turn, 0.0, 1.0, open_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return open_seconds + settle_seconds

func _turn(amount: float) -> void:
	_left.rotation.y = OPEN_ANGLE * amount
	_right.rotation.y = -OPEN_ANGLE * amount

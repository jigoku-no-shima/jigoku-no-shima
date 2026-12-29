extends StaticBody3D

const MISSION := &"the_summit"
const GATE_ID := &"enma_gate"
const OPEN_ANGLE := PI / 2.0
const SEALED_TEXT := "The great gate is sealed shut."
const FAR_SIDE := AABB(Vector3(-40, -20, -75), Vector3(80, 60, 75))

@export var open_seconds: float = 3.0
@export var settle_seconds: float = 0.6
@export var shake_strength: float = 0.12
@export var open_sound: AudioStream
@export var interact_prompt: String = "Press {key} to open the gate"

@onready var _left: Node3D = $"../LeftHinge"
@onready var _right: Node3D = $"../RightHinge"
@onready var _shot: Marker3D = $"../Shot"

var spot_id := GATE_ID
var _open := false
var _audio: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group(&"mission_spot")
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 30.0
	add_child(_audio)
	_turn(0.0)
	_match_mission.call_deferred()

func is_interactable() -> bool:
	return not _open

func start_dialogue(_player: Player) -> void:
	if not _waiting_for_seal():
		Dialogue.show_dialogue(SEALED_TEXT, ["Leave"])
		return
	_open = true
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene == null:
		_swing()
	else:
		cutscene.play(_shot.global_transform, _swing)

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
	create_tween().tween_method(_turn, 0.0, 1.0, open_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return open_seconds + settle_seconds

func _turn(amount: float) -> void:
	_left.rotation.y = OPEN_ANGLE * amount
	_right.rotation.y = -OPEN_ANGLE * amount

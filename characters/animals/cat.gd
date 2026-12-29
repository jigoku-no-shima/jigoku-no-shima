extends StaticBody3D

const Gaze := preload("res://characters/animals/cat_gaze.gd")
const Petted := preload("res://characters/animals/cat_petted.gd")
const PetAct := preload("res://characters/player/pet_act.gd")
const CURL := preload("res://assets/vfx/joy_curl.gdshader")
const NOTICE := 7.0
const AWAKE := 45.0
const FACE_HEIGHT := 1.3
const REST: StringName = &"sit"
const ACTS: Array[StringName] = [&"stretch", &"wash"]
const RESTS_BETWEEN := 2
const BLEND := 0.3
const HAND_THERE := 0.52
const CURL_AT := 1.05
const CURL_SIZE := 0.11
const BESIDE := Vector2(0.8, -0.6)
const FROM_BEHIND := 0.35
const IN_FRONT := 0.1

@export var stretch_sound: AudioStream
@export var purr_sound: AudioStream
@export var interact_prompt: String = "Press {key} to pet the cat"

var _gaze := Gaze.new()
var _player: Node3D
var _rests: int = 0
var _petted := Petted.new()
var _act: HandAct
var _joy: Tween

@onready var _anim: AnimationPlayer = $Model/AnimationPlayer
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	var skeleton: Node = $Model.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.add_child(_gaze)
	skeleton.add_child(_petted)
	_anim.animation_finished.connect(_on_clip_finished)
	($Check as Timer).timeout.connect(_look_around)
	_anim.play(REST)
	_look_around()


func act(clip: StringName) -> void:
	_rests = 0
	_anim.play(clip, BLEND)
	if clip == &"stretch" and stretch_sound != null:
		_sound.stream = stretch_sound
		_sound.play()


func is_petted() -> bool:
	return is_instance_valid(_act)


func is_interactable() -> bool:
	return not is_petted() and _player != null and not (_player as Player).is_holding()


## Called by the player's interaction area
func start_dialogue(player: Player) -> void:
	if is_petted():
		return
	_rests = 0
	_anim.play(REST, BLEND)
	_sound.stop()
	var to_him := to_local(player.global_position)
	_petted.side = 1.0 if to_him.x + 0.3 * (global_basis.inverse() * player.camera.global_basis.x).x > 0.0 else -1.0
	_petted.skipped = FROM_BEHIND if to_him.z < 0.0 else 0.0
	var act: PetAct = PetAct.begin(player, _petted, global_position, global_basis * Vector3(_petted.side * BESIDE.x, 0.0, BESIDE.y))
	_petted.in_front = to_local(act._target).z > IN_FRONT
	act.ended.connect(_on_pet_ended.bind(player))
	act.arrived.connect(_wait_for_the_hand)
	_act = act


func _wait_for_the_hand() -> void:
	_joy = create_tween()
	_joy.tween_callback(_take_the_hand).set_delay(HAND_THERE)
	_joy.tween_callback(_show_joy).set_delay(CURL_AT - HAND_THERE)


func _take_the_hand() -> void:
	_petted.petted = true
	if purr_sound != null:
		_sound.stream = purr_sound
		_sound.play()


func _show_joy() -> void:
	var curl := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * CURL_SIZE
	var look := ShaderMaterial.new()
	look.shader = CURL
	look.set_shader_parameter(&"drawn", 0.0)
	look.set_shader_parameter(&"gone", 0.0)
	quad.material = look
	curl.mesh = quad
	curl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curl)
	curl.position = Vector3(-_petted.side * 0.1, 0.5, 0.05)
	var rise := curl.create_tween().set_parallel()
	rise.tween_property(curl, ^"position:y", 0.61, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_property(look, ^"shader_parameter/drawn", 1.0, 0.55)
	rise.tween_property(look, ^"shader_parameter/gone", 1.0, 0.45).set_delay(0.85)
	rise.chain().tween_callback(curl.queue_free)


func _on_pet_ended(_whole: bool, player: Player) -> void:
	_act = null
	if _joy != null:
		_joy.kill()
	_petted.petted = false
	if purr_sound != null and _sound.stream == purr_sound:
		create_tween().tween_property(_sound, ^"volume_db", -40.0, 0.5).finished.connect(_hush)
	player.get_node(^"InteractionArea")._update_prompt()


func _hush() -> void:
	_sound.stop()
	_sound.volume_db = 0.0


func is_awake() -> bool:
	return is_processing()


func is_looking() -> bool:
	return _gaze.wanted


func _process(_delta: float) -> void:
	_gaze.wanted = not is_petted() and _anim.current_animation == REST and global_position.distance_to(_player.global_position) < NOTICE
	_gaze.at = _player.global_position + Vector3.UP * FACE_HEIGHT


func _look_around() -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var near := _player != null and global_position.distance_to(_player.global_position) < AWAKE
	set_process(near)
	_anim.active = near
	_gaze.active = near


func _on_clip_finished(_clip: StringName) -> void:
	_rests += 1
	if _rests > RESTS_BETWEEN and not is_petted():
		act(ACTS.pick_random())
	else:
		_anim.play(REST, BLEND)

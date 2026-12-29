extends StaticBody3D

const Release := preload("res://assets/cave/spirit_release.gd")
const MISSION := &"caged_spirits"
const GROUP := &"mission_spot"

@export var spirit: StaticBody3D
@export var door_sound: AudioStream
@export var interact_prompt: String = "Press {key} to free the spirit"
@export var doors: Dictionary[NodePath, Vector3] = {}
@export var lock: Node3D
@export var lock_spot := Vector3(0.0, 1.1, 1.07)
@export var exit_spot := Vector3(-0.08, 1.02, 1.12)
@export var open_seconds: float = 0.55

@onready var _audio: AudioStreamPlayer3D = $Audio

var spot_id: StringName = &"caged_spirit"
var is_open := false
var _opening := false

func _ready() -> void:
	add_to_group(GROUP)

func is_interactable() -> bool:
	var step := Missions.current_step(MISSION)
	return step != null and step.target == spot_id and not is_open and not _opening

func start_dialogue(player: Player) -> void:
	_opening = true
	spirit.collision_layer = 0
	var release := Release.new()
	release.cage = self
	release.spirit = spirit
	release.player = player
	release.lock_spot = lock_spot
	release.exit_spot = exit_spot
	release.last = _is_last()
	release.broke.connect(_throw_open)
	release.freed.connect(_on_spirit_gone)
	add_child(release)

func open_now() -> void:
	is_open = true
	_hide_lock()
	for path in doors:
		(get_node(path) as Node3D).rotation_degrees = doors[path]
	spirit.queue_free()

func _is_last() -> bool:
	for spot in get_tree().get_nodes_in_group(GROUP):
		if spot.get_script() == get_script() and spot.is_interactable():
			return false
	return true

func _throw_open() -> void:
	_hide_lock()
	if door_sound != null:
		_audio.stream = door_sound
		_audio.play()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for path in doors:
		tween.tween_property(get_node(path), ^"rotation_degrees", doors[path], open_seconds)

func _hide_lock() -> void:
	if lock != null:
		lock.hide()

func _on_spirit_gone() -> void:
	is_open = true
	spirit.queue_free()
	Missions.talked_to(spot_id)

extends Node

signal struck

const Spot := preload("res://systems/audio/spot_sound.gd")
const BLEND := 0.35
const FACING := 0.2
const HEAR := 16.0

@export var animations: AnimationPlayer
@export var work: StringName = &"work"
@export var rest: StringName = &"idle"
@export var work_sound: AudioStream
@export var work_beats: Array[float] = []

var _spot: Vector3

@onready var _npc: NPC = get_parent()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spot = _npc.global_position
	animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animations.play(work)
	animations.seek(randf() * animations.current_animation_length, true)


func _process(delta: float) -> void:
	if not _npc.is_talking() and not animations.can_process():
		return
	var clip := work if is_working() else rest
	if animations.current_animation != clip:
		animations.play(clip, BLEND)
	var before := animations.current_animation_position
	animations.advance(delta)
	if clip == work and is_working():
		_play_beats(before, animations.current_animation_position)


func _play_beats(from: float, to: float) -> void:
	for beat in work_beats:
		if (from < beat and beat <= to) or (to < from and (beat > from or beat <= to)):
			struck.emit()
			if work_sound != null:
				Spot.play_at(_npc, work_sound, _npc.global_position + Vector3.UP * 0.8, HEAR, -4.0)


func _physics_process(_delta: float) -> void:
	if _npc.is_talking() and get_tree().paused:
		_npc.look_at_player()


func is_working() -> bool:
	if _npc.is_talking() or (get_tree().paused and not _npc.can_process()) or _npc.state_machine.current_state.name != &"Idle":
		return false
	return _npc.home_position.is_equal_approx(_spot) and absf(angle_difference(_npc.rotation.y, _npc.home_yaw)) < FACING

extends Node

const ClipPose := preload("res://levels/map/secrets/clip_pose.gd")
const TIME := 1.3
const RISES_AT := 0.72
const RISES_FROM := 1.15
const FALL_BLEND := 0.05
const RISE_BLEND := 0.12
const LEAVES := 0.16

var _player: Player
var _fall := ClipPose.new()
var _rise := ClipPose.new()
var _time := 0.0
var _left := 1.0

static func on(player: Player) -> void:
	var tumble: Node = new()
	tumble._player = player
	player.add_child(tumble)

func _ready() -> void:
	_fall.clip = _player.anim_player().get_animation(&"moves/die")
	_rise.clip = _player.anim_player().get_animation(&"moves/wake")
	for pose: ClipPose in [_fall, _rise]:
		pose.influence = 0.0
		_player.get_node(^"Armature/Skeleton3D").add_child(pose)

func _process(delta: float) -> void:
	_time += delta
	if _player.state_machine.current_state.name != &"Hurt":
		_left -= delta / LEAVES
	if _left <= 0.0 or not _player.is_alive():
		queue_free()
		return
	_fall.time = minf(_time, _fall.clip.length)
	_rise.time = lerpf(RISES_FROM, _rise.clip.length, clampf((_time - RISES_AT) / (TIME - RISES_AT), 0.0, 1.0))
	var up := smoothstep(RISES_AT, RISES_AT + RISE_BLEND, _time)
	_rise.influence = up * _left
	_fall.influence = smoothstep(0.0, FALL_BLEND, _time) * (_left if up <= 0.0 else float(up < 1.0))

func _exit_tree() -> void:
	_fall.queue_free()
	_rise.queue_free()

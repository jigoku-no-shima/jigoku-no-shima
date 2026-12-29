class_name EscortMoves
extends Node

const CLIPS: Array[StringName] = [&"moves/slow_f", &"moves/jog_f", &"moves/run_f"]
const SPEEDS: Array[float] = [1.5, 3.0, 7.5]
const STRIDES: Array[float] = [0.95, 1.6, 3.5]
const HERO_LEG := 0.348
const CYCLE := 32.0 / 60.0
const HOP := &"moves/leap_top"
const FIDGETS: Array[StringName] = [&"moves/look_around", &"moves/shoulders"]

var npc: EscortNPC
var player: AnimationPlayer
var skeleton: Skeleton3D

var _tree: AnimationTree
var _size := 1.0
var _go := 0.0
var _pace := 0.0
var _phase := 0.3
var _fidget_in := 5.0
var _stood := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	skeleton = player.get_parent().find_children("*", "Skeleton3D", true, false)[0]
	_size = skeleton.get_bone_global_rest(skeleton.find_bone(&"upperleg.l")).origin.distance_to(skeleton.get_bone_global_rest(skeleton.find_bone(&"foot.l")).origin) / HERO_LEG
	_tree = AnimationTree.new()
	_tree.active = false
	_tree.tree_root = _build()
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(player.get_node(player.root_node))
	_tree.anim_player = _tree.get_path_to(player)


func _build() -> AnimationNodeBlendTree:
	var ring := AnimationNodeBlendSpace1D.new()
	ring.min_space = 0.0
	ring.max_space = 2.0
	ring.sync = true
	for i in CLIPS.size():
		ring.add_blend_point(_clip(CLIPS[i]), i, -1, StringName(str(i)))
	var root := AnimationNodeBlendTree.new()
	root.add_node(&"Move", ring)
	root.add_node(&"MoveSeek", AnimationNodeTimeSeek.new())
	root.add_node(&"Stand", _clip(npc.idle_anim))
	root.add_node(&"StandSeek", AnimationNodeTimeSeek.new())
	root.add_node(&"Hop", _clip(HOP))
	root.add_node(&"Go", AnimationNodeBlend2.new())
	root.add_node(&"Air", AnimationNodeBlend2.new())
	root.connect_node(&"MoveSeek", 0, &"Move")
	root.connect_node(&"StandSeek", 0, &"Stand")
	root.connect_node(&"Go", 0, &"StandSeek")
	root.connect_node(&"Go", 1, &"MoveSeek")
	root.connect_node(&"Air", 0, &"Go")
	root.connect_node(&"Air", 1, &"Hop")
	root.connect_node(&"output", 0, &"Air")
	return root


func _clip(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


func is_walking() -> bool:
	return _tree.active


func _process(delta: float) -> void:
	var paused := get_tree().paused
	var speed := 0.0 if paused else npc.pace()
	_pace = lerpf(_pace, speed, 1.0 - exp(-14.0 * delta))
	_go = lerpf(_go, 1.0 if speed > 0.25 else 0.0, 1.0 - exp((-16.0 if speed > 0.25 else -9.0) * delta))
	var air: bool = npc.is_hopping()
	if not _tree.active:
		if _go < 0.02 and not air:
			_fidget(delta)
			return
		_stop_standing()
	elif _go < 0.01 and not air:
		_stand_again()
		return
	var ring := 0.0
	var stride := STRIDES[0]
	var quick := sqrt(_size)
	for i in 2:
		var part := clampf(inverse_lerp(SPEEDS[i] * quick, SPEEDS[i + 1] * quick, _pace), 0.0, 1.0)
		ring += part
		stride += (STRIDES[i + 1] - STRIDES[i]) * part
	var before := _phase
	_phase += _pace / (stride * _size) * delta
	if floorf(_phase * 2.0) > floorf(before * 2.0) and npc.is_on_floor() and _go > 0.5:
		npc.stepped.emit()
	_phase = fposmod(_phase, 1.0)
	_tree.set(&"parameters/Move/blend_position", ring)
	_tree.set(&"parameters/MoveSeek/seek_request", _phase * CYCLE)
	_tree.set(&"parameters/Go/blend_amount", _go)
	_tree.set(&"parameters/Air/blend_amount", move_toward(_tree.get(&"parameters/Air/blend_amount"), 1.0 if air else 0.0, delta * 9.0))
	_stood += delta
	_tree.advance(delta)


func _stop_standing() -> void:
	var clip: String = player.current_animation if player.current_animation != "" else String(npc.idle_anim)
	var root := _tree.tree_root as AnimationNodeBlendTree
	(root.get_node(&"Stand") as AnimationNodeAnimation).animation = clip
	var at: float = player.current_animation_position if player.current_animation != "" else 0.0
	player.pause()
	_stood = at
	_phase = 0.3
	_tree.active = true
	_tree.set(&"parameters/StandSeek/seek_request", at)
	_tree.set(&"parameters/Air/blend_amount", 0.0)


func _stand_again() -> void:
	_tree.active = false
	_fidget_in = randf_range(2.5, 5.0)
	var stand := (_tree.tree_root as AnimationNodeBlendTree).get_node(&"Stand") as AnimationNodeAnimation
	player.play(npc.idle_anim, 0.0 if stand.animation == npc.idle_anim else 0.25)
	if stand.animation == npc.idle_anim:
		player.seek(fmod(_stood, player.current_animation_length))


func _fidget(delta: float) -> void:
	if get_tree().paused or not npc.is_waiting():
		_fidget_in = maxf(_fidget_in, 2.5)
		return
	_fidget_in -= delta
	if _fidget_in <= 0.0 and player.current_animation == npc.idle_anim:
		_fidget_in = randf_range(7.0, 12.0)
		player.play(FIDGETS.pick_random(), 0.5)
		player.queue(npc.idle_anim)

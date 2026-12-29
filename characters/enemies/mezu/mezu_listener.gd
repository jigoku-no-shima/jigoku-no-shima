## What the hero does in Mezu's scene: he breathes, listens to the hoofbeats, looks over his shoulder
## and turns round. Hands that hold something keep holding it
extends Node

const CLIPS := preload("res://characters/player/clips/mezu_listen.res")
const ClipPose := preload("res://levels/map/secrets/clip_pose.gd")
const FADE := 0.35
const BREATHS := 2.4

var player: Player
var _pose := ClipPose.new()
var _time := 0.0
var _turn_from := 0.0
var _turned := 0.0
var _listens := false
var _over := false

func begin(who: Player) -> void:
	player = who
	process_mode = Node.PROCESS_MODE_ALWAYS
	var clip := CLIPS.get_animation(&"listen")
	if _holds_something():
		clip = clip.duplicate()
		for track in range(clip.get_track_count() - 1, -1, -1):
			if "arm" in String(clip.track_get_path(track).get_concatenated_subnames()):
				clip.remove_track(track)
	_pose.clip = clip
	_pose.influence = 0.0
	var skeleton := player.get_node(^"Armature/Skeleton3D")
	skeleton.add_child(_pose)
	skeleton.process_mode = Node.PROCESS_MODE_ALWAYS
	player.anim_tree.process_mode = Node.PROCESS_MODE_ALWAYS
	var calm := create_tween().set_parallel()
	for blend: String in ["Go", "Fly"]:
		calm.tween_property(player.anim_tree, "parameters/%s/blend_amount" % blend, 0.0, FADE)
	calm.tween_property(_pose, ^"influence", 1.0, FADE)
	player.add_child(self)

func _holds_something() -> bool:
	var gear := player.equipment
	for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip]:
		if grip != null and grip.find_children("*", "MeshInstance3D", true, false).any(func(mesh: MeshInstance3D) -> bool: return mesh.is_visible_in_tree()):
			return true
	return false

## He faces away from Mezu here and hears him
func listen() -> void:
	_listens = true
	_time = BREATHS
	_turn_from = player.armature.rotation.y
	_turned = 0.0

func _process(delta: float) -> void:
	if _over:
		return
	_time += delta
	if not _listens:
		_time = fposmod(_time, BREATHS)
	_pose.time = minf(_time, _pose.clip.length)
	if _listens:
		var from := _pose.clip.get_marker_time(&"turn")
		_turned = smoothstep(from, _pose.clip.get_marker_time(&"turned"), _time) * PI
		player.armature.rotation.y = _turn_from + _turned

func finish() -> void:
	if _over:
		return
	_over = true
	player.get_node(^"Armature/Skeleton3D").process_mode = Node.PROCESS_MODE_INHERIT
	player.anim_tree.process_mode = Node.PROCESS_MODE_INHERIT
	var out := create_tween()
	out.tween_property(_pose, ^"influence", 0.0, FADE)
	out.tween_callback(queue_free)

func _exit_tree() -> void:
	if is_instance_valid(_pose):
		_pose.queue_free()

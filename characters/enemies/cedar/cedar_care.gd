## He sits with both arms round his sapling: his wood creaks softly with his breath, and its leaves lean away from his fingers
extends Node

const Spot := preload("res://systems/audio/spot_sound.gd")
const HEAR := 22.0
const SITS: Array[StringName] = [&"tend", &"take"]
const FINGERS: Array[StringName] = [&"mixamorig_RightHandThumb2", &"mixamorig_RightHandIndex2", &"mixamorig_RightHandMiddle2", &"mixamorig_RightHandRing2", &"mixamorig_RightHandPinky2", &"mixamorig_LeftHandThumb2", &"mixamorig_LeftHandIndex2", &"mixamorig_LeftHandMiddle2", &"mixamorig_LeftHandRing2", &"mixamorig_LeftHandPinky2"]
const ALONG_FINGER: Array[float] = [0.02, 0.13, 0.24]
const CREAKS: Array[Array] = [[1.7, -14.0], [4.9, -9.0], [7.9, -14.0], [11.0, -11.0]]
const WOOD: Array[AudioStream] = [preload("res://assets/sfx/ambience/creak_1.ogg"), preload("res://assets/sfx/ambience/creak_3.ogg"), preload("res://assets/sfx/ambience/creak_4.ogg")]

var _last := 0.0

@onready var cedar := get_parent() as CedarBoss


func _physics_process(_delta: float) -> void:
	var sapling := cedar.trees.sapling as CedarBoss.Trees.Sapling
	if sapling == null:
		return
	if cedar.anim_player.current_animation not in SITS:
		sapling.fingers.clear()
		return
	sapling.fingers = _fingers_near(sapling.global_position)
	if cedar.anim_player.current_animation != &"tend":
		return
	var now := cedar.anim_player.current_animation_position
	for creak in CREAKS:
		if _passes(creak[0], now):
			Spot.play_at(cedar, WOOD.pick_random(), cedar.global_position + Vector3.UP * 2.0, HEAR, creak[1])
	_last = now


func _fingers_near(spot: Vector3) -> PackedVector3Array:
	var near: PackedVector3Array = []
	for finger in FINGERS:
		var root := cedar.look.bone_place(finger)
		if root.distance_to(spot) < 1.2:
			for along in ALONG_FINGER:
				near.append(root + cedar.look.bone_way(finger) * along)
	return near


func _passes(at: float, now: float) -> bool:
	return _last < at and now >= at and now - _last < 0.5

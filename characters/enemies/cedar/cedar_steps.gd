## Cedar in motion: his feet land heavily, and his old wood creaks while he waits
extends Node

const FEET: Array[StringName] = [&"mixamorig_LeftFoot", &"mixamorig_RightFoot"]
const WALKS: Array[StringName] = [&"run", &"walk"]
const LIFTED := 0.12
const LANDED := 0.05
const LOUD := -9.0
const HEAR := 26.0
const WOOD: Array[AudioStream] = [preload("res://assets/sfx/ambience/creak_1.ogg"), preload("res://assets/sfx/ambience/creak_3.ogg"), preload("res://assets/sfx/ambience/creak_4.ogg"), preload("res://assets/sfx/ambience/creak_5.ogg")]
const Spot := preload("res://systems/audio/spot_sound.gd")

var _up: Array[bool] = [false, false]
var _rests: Array[float] = []
var _quiet := 2.0

@onready var cedar := get_parent() as CedarBoss


func _physics_process(delta: float) -> void:
	if not cedar.is_awake():
		return
	_listen(delta)
	if not cedar.anim_player.current_animation in WALKS:
		_up.fill(false)
		return
	if _rests.is_empty():
		for foot in FEET:
			_rests.append(cedar.look.rest_place(foot).y - cedar.global_position.y)
	for i in FEET.size():
		var high := cedar.look.bone_place(FEET[i]).y - cedar.global_position.y - _rests[i]
		if high > LIFTED:
			_up[i] = true
		elif _up[i] and high < LANDED:
			_up[i] = false
			_land(FEET[i])


func _land(foot: StringName) -> void:
	var at := cedar.ground_at(cedar.look.bone_place(foot))
	Spot.play_at(cedar.get_parent(), cedar.land_sound, at, HEAR, LOUD)
	GroundBurst.spawn(cedar.get_parent(), at, 0.3, 0.0, 0.35)


func _listen(delta: float) -> void:
	_quiet -= delta
	if _quiet <= 0.0:
		_quiet = randf_range(2.5, 5.0)
		Spot.play_at(cedar.get_parent(), WOOD.pick_random(), cedar.global_position + Vector3.UP * 2.0, HEAR, -8.0)

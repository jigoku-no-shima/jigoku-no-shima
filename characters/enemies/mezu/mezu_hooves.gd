## His steps: each hoof he sets down thuds, throws up a little dust and leaves its print, which fades after a while
extends Node

const PRINT := preload("res://assets/pass/hoof_print.tscn")
const Dust := preload("res://characters/enemies/mezu/mezu_dust.gd")
const CLINK := preload("res://assets/sfx/enemies/mezu/chain_step.tres")
const FEET: Array[StringName] = [&"mixamorig_LeftFoot", &"mixamorig_RightFoot"]
const TOES: Array[StringName] = [&"mixamorig_LeftToeBase", &"mixamorig_RightToeBase"]
const LOW := 0.35
const HIGH := 0.41
const MOST := 36
const STAYS := 45.0
const FADES := 8.0
const DEEP := 0.4
const REACH := 1.5
const DUST := 0.4
const HEARD := 32.0
const THUD := -3.0
const RATTLE := -15.0
const LOUD_STATES: Array[StringName] = [&"Charge", &"Fog"]

var _lifted: Array[bool] = [false, false]
var _bones: PackedInt32Array = []
var _toes: PackedInt32Array = []
var _prints: Array[Decal] = []
var _skeleton: Skeleton3D

@onready var _mezu := get_parent() as MezuBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_skeleton = _mezu.get_node(^"Model").find_child("mezu_body").get_parent()
	for i in FEET.size():
		_bones.append(_skeleton.find_bone(FEET[i]))
		_toes.append(_skeleton.find_bone(TOES[i]))

func _physics_process(_delta: float) -> void:
	if not _mezu.visible or not _mezu.anim_player.is_playing():
		return
	for i in _bones.size():
		var foot := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[i]).origin
		var high := _mezu.look.above_ground(foot)
		if high > HIGH:
			_lifted[i] = true
		elif high < LOW and _lifted[i]:
			_lifted[i] = false
			_set_down(_skeleton.global_transform * _skeleton.get_bone_global_pose(_toes[i]).origin, foot)

func _set_down(toe: Vector3, heel: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(toe + Vector3.UP * REACH, toe + Vector3.DOWN * REACH, 1, _mezu._self_and_player())
	var ground := _mezu.get_world_3d().direct_space_state.intersect_ray(query)
	if ground.is_empty():
		return
	_leave_print(ground.position, ground.normal, toe - heel)
	if _mezu.in_scene or _mezu.state_machine.current_state.name in LOUD_STATES:
		return
	Dust.puff(_mezu.get_parent(), ground.position, DUST, _mezu.air_light())
	_mezu.SpotSound.play_at(_mezu.get_parent(), _mezu.hoof_sound, ground.position, HEARD, THUD)
	_mezu.SpotSound.play_at(_mezu.get_parent(), CLINK, _mezu.global_position + Vector3.UP * 1.3, HEARD, RATTLE)

## A hoof set down while he turns on the spot
func turned(side: int, heel: Vector3) -> void:
	var ahead := _skeleton.get_bone_global_pose(_toes[side]).origin - _skeleton.get_bone_global_pose(_bones[side]).origin
	_set_down(heel + _skeleton.global_basis * ahead, heel)

func _leave_print(at: Vector3, normal: Vector3, ahead: Vector3) -> void:
	var back := -ahead.slide(normal).normalized()
	if not back.is_normalized():
		return
	while _prints.size() >= MOST:
		var oldest: Variant = _prints.pop_front()
		if is_instance_valid(oldest):
			(oldest as Decal).queue_free()
	var mark: Decal = PRINT.instantiate()
	mark.size.y = DEEP
	_mezu.get_parent().add_child(mark)
	mark.global_transform = Transform3D(Basis(normal.cross(back), normal, back), at)
	_prints.append(mark)
	var fading := mark.create_tween()
	fading.tween_property(mark, ^"modulate:a", 0.0, FADES).set_delay(STAYS)
	fading.tween_callback(mark.queue_free)

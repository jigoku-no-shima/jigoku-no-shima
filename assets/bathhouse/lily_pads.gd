extends Node3D

const NEAR := 3.5
const BODY := 0.26
const GIVE := 6.0
const BACK := 0.5
const TILT := 0.12
const SEEN := 75.0
const DEEP := 1.3

var _pads: Array[MeshInstance3D] = []
var _rests: Array[Vector3] = []
var _sizes: Array[float] = []
var _moved := false


func _ready() -> void:
	for pad: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.visibility_range_end = SEEN
		_pads.append(pad)
		_rests.append(pad.position)
		_sizes.append(pad.mesh.get_aabb().size.x * 0.5)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var close := player != null and is_visible_in_tree() and player.global_position.distance_to(global_position) < NEAR
	if not close and not _moved:
		return
	var here := to_local(player.global_position) if close else Vector3.INF
	var wades := close and here.y < 0.0 and here.y > -DEEP
	_moved = false
	for i in _pads.size():
		var pad := _pads[i]
		var before := pad.position
		var goal := before.move_toward(_rests[i], BACK * delta)
		if wades:
			goal = goal.move_toward(_apart(goal, here, _sizes[i] + BODY), GIVE * delta)
		for other in i:
			goal = _apart(goal, _pads[other].position, minf(_sizes[i] + _sizes[other], _rests[i].distance_to(_rests[other])))
		pad.position = goal
		var speed := (goal - before) / delta * TILT
		pad.rotation = pad.rotation.lerp(Vector3(speed.z, 0.0, -speed.x).limit_length(TILT), minf(delta * 8.0, 1.0))
		_moved = _moved or not goal.is_equal_approx(_rests[i]) or pad.rotation.length() > 0.001


func _apart(at: Vector3, from: Vector3, gap: float) -> Vector3:
	var way := (at - from) * Vector3(1.0, 0.0, 1.0)
	return at + way.normalized() * maxf(gap - way.length(), 0.0)

## The fire on Gozu's horns: hangs on his head, but the hot gas stays behind when he moves
extends MeshInstance3D

const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const Sim := preload("res://assets/vfx/live_fire/live_sim.gd")
const SOURCE := "res://characters/enemies/gozu/fire/gozu_fire.glsl"
const FACTS := 592
const LOOK := preload("res://characters/enemies/gozu/fire/gozu_fire.gdshader")
const GRID := Vector3i(72, 64, 96)
const CELL := 0.018
const TALL := GRID.y * CELL
const TUNE: Array[float] = [270.0, 0.62, 480.0, 0.7, 1.4, 16.0, 5.0, 9.0]
const LUMPS := 7.0
const LOW_FUEL := 0.45
const WIDE: Array[float] = [4.0, 3.6, 2.4]
const BELOW := 0.3
const BEHIND := 0.38
const DRAG := 0.3
const JUMP := 1.5
const SMALL := 0.2

## 0 out, 1 burning
var strength := 0.0

var _sim: Sim
var _look := ShaderMaterial.new()
var _head: Node3D
var _points: Array[Vector3] = []
var _before := Transform3D.IDENTITY

func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = BoxMesh.new()
	var half := Vector3(GRID.x, 0, GRID.z) / GRID.y * 0.5
	_look.shader = LOOK
	_look.set_shader_parameter(&"grid", Vector3(GRID))
	_look.set_shader_parameter(&"low_corner", -half)
	_look.set_shader_parameter(&"high_corner", half + Vector3.UP)
	material_override = _look
	custom_aabb = AABB(-half, half * 2.0 + Vector3.UP)
	visible = false

## points: base, middle and tip of one horn, then of the other, as they lie on head
static func on(parent: Node, head: Node3D, points: Array[Vector3]) -> MeshInstance3D:
	var fire: MeshInstance3D = new()
	fire._head = head
	fire._points = points
	parent.add_child(fire)
	return fire

func _enter_tree() -> void:
	LiveFire.hold()
	if Sim.can_run():
		Sim.prepare(SOURCE)

func _exit_tree() -> void:
	put_away()
	LiveFire.let_go()

func put_away() -> void:
	hide()
	if _sim != null:
		_look.set_shader_parameter(&"fire", null)
		_look.set_shader_parameter(&"glow", null)
		_give_back()
		_sim = null
		LiveFire.others -= 1

func _give_back() -> void:
	Sim.give(_sim)
	Sim.drop_spare(SOURCE)

func light() -> void:
	if _sim != null:
		return
	_sim = Sim.take(GRID, SOURCE, FACTS)
	_sim.start_cold()
	_look.set_shader_parameter(&"fire", _sim.fire)
	_look.set_shader_parameter(&"glow", _sim.glow)
	LiveFire.others += 1
	_place()
	_before = global_transform
	show()

func _process(delta: float) -> void:
	if _sim == null or delta <= 0.0:
		return
	_place()
	var count := _sim.steps(delta)
	if count == 0:
		return
	_sim.run_steps(count, _now(count))
	_before = global_transform

func _place() -> void:
	var middle := _head.global_transform * ((_points[1] + _points[4]) * 0.5)
	var back := ((get_parent().get_parent() as Node3D).global_basis.z * Vector3(1, 0, 1)).normalized()
	var turn := Basis(Vector3.UP.cross(back), Vector3.UP, back)
	global_transform = Transform3D(turn.scaled(Vector3.ONE * TALL), middle + Vector3.DOWN * BELOW + back * BEHIND)

func _to_cells(spot: Vector3) -> Vector3:
	return global_transform.affine_inverse() * spot * GRID.y + Vector3(GRID.x, 0, GRID.z) * 0.5

func _now(count: int) -> PackedFloat32Array:
	var horns := PackedFloat32Array()
	var lowest := INF
	for i in 6:
		var at := _to_cells(_head.global_transform * _points[i])
		lowest = minf(lowest, at.y)
		horns.append_array([at.x, at.y, at.z, WIDE[i % 3] * lerpf(0.55, 1.0, strength) * smoothstep(0.0, SMALL, strength)])
	lowest = clampf(lowest - 3.0, 0.0, GRID.y * 0.4)
	_look.set_shader_parameter(&"base", lowest / GRID.y)
	var data := PackedFloat32Array([GRID.x, GRID.y, GRID.z, 0.0, 0.0, 0.0, 0.0, 0.0, strength, 0.0, LUMPS, 0.0, LOW_FUEL, 1.0, lerpf(3.5, 1.0, minf(strength, 1.0)), 0.0])
	data.append_array(TUNE)
	var none := PackedFloat32Array()
	none.resize(12)
	data.append_array(none)
	data.append_array([1.0, lowest, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0])
	data.append_array(_drift(count))
	data.append_array(horns)
	none.resize(64)
	data.append_array(none)
	return data

## Where a cell's gas was one step ago, in the cells of that moment
func _drift(count: int) -> PackedFloat32Array:
	var here := global_transform
	var move := here.origin - _before.origin
	if move.length() > JUMP:
		move = Vector3.ZERO
	var turned := angle_difference(_before.basis.get_euler().y, here.basis.get_euler().y) / count
	var there := Transform3D(here.basis.rotated(Vector3.UP, -turned), here.origin - move / count)
	var cells := Transform3D(Basis.from_scale(Vector3.ONE * GRID.y), Vector3(GRID.x, 0, GRID.z) * 0.5)
	var back := cells * there.affine_inverse() * Transform3D(Basis(), -move / count * (1.0 - DRAG)) * here * cells.affine_inverse()
	var data := PackedFloat32Array()
	for column in [back.basis.x, back.basis.y, back.basis.z]:
		data.append_array([column.x, column.y, column.z, 0.0])
	data.append_array([back.origin.x, back.origin.y, back.origin.z, 1.0])
	return data

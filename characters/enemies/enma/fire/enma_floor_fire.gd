## One body of fire that lies on the arena floor, for the wedges and the thrown scroll
extends MeshInstance3D

const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const Sim := preload("res://assets/vfx/live_fire/live_sim.gd")
const SOURCE := "res://characters/enemies/enma/fire/enma_fire.glsl"
const PAINT := preload("res://characters/enemies/gozu/fire/gozu_fire.gdshader")

var _grid: Vector3i
var _cell := 0.05
var _sim: Sim
var _look := ShaderMaterial.new()


## Has the card ready before the first fire
static func warm_up(grid: Vector3i, count: int) -> void:
	Sim.prepare(SOURCE)
	var made: Array[RefCounted] = []
	for i in count:
		made.append(Sim.take(grid, SOURCE))
	for sim in made:
		Sim.give(sim)


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = BoxMesh.new()
	_look.shader = PAINT
	_look.render_priority = 1
	_look.set_shader_parameter(&"foot", 0.05)
	_look.set_shader_parameter(&"solid", 38.0)
	_look.set_shader_parameter(&"soot", 0.5)
	material_override = _look


## Where the first cell's corner lies on its parent, looking along out
func _light(grid: Vector3i, cell: float, corner: Vector3, out: Vector3) -> void:
	_grid = grid
	_cell = cell
	var tall := grid.y * cell
	var half := Vector3(grid.x, 0, grid.z) / grid.y * 0.5
	var side := out.cross(Vector3.UP)
	transform = Transform3D(Basis(out, Vector3.UP, side).scaled(Vector3.ONE * tall), corner + out * half.x * tall)
	_look.set_shader_parameter(&"grid", Vector3(grid))
	_look.set_shader_parameter(&"low_corner", -half)
	_look.set_shader_parameter(&"high_corner", half + Vector3.UP)
	custom_aabb = AABB(-half, half * 2.0 + Vector3.UP)
	_sim = Sim.take(grid, SOURCE)
	_sim.start_cold()
	LiveFire.others += 1
	_look.set_shader_parameter(&"fire", _sim.fire)
	_look.set_shader_parameter(&"glow", _sim.glow)


func _enter_tree() -> void:
	LiveFire.hold()


func _exit_tree() -> void:
	if _sim != null:
		material_override = null
		Sim.give(_sim)
		_sim = null
		LiveFire.others -= 1
	LiveFire.let_go()


func _push() -> PackedFloat32Array:
	var none := PackedFloat32Array()
	none.resize(12)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.velocity.length() < 0.2:
		return none
	var feet := global_transform.affine_inverse() * player.global_position * _grid.y + Vector3(_grid.x, 0, _grid.z) * 0.5
	if feet.x < 0.0 or feet.z < 0.0 or feet.x > _grid.x or feet.z > _grid.z or absf(feet.y) > _grid.y:
		return none
	var move := global_basis.orthonormalized().inverse() * player.velocity / _cell
	return PackedFloat32Array([feet.x, feet.y + 0.15 / _cell, feet.z, 0.5 / _cell, feet.x, feet.y + 0.95 / _cell, feet.z, 0.0, move.x, move.y, move.z, 1.0])

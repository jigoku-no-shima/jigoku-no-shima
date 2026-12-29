## One body of fire over a wedge of the arena floor
extends "res://characters/enemies/enma/fire/enma_floor_fire.gd"

const GRID := Vector3i(144, 48, 152)
const CELL := 0.06
const BEFORE := 0.4
const TUNE: Array[float] = [360.0, 0.55, 620.0, 0.6, 4.0, 18.0, 1.2, 10.0]
const LUMPS := 6.0
const LOW_FUEL := 0.12
const RIM_FUEL := 0.5
const PEAKS := 1.0
const KICK := 900.0
const CLUMPS := 7.5
const LOW_FLAMES := 0.42
const DIES := 0.6
const GONE := 1.2
const LIGHT := 1.5

var _lamp := OmniLight3D.new()
var _apex := 0.0
var _rings := Vector2.ZERO
var _half_angle := 0.0
var _stay := 0.0
var _age := 0.0


static func burn(parent: Node3D, turn: float, rings: Vector2, half_angle: float, seconds: float) -> MeshInstance3D:
	var fire: MeshInstance3D = new()
	fire._rings = rings
	fire._half_angle = half_angle
	fire._stay = seconds
	parent.add_child(fire)
	fire._begin(turn)
	return fire


func _begin(turn: float) -> void:
	var out := Vector3.FORWARD.rotated(Vector3.UP, turn)
	var from := _rings.x * cos(_half_angle) - BEFORE
	_apex = -from / CELL
	_light(GRID, CELL, out * from, out)
	_lamp.light_color = Color(1.0, 0.45, 0.15)
	_lamp.omni_range = 6.0
	_lamp.light_energy = 0.0
	_lamp.position.y = 1.2 / (GRID.y * CELL)
	add_child(_lamp)


func go_out() -> void:
	_stay = minf(_stay, _age)


func _process(delta: float) -> void:
	_age += delta
	if _age > _stay + GONE:
		queue_free()
		return
	_lamp.light_energy = LIGHT * smoothstep(0.0, 0.25, _age) * (1.0 - smoothstep(_stay, _stay + DIES, _age))
	_sim.run(delta, _now())


func _now() -> PackedFloat32Array:
	var data := PackedFloat32Array([GRID.x, GRID.y, GRID.z, 0.0, 0.0, 0.0, 0.0, LOW_FLAMES, 0.0, 0.0, LUMPS, 3.0, LOW_FUEL, RIM_FUEL, PEAKS, KICK])
	data.append_array(TUNE)
	data.append_array(_push())
	data.append_array([_apex, GRID.z * 0.5, _rings.x / CELL, _rings.y / CELL, _half_angle, clampf((_age - _stay) / DIES, 0.0, 1.0), _age, CLUMPS])
	return data

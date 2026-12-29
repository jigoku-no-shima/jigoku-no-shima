## One body of fire on the part of the thrown scroll that lies on the floor. It burns where the
## paper burns: paper_left in live_fire_passes.glslinc is the one of enma_sheet_shape.gdshaderinc
extends "res://characters/enemies/enma/fire/enma_floor_fire.gd"

const GRID := Vector3i(448, 40, 64)
const CELL := 0.04
const BEFORE := 0.4
const TUNE: Array[float] = [440.0, 0.62, 640.0, 0.6, 3.5, 20.0, 1.5, 11.0]
const LUMPS := 6.0
const LOW_FUEL := 0.3
const RIM_FUEL := 0.9
const PEAKS := 0.8
const KICK := 1500.0
const CLUMPS := 8.0
const LOW_FLAMES := 0.16

var burnt := 0.0

var _from := 0.0
var _last := 0
var _hangs := 0.0
var _wide := 0.0
var _age := 0.0


## from: metres along the paper where it reaches the floor. at: how far that is from its parent
static func burn(parent: Node3D, from: float, at: float, long: float, wide: float) -> MeshInstance3D:
	var fire: MeshInstance3D = new()
	fire._from = from - BEFORE
	fire._hangs = from
	fire._wide = wide
	fire.reach(long)
	parent.add_child(fire)
	fire._light(GRID, CELL, Vector3.FORWARD * (at - BEFORE), Vector3.FORWARD)
	return fire


func reach(long: float) -> void:
	_last = clampi(ceili((long + BEFORE * 2.0) / CELL / 8.0) * 8, 8, GRID.x)


func _process(delta: float) -> void:
	_age += delta
	_sim.run_steps(_sim.steps(delta), _now(), 0, _last)


func _now() -> PackedFloat32Array:
	var data := PackedFloat32Array([GRID.x, GRID.y, GRID.z, _hangs, 0.0, 0.0, 0.0, LOW_FLAMES, _from, CELL, LUMPS, 3.0, LOW_FUEL, RIM_FUEL, PEAKS, KICK])
	data.append_array(TUNE)
	data.append_array(_push())
	data.append_array([0.0, GRID.z * 0.5, _wide * 0.5 / CELL, _last, -1.0, burnt, _age, CLUMPS])
	return data

class_name SlimeFloor
extends MeshInstance3D

const SHADER := preload("res://characters/enemies/akaname_giant/slime_floor.gdshader")
const MOST := 14
const LIFT := 0.03
const CELLS := 90
const FIRST := 0.55
const APPEARS := 0.1
const GROWS := 1.85
const DRAIN := 1.6
const DRY_LOOK := 3.6
const DRY_RATE := 1.2
const WOBBLES := 0.36
const MELT := 0.7
const BITS := 0xFFFFFFFF

class Pool:
	var at: Vector2
	var size: float
	var age: float = 0.0
	var life: float
	var dry: float = 0.0

	func reach() -> float:
		var wide := lerpf(FIRST, size, smoothstep(0.0, GROWS, age))
		return lerpf(-WOBBLES, wide, minf(age / APPEARS, 1.0) * smoothstep(0.0, DRAIN, life - age))

	func grow(delta: float) -> void:
		age += delta
		dry = move_toward(dry, 1.0 - smoothstep(0.0, DRY_LOOK, life - age), delta * DRY_RATE)

var _pools: Array[Pool] = []
var _leftover: Array[Pool] = []
var _look := ShaderMaterial.new()

func _init(reach: float) -> void:
	top_level = true
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * reach * 2.0
	sheet.subdivide_width = CELLS
	sheet.subdivide_depth = CELLS
	mesh = sheet
	_look.shader = SHADER
	_look.set_shader_parameter(&"melt", MELT)
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	visible = false

func pour(_from: Vector3, to: Vector3, size: float, life: float) -> void:
	if _pools.size() >= MOST:
		_pools.pop_front()
	var pool := Pool.new()
	pool.at = Vector2(to.x, to.z)
	pool.size = size
	pool.life = life
	_pools.append(pool)
	_show()

func dry(seconds: float = DRAIN) -> void:
	for pool in _pools:
		pool.life = minf(pool.life, pool.age + seconds)

func clear() -> void:
	dry()
	_leftover.append_array(_pools)
	_pools.clear()
	_show()

func is_dry() -> bool:
	return _pools.is_empty()

func holds(point: Vector3) -> bool:
	var at := Vector2(point.x, point.z)
	return depth(at) > 0.0 and _noise(at * 1.9 + Vector2.ONE * 60.0) >= smoothstep(0.55, 1.0, _field(at).y) * 0.42

func depth(at: Vector2) -> float:
	return -_field(at).x - (_noise(at * 1.1 + Vector2.ONE * 40.0) - 0.5) * 0.5 - (_noise(at * 2.6 + Vector2.ONE * 90.0) - 0.5) * 0.18

func _field(at: Vector2) -> Vector2:
	var near := 99.0
	var dryness := 0.0
	for pool in _pools:
		var off := at.distance_to(pool.at) - pool.reach()
		var k := clampf(0.5 + 0.5 * (near - off) / MELT, 0.0, 1.0)
		near = lerpf(near, off, k) - MELT * k * (1.0 - k)
		dryness = lerpf(dryness, pool.dry, k)
	return Vector2(near, dryness)

func _hash(x: int, y: int) -> float:
	var n := ((x * 1597334673 ^ y * 3812015801) & BITS) * 1597334673 & BITS
	return (n >> 8) / 16777215.0

func _noise(at: Vector2) -> float:
	var x := floori(at.x)
	var y := floori(at.y)
	var u := smoothstep(0.0, 1.0, at.x - x)
	return lerpf(lerpf(_hash(x, y), _hash(x + 1, y), u), lerpf(_hash(x, y + 1), _hash(x + 1, y + 1), u), smoothstep(0.0, 1.0, at.y - y))

func _physics_process(delta: float) -> void:
	if not visible:
		return
	for pools: Array[Pool] in [_pools, _leftover]:
		for pool in pools.duplicate() as Array[Pool]:
			pool.grow(delta)
			if pool.age >= pool.life:
				pools.erase(pool)
	_show()

func _show() -> void:
	var seen: Array[Pool] = (_leftover + _pools).slice(-MOST)
	visible = not seen.is_empty()
	var drawn: PackedVector4Array = []
	for i in MOST:
		drawn.append(Vector4(seen[i].at.x, seen[i].at.y, seen[i].reach(), seen[i].dry) if i < seen.size() else Vector4.ZERO)
	_look.set_shader_parameter(&"pools", drawn)
	_look.set_shader_parameter(&"count", seen.size())

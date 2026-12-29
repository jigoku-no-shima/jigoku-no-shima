class_name SlimeFloor
extends MeshInstance3D

const SHADER := preload("res://characters/enemies/akaname_giant/slime_floor.gdshader")
const MOST := 14
const LIFT := 0.03
const CELLS := 90
const TAIL := 0.55
const DRAIN := 1.6
const RUN_SPEED := 6.5
const DRY_LOOK := 3.6

class Pool:
	var from: Vector2
	var to: Vector2
	var size: float
	var run: float
	var age: float = 0.0
	var life: float

	func ends() -> Vector4:
		var head := from.lerp(to, ease(clampf(age / run, 0.0, 1.0), 0.6))
		var tail := from.lerp(to, smoothstep(0.0, 1.0, clampf((age - run * 0.8) / 1.8, 0.0, 1.0)))
		return Vector4(tail.x, tail.y, head.x, head.y)

	func sizes() -> Vector2:
		var left := smoothstep(0.0, DRAIN, life - age)
		var spread := lerpf(TAIL, size, smoothstep(run * 0.55, run + 0.9, age)) * minf(age / 0.2, 1.0)
		return Vector2(lerpf(TAIL * 0.8, spread, smoothstep(run * 0.8, run + 1.8, age)) * minf(age / 0.2, 1.0), spread) * left

	func dryness() -> float:
		return 1.0 - smoothstep(0.0, DRY_LOOK, life - age)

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
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	visible = false

func pour(from: Vector3, to: Vector3, size: float, life: float) -> void:
	if _pools.size() >= MOST:
		_pools.pop_front()
	var pool := Pool.new()
	pool.from = Vector2(from.x, from.z)
	pool.to = Vector2(to.x, to.z)
	pool.size = size
	pool.run = maxf(pool.from.distance_to(pool.to) / RUN_SPEED, 0.05)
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
	return depth(Vector2(point.x, point.z)) > 0.0

func depth(at: Vector2) -> float:
	var most := -INF
	for pool in _pools:
		var ends := pool.ends()
		var sizes := pool.sizes()
		var tail := Vector2(ends.x, ends.y)
		var along := Vector2(ends.z, ends.w) - tail
		var h := clampf((at - tail).dot(along) / maxf(along.length_squared(), 0.0001), 0.0, 1.0)
		most = maxf(most, lerpf(sizes.x, sizes.y, h) - (at - tail - along * h).length())
	return most

func _physics_process(delta: float) -> void:
	if not visible:
		return
	for pools: Array[Pool] in [_pools, _leftover]:
		for pool in pools.duplicate() as Array[Pool]:
			pool.age += delta
			if pool.age >= pool.life:
				pools.erase(pool)
	_show()

func _show() -> void:
	var seen: Array[Pool] = (_leftover + _pools).slice(-MOST)
	visible = not seen.is_empty()
	var dryness: PackedFloat32Array = []
	var ends: PackedVector4Array = []
	var sizes: PackedVector2Array = []
	for i in MOST:
		ends.append(seen[i].ends() if i < seen.size() else Vector4.ZERO)
		sizes.append(seen[i].sizes() if i < seen.size() else Vector2.ZERO)
		dryness.append(seen[i].dryness() if i < seen.size() else 0.0)
	_look.set_shader_parameter(&"ends", ends)
	_look.set_shader_parameter(&"sizes", sizes)
	_look.set_shader_parameter(&"dryness", dryness)
	_look.set_shader_parameter(&"count", seen.size())

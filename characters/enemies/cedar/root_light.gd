## Gold light that runs from Cedar's roots through the earth into the forest: the ground opens over each root and closes again.
## The plants it passes glow for a moment. A new touch sends a new wave after the old one
extends MeshInstance3D

const LOOK := preload("res://characters/enemies/cedar/root_light.gdshader")
const ROOTS := preload("res://assets/forest/cedar_root_light.png")
const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const HUM := preload("res://assets/sfx/secrets/offering_glow.wav")
const Spot := preload("res://systems/audio/spot_sound.gd")
const TREES: Array[ShaderMaterial] = [preload("res://assets/wind/cedar_needles.tres"), preload("res://assets/wind/maple_a_leaves.tres"), preload("res://assets/wind/maple_b_leaves.tres")]
const SIDE := 26.0
const TALL := 12.0
const STARTS := 0.35
const RUNS := 4.6
const FARTHEST := 17.0
const FADES := 1.8
const GLOW := 1.15
const WAVES := 3
const LAMP_LIGHT := 1.6
const LAMP_STEP := 10.0 / 13.0
## Five of the painted roots, for the lamps, from the middle of the tree
const PATHS: Array[Array] = [
	[Vector2(-0.42, -0.43), Vector2(-1.03, -0.77), Vector2(-1.63, -1.25), Vector2(-2.31, -1.59), Vector2(-3.06, -1.45), Vector2(-3.73, -1.08), Vector2(-4.48, -0.96), Vector2(-5.21, -1.2), Vector2(-5.94, -1.44), Vector2(-6.71, -1.48), Vector2(-7.47, -1.57), Vector2(-8.08, -2.02), Vector2(-8.56, -2.62), Vector2(-9.23, -2.98)],
	[Vector2(-0, -0.42), Vector2(-0, -1.11), Vector2(-0.15, -1.87), Vector2(0.05, -2.61), Vector2(0.34, -3.32), Vector2(0.39, -4.08), Vector2(0.4, -4.85), Vector2(0.8, -5.49), Vector2(1.43, -5.94), Vector2(1.92, -6.52), Vector2(2.25, -7.22), Vector2(2.75, -7.8), Vector2(3.41, -8.19), Vector2(3.92, -8.75)],
	[Vector2(0.72, 0.1), Vector2(1.42, 0.12), Vector2(2.16, 0.31), Vector2(2.89, 0.57), Vector2(3.65, 0.7), Vector2(4.35, 0.99), Vector2(4.79, 1.61), Vector2(5.19, 2.27), Vector2(5.81, 2.71), Vector2(6.51, 3.03), Vector2(7.15, 3.46), Vector2(7.84, 3.78), Vector2(8.6, 3.71), Vector2(9.36, 3.57)],
	[Vector2(0.2, 0.29), Vector2(0.44, 0.94), Vector2(0.3, 1.68), Vector2(0.02, 2.39), Vector2(0.29, 3.08), Vector2(0.8, 3.66), Vector2(1.15, 4.35), Vector2(1.69, 4.87), Vector2(2.45, 4.98), Vector2(3.1, 5.34), Vector2(3.28, 6.08), Vector2(3.47, 6.82), Vector2(3.79, 7.52), Vector2(3.71, 8.28)],
	[Vector2(-0.76, 0.03), Vector2(-1.45, 0.16), Vector2(-2.22, 0.15), Vector2(-2.91, 0.44), Vector2(-3.28, 1.11), Vector2(-3.6, 1.81), Vector2(-4.07, 2.42), Vector2(-4.38, 3.12), Vector2(-4.45, 3.88), Vector2(-4.79, 4.56), Vector2(-5.48, 4.87), Vector2(-6.22, 5.08), Vector2(-6.88, 5.47), Vector2(-7.59, 5.75)],
]

var _tweens: Array[Tween] = [null, null, null]
var _waves := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _next := 0
var _plants: Array[ShaderMaterial] = []
var _lines: Array[PackedVector3Array] = []
var _lamps: Array[Array] = [[], [], []]
var _look := ShaderMaterial.new()

@onready var _tree := get_parent() as Node3D


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = LOOK
	_look.set_shader_parameter(&"roots", ROOTS)
	_look.set_shader_parameter(&"side", SIDE)
	material_override = _look
	hide()


func _exit_tree() -> void:
	_waves.fill(Vector2.ZERO)
	_show_waves()


func shine() -> void:
	if mesh == null:
		_fill_room()
		_find_plants()
		_find_lines()
	var which := _next
	_next = (_next + 1) % WAVES
	if _lamps[which].is_empty():
		_hang_lamps(which)
	if _tweens[which] != null:
		_tweens[which].kill()
	show()
	_tweens[which] = create_tween()
	_tweens[which].tween_method(_run.bind(which), 0.0, 1.0, RUNS + FADES).set_delay(STARTS)
	_tweens[which].tween_callback(_stop.bind(which))
	Spot.play_at(_tree, HUM, _tree.global_position + Vector3.UP * 0.5, 18.0, -8.0)


func _run(part: float, which: int) -> void:
	var now := part * (RUNS + FADES)
	var front := FARTHEST * pow(minf(now / RUNS, 1.0), 0.85)
	var strength := smoothstep(0.0, 0.25, now) * (1.0 - smoothstep(RUNS - 0.6, RUNS + FADES, now))
	_waves[which] = Vector2(front, strength)
	_show_waves()
	for i in _lines.size():
		var line := _lines[i]
		var at := clampf(front / LAMP_STEP, 0.0, line.size() - 1.001)
		var lamp: OmniLight3D = _lamps[which][i]
		lamp.global_position = line[int(at)].lerp(line[int(at) + 1], fposmod(at, 1.0))
		lamp.light_energy = strength * LAMP_LIGHT * (1.0 - smoothstep(line.size() - 4.0, line.size() - 1.5, at))


func _hang_lamps(which: int) -> void:
	for i in _lines.size():
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.66, 0.24)
		lamp.omni_range = 2.6
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps[which].append(lamp)


func _stop(which: int) -> void:
	_waves[which] = Vector2.ZERO
	_show_waves()
	visible = _waves != PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _show_waves() -> void:
	_look.set_shader_parameter(&"waves", _waves)
	var rings: PackedVector4Array = []
	for wave in _waves:
		rings.append(Vector4(global_position.x, global_position.z, wave.x, wave.y * GLOW))
	for plant in _plants:
		plant.set_shader_parameter(&"gold_rings", rings)


func _find_plants() -> void:
	_plants.assign(TREES)
	for push in get_tree().get_nodes_in_group(&"plant_push"):
		for look: ShaderMaterial in push.get(&"_looks"):
			if not look in _plants:
				_plants.append(look)


func _fill_room() -> void:
	global_transform = Transform3D(Basis(Vector3.UP, _tree.global_rotation.y), _tree.global_position)
	var room := BoxMesh.new()
	room.size = Vector3(SIDE, TALL, SIDE)
	mesh = room
	Fall.know_ground(_look)


func _find_lines() -> void:
	var ignored: Array[RID] = []
	for body in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(&"camera_ignore") + [_tree]:
		if body is CollisionObject3D:
			ignored.append((body as CollisionObject3D).get_rid())
	for path in PATHS:
		var line: PackedVector3Array = []
		for point: Vector2 in path:
			var spot := global_transform * Vector3(point.x, 0.0, point.y)
			spot.y = _tree.call(&"_ground", spot, ignored) + 0.45
			line.append(spot)
		_lines.append(line)

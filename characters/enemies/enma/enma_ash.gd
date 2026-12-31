extends Node3D

const LOOK := preload("res://characters/enemies/enma/enma_ash.gdshader")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const Debris := preload("res://systems/combat/debris.gd")
const FIRE_SOUND := preload("res://assets/sfx/seal/fire.wav")
const WIND_SOUND := preload("res://assets/sfx/seal/gust.wav")
const CROWN_SOUND := preload("res://assets/sfx/world/halo_land.wav")
const CROWN_BURNS := preload("res://assets/sfx/world/fire_out.wav")
const TALL := 4.7
const STAMP_FALLS := 1.85
const BURN := Vector2(1.35, 4.1)
const CRUMBLE := Vector2(4.35, 6.15)
const CROWN_FALLS := 4.72
const CROWN_GOES := Vector2(7.7, 8.7)
const HEAP_GOES := 2.8
const HEAP_LASTS := 13.0
const GRAVITY := 11.0
const HEAP := preload("res://characters/enemies/enma/enma_heap.gdshader")
const ASH := Color(0.5, 0.47, 0.46)
const BLAZES: Array[Array] = [[1.4, 0.35, 1.25, 10, 1.9], [2.1, 1.3, 1.2, 8, 1.5], [2.8, 2.5, 1.0, 7, 1.2], [3.4, 3.5, 0.75, 5, 0.9]]

var _boss: Boss
var _model: Node3D
var _looks: Array[ShaderMaterial] = []
var _crown_look: ShaderMaterial
var _crown: Node3D
var _crown_size := Vector3.ONE
var _speed := Vector3.ZERO
var _tumble := Vector3.ZERO
var _wobble := 0.0
var _rolled := 0.0
var _rests := false
var _flakes: GPUParticles3D
var _puffs: GPUParticles3D
var _heap: MeshInstance3D


func begin(boss: Boss) -> void:
	_boss = boss
	_model = boss.get_node(^"Model")
	boss.get_parent().add_child(self)
	global_transform = Transform3D(Basis(Vector3.UP, boss.global_rotation.y), boss.global_position)
	_flakes = _make_flakes()
	_puffs = _make_puffs()
	_at(BURN.x, _catch_fire)
	_at(STAMP_FALLS, _lose_stamp)
	for blaze in BLAZES:
		_at(blaze[0], _blaze.bind(blaze[1], blaze[2], blaze[3], blaze[4]))
	_at(CRUMBLE.x, _crumble)
	_at(CROWN_FALLS, _drop_crown)
	_at(CRUMBLE.y, _drift.bind(false))
	_at(CROWN_GOES.x, _burn_crown)
	_at(HEAP_LASTS, queue_free)


func crown_place() -> Vector3:
	return _crown.global_position if _crown != null else Vector3.INF


func wind() -> Vector3:
	return (global_basis.x * -0.92 + global_basis.z * 0.38).normalized()


func _at(seconds: float, step: Callable) -> void:
	create_tween().tween_callback(step).set_delay(seconds)


func _run(what: StringName, on: Array[ShaderMaterial], seconds: float) -> void:
	create_tween().tween_method(func(amount: float) -> void:
		for look in on:
			look.set_shader_parameter(what, amount), 0.0, 1.0, seconds)


func _paint(mesh: MeshInstance3D) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = LOOK
	var own := mesh.get_active_material(0) as ShaderMaterial
	var paint: Texture2D = own.get_shader_parameter(&"paint") if own != null else null
	look.set_shader_parameter(&"painted", 1.0 if paint != null else 0.0)
	look.set_shader_parameter(&"skin", paint)
	look.set_shader_parameter(&"foot", global_position.y)
	look.set_shader_parameter(&"tall", TALL)
	look.set_shader_parameter(&"middle", global_position)
	look.set_shader_parameter(&"wind", wind())
	return look


func _catch_fire() -> void:
	if not is_instance_valid(_boss):
		return
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"crown" or not mesh.visible:
			continue
		var look := _paint(mesh)
		mesh.material_override = look
		_looks.append(look)
	_run(&"burn", _looks, BURN.y - BURN.x)
	Spot.play_at(self, FIRE_SOUND, global_position + Vector3.UP, 80.0)


func _lose_stamp() -> void:
	if is_instance_valid(_boss):
		(_boss as EnmaBoss).look.lose_stamp()


func _blaze(high: float, reach: float, count: int, size: float) -> void:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + randf() * 0.6) / count) * reach * randf_range(0.75, 1.05) + Vector3.UP * randf_range(-0.2, 0.3))
	Flames.spawn(self, global_position + Vector3.UP * high, spots, Vector2(size * 0.6, size), 1.5, 1.6)
	Sparks.burst(self, global_position + Vector3.UP * high, 26, Vector2(1.5, 4.5), reach, 1.6)


func _crumble() -> void:
	_run(&"gone", _looks, CRUMBLE.y - CRUMBLE.x)
	_drift(true)
	Spot.play_at(self, WIND_SOUND, global_position + Vector3.UP, 80.0)
	for cloud: GPUParticles3D in [_flakes, _puffs]:
		create_tween().tween_property(cloud, ^"position:y", 0.5, CRUMBLE.y - CRUMBLE.x)
	_heap = MeshInstance3D.new()
	_heap.mesh = _mound(Vector3(3.6, 0.8, 3.0))
	var ashes := ShaderMaterial.new()
	ashes.shader = HEAP
	ashes.set_shader_parameter(&"ash", ASH * 0.8)
	_heap.material_override = ashes
	_heap.layers = EnmaBoss.BODY_LAYER
	add_child(_heap)
	_heap.position.y = -0.4
	var tween := create_tween()
	tween.tween_property(_heap, ^"position:y", -0.02, CRUMBLE.y - CRUMBLE.x).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_heap, ^"scale:y", 0.02, HEAP_GOES).set_delay(0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_heap.hide)


func _drift(on: bool) -> void:
	_flakes.emitting = on
	_puffs.emitting = on


func _drop_crown() -> void:
	if not is_instance_valid(_boss):
		return
	var worn: MeshInstance3D = _model.find_child("crown", true, false)
	var box := worn.mesh.get_aabb()
	_crown = Node3D.new()
	add_child(_crown)
	_crown.global_transform = Transform3D(worn.global_basis, worn.global_transform * box.get_center())
	_crown_size = box.size * worn.global_basis.get_scale()
	var fallen := MeshInstance3D.new()
	fallen.mesh = worn.mesh
	fallen.layers = worn.layers
	fallen.material_override = worn.get_active_material(0)
	_crown.add_child(fallen)
	fallen.position = -box.get_center()
	worn.hide()
	_speed = -global_basis.z * 1.75 + Vector3.UP * 1.2 + global_basis.x * 0.35
	_tumble = global_basis.x * -2.4 + global_basis.z * 0.9


func _physics_process(delta: float) -> void:
	if _crown == null or _rests:
		return
	var floor_height := global_position.y + _crown_size.y * 0.5
	if _wobble > 0.0:
		_wobble = maxf(_wobble - delta * 0.42, 0.0)
		_rolled += delta * (7.0 + 14.0 * (1.0 - _wobble))
		_speed = _speed.move_toward(Vector3.ZERO, delta * 3.0)
		var lean := 0.06 + _wobble * 0.5
		var tilt := Vector3(cos(_rolled), 0.0, sin(_rolled))
		var size := _crown.global_basis.get_scale()
		_crown.global_basis = (Basis(tilt, lean) * Basis(Vector3.UP, global_rotation.y + 0.5)).scaled(size)
		_crown.global_position += _speed * delta
		_crown.global_position.y = floor_height + sin(lean) * _crown_size.x * 0.24
		_rests = _wobble <= 0.0
		return
	_speed.y -= GRAVITY * delta
	_crown.global_position += _speed * delta
	_crown.global_basis = Basis(_tumble.normalized(), _tumble.length() * delta) * _crown.global_basis
	if _crown.global_position.y > floor_height + 0.12:
		return
	Spot.play_at(self, CROWN_SOUND, _crown.global_position, 80.0, 0.0 if _speed.y < -3.0 else -7.0)
	GroundBurst.spawn(get_parent(), _crown.global_position - Vector3.UP * _crown_size.y * 0.5, 0.5, 0.0, 0.6)
	_wobble = 0.75
	_speed *= Vector3(0.45, 0.0, 0.45)


func _burn_crown() -> void:
	if _crown == null:
		return
	var fallen := _crown.get_child(0) as MeshInstance3D
	_crown_look = _paint(fallen)
	_crown_look.set_shader_parameter(&"foot", global_position.y - 0.1)
	_crown_look.set_shader_parameter(&"tall", 0.9)
	_crown_look.set_shader_parameter(&"middle", _crown.global_position)
	fallen.material_override = _crown_look
	var only: Array[ShaderMaterial] = [_crown_look]
	_run(&"burn", only, 0.5)
	create_tween().tween_callback(_run.bind(&"gone", only, CROWN_GOES.y - CROWN_GOES.x - 0.4)).set_delay(0.4)
	create_tween().tween_callback(_crown.hide).set_delay(CROWN_GOES.y - CROWN_GOES.x)
	Sparks.burst(self, _crown.global_position, 30, Vector2(0.8, 3.0), 0.5, 1.8)
	Spot.play_at(self, CROWN_BURNS, _crown.global_position, 80.0)


func _make_flakes() -> GPUParticles3D:
	var flakes := _cloud(Sparks.make(420, 2.8, 0.1, Vector2(2.2, 5.5), 1.0, 24.0, -0.5))
	flakes.draw_pass_1 = Debris.pick(Debris.Kind.CHIP, Vector3(0.24, 0.02, 0.17))
	flakes.material_override = Debris.look(ASH, 6.0, 0.3)
	return flakes


func _make_puffs() -> GPUParticles3D:
	var puffs := _cloud(Sparks.make(46, 2.4, 1.5, Vector2(1.2, 3.0), 1.0, 22.0, 0.2))
	var motion := puffs.process_material as ParticleProcessMaterial
	var look := (puffs.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	look.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	look.albedo_color = Color(0.5, 0.4, 0.35, 0.6)
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.5
	Debris.paint_puffs(look, motion)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.8), Color(1.0, 1.0, 1.0, 0.0)])
	(motion.color_ramp as GradientTexture1D).gradient = fade
	return puffs


func _cloud(cloud: GPUParticles3D) -> GPUParticles3D:
	var motion := cloud.process_material as ParticleProcessMaterial
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(1.2, 0.6, 0.9)
	motion.direction = global_basis.inverse() * (wind() + Vector3.UP * 0.35)
	add_child(cloud)
	cloud.position.y = 3.9
	return cloud


func _mound(size: Vector3) -> ArrayMesh:
	var rough := FastNoiseLite.new()
	rough.seed = 7
	rough.frequency = 0.55
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 21:
		for step in 49:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (step % 48) / 48.0) * ring / 20.0
			var bumps := rough.get_noise_2d(out.x * 3.0, out.z * 3.0)
			var high := pow(1.0 - smoothstep(0.0, 1.0, out.length()), 1.3) * (1.0 + bumps * 0.5) - 0.06 * out.length()
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(out.x * size.x * 0.5 * (1.0 + bumps * 0.25), high * size.y, out.z * size.z * 0.5 * (1.0 + bumps * 0.25)))
	for ring in 20:
		for step in 48:
			var at := ring * 49 + step
			for corner: int in [at, at + 1, at + 49, at + 1, at + 50, at + 49]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()

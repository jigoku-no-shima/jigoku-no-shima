class_name FireBarrier
extends ArenaBarrier

@export var color: Color = Color(1, 0.3, 0.05)
@export var hot: Color = Color(1, 0.85, 0.4)
@export var prop: PackedScene
@export var prop_scale: float = 0.5
@export var prop_spacing: float = 7.0
@export var glow_scale: float = 1.0
@export var smoke: Color = Color(0.07, 0.05, 0.04)

const HEIGHT := 6.0
const TALL := 8.4
const SHIMMER_H := 7.0
var _mat: ShaderMaterial
var _inner: ShaderMaterial
var _sparks: GPUParticles3D
var _lights: Array[OmniLight3D] = []
var _props: Node3D
var _char: Decal
var _embers: Array[Decal] = []
var _smoke: GPUParticles3D
var _shimmer: ShaderMaterial
var _flare_sparks: Array[GPUParticles3D] = []
var _flare_a := Vector4.ZERO
var _flare_s := Vector4.ZERO
var _flare_slot := 0
var _flare_wait := 1.0
var _heat := 0.0
var _clock := 0.0

func _build() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = TALL
	mesh.radial_segments = 96
	mesh.rings = 6
	mesh.cap_top = false
	mesh.cap_bottom = false
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://systems/combat/fire_barrier.gdshader")
	_mat.set_shader_parameter(&"color", color)
	_mat.set_shader_parameter(&"hot", hot)
	_mat.set_shader_parameter(&"height", HEIGHT)
	_mat.set_shader_parameter(&"period", float(roundi(TAU * radius * 0.225) * 2))
	_mat.set_shader_parameter(&"rise", 0.0)
	_mat.set_shader_parameter(&"mesh_h", TALL)
	_mat.set_shader_parameter(&"flare_w", 1.8 / (TAU * radius))
	var wall := MeshInstance3D.new()
	wall.mesh = mesh
	wall.material_override = _mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.position.y = TALL * 0.5 - 1.2
	add_child(wall)
	var inner_mesh := mesh.duplicate() as CylinderMesh
	inner_mesh.top_radius = radius - 0.35
	inner_mesh.bottom_radius = radius - 0.35
	_inner = _mat.duplicate() as ShaderMaterial
	_inner.set_shader_parameter(&"seed", 37.0)
	_inner.set_shader_parameter(&"speed", 1.3)
	_inner.set_shader_parameter(&"layer", 0.6)
	_inner.set_shader_parameter(&"height", HEIGHT * 0.75)
	_inner.set_shader_parameter(&"mesh_h", TALL - HEIGHT * 0.25)
	_inner.set_shader_parameter(&"flare_s", Vector4.ZERO)
	var inner := MeshInstance3D.new()
	inner.mesh = inner_mesh
	inner.material_override = _inner
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.position.y = TALL * 0.5 - 1.2
	add_child(inner)
	_sparks = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius
	pm.emission_ring_inner_radius = radius - 0.4
	pm.emission_ring_height = 0.6
	pm.direction = Vector3.UP
	pm.spread = 6.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.3, 0)
	pm.radial_accel_min = 0.4
	pm.radial_accel_max = 0.9
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(hot.r, hot.g, hot.b, 1))
	ramp.set_color(1, Color(color.r, color.g, color.b, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	_sparks.process_material = pm
	_sparks.amount = 420
	_sparks.lifetime = 1.6
	_sparks.visibility_aabb = AABB(Vector3(-radius - 2, -2, -radius - 2), Vector3(radius * 2 + 4, 12, radius * 2 + 4))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_texture = _spark_tex()
	qm.disable_fog = true
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_color = Color(1.4, 1.4, 1.4) * glow_scale
	quad.material = qm
	_sparks.draw_pass_1 = quad
	_sparks.emitting = false
	add_child(_sparks)
	for i in 8:
		var light := OmniLight3D.new()
		var ang := TAU * i / 8.0
		light.position = Vector3(sin(ang), 0, cos(ang)) * (radius - 1.0) + Vector3.UP * 1.5
		light.light_color = color
		light.omni_range = 8.0
		light.light_energy = 0.0
		add_child(light)
		_lights.append(light)
	_props = Node3D.new()
	add_child(_props)
	if prop != null:
		var count := maxi(roundi(TAU * radius / prop_spacing), 3)
		for i in count:
			var ang := TAU * (i + 0.5) / count
			var spot := global_position + Vector3(sin(ang), 0, cos(ang)) * (radius + 0.6)
			spot.y = maxf(ArenaBarrier.low_ground(self, spot, 0.6), global_position.y - 0.1)
			var part := prop.instantiate() as Node3D
			_props.add_child(part)
			part.global_transform = Transform3D(Basis(Vector3.UP, ang).scaled(Vector3.ONE * prop_scale), spot)
	_props.position.y = -3.0
	_build_extras()

func _raise() -> void:
	super()
	_sparks.emitting = true
	_smoke.emitting = true
	_flare_wait = 0.9
	var tw := _tween().set_parallel()
	tw.tween_method(_set_rise, 0.0, 1.15, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_method(_set_rise, 1.15, 1.0, 0.4)
	var st := _tween()
	st.tween_method(_set_strength, 3.0, 1.0, 1.2)
	var ht := _tween()
	ht.tween_property(self, ^"_heat", 1.0, 0.5)
	var ct := _tween()
	ct.tween_property(_char, ^"modulate:a", 1.0, 0.5)
	ct.parallel().tween_property(_char, ^"emission_energy", 2.5 * glow_scale, 0.15)
	ct.tween_property(_char, ^"emission_energy", 0.9 * glow_scale, 1.0)
	for light in _lights:
		var lt := _tween()
		lt.tween_property(light, ^"light_energy", 5.0 * glow_scale, 0.15)
		lt.tween_property(light, ^"light_energy", 1.6 * glow_scale, 1.0)
	_tween().tween_property(_props, ^"position:y", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _lower() -> void:
	super()
	_sparks.emitting = false
	_smoke.emitting = false
	_tween().tween_method(_set_rise, float(_mat.get_shader_parameter(&"rise")), 0.0, 1.0).set_ease(Tween.EASE_IN)
	for light in _lights:
		_tween().tween_property(light, ^"light_energy", 0.0, 1.0)
	_tween().tween_property(_props, ^"position:y", -3.0, 1.0).set_ease(Tween.EASE_IN)
	_tween().tween_property(self, ^"_heat", 0.0, 1.2)
	for i in 4:
		_tween().tween_method(_set_flare.bind(i), _flare_s[i], 0.0, 0.3)
	var ct := _tween()
	ct.tween_property(_char, ^"emission_energy", 0.0, 0.8)
	ct.parallel().tween_property(_char, ^"modulate:a", 0.0, 3.0)


func _set_rise(v: float) -> void:
	_mat.set_shader_parameter(&"rise", v)
	_inner.set_shader_parameter(&"rise", v * 0.9)

func _set_strength(v: float) -> void:
	_mat.set_shader_parameter(&"strength", v * glow_scale)
	_inner.set_shader_parameter(&"strength", v * glow_scale)

var _flare_lights: Array[OmniLight3D] = []

func _build_extras() -> void:
	var reach := radius + 3.0
	var span := radius * 2.0 + 4.0
	var big := AABB(Vector3(-span, -2, -span), Vector3(span * 2.0, 12, span * 2.0))
	_char = Decal.new()
	_char.size = Vector3(reach * 2.0, 2.4, reach * 2.0)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.35
	var size := 512
	var px := size / (reach * 2.0)
	var albedo := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var lit := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var w := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5) / px
			var d := w.length() - radius
			var n := noise.get_noise_2dv(w) * 0.5 + 0.5
			var burn := (1.0 - smoothstep(0.6 + n * 1.2, 1.4 + n * 1.6, absf(d))) * (0.65 + 0.35 * n)
			albedo.set_pixel(x, y, Color(0.04, 0.03, 0.025, clampf(burn * 0.9, 0.0, 1.0)))
			var g := (1.0 - smoothstep(0.0, 0.7 + n * 0.5, absf(d + 0.1))) * (0.5 + 0.5 * n)
			lit.set_pixel(x, y, Color(color.r * g, color.g * g, color.b * g, g))
	_char.texture_albedo = ImageTexture.create_from_image(albedo)
	_char.texture_emission = ImageTexture.create_from_image(lit)
	_char.albedo_mix = 1.0
	_char.normal_fade = 0.6
	_char.upper_fade = 0.5
	_char.lower_fade = 0.3
	_char.modulate = Color(1, 1, 1, 0)
	_char.emission_energy = 0.0
	add_child(_char)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 2:
		var img := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
		var epx := 1024 / (reach * 2.0)
		for i in int(TAU * radius * 14.0):
			var a := rng.randf() * TAU
			var r := radius - 0.15 + rng.randfn(0.0, 0.45)
			var c := Vector2i(int(512 + sin(a) * r * epx), int(512 + cos(a) * r * epx))
			var e := hot.lerp(color, rng.randf()) * rng.randf_range(0.5, 1.0)
			var s := rng.randi_range(0, 1)
			img.fill_rect(Rect2i(c.x - s, c.y - s, s * 2 + 1, s * 2 + 1), Color(e.r, e.g, e.b, 1.0))
		var ember := Decal.new()
		ember.size = _char.size
		var tex := ImageTexture.create_from_image(img)
		ember.texture_albedo = tex
		ember.texture_emission = tex
		ember.albedo_mix = 0.3
		ember.normal_fade = 0.6
		ember.upper_fade = 0.5
		ember.lower_fade = 0.3
		ember.emission_energy = 0.0
		ember.modulate = Color(1, 1, 1, 0)
		add_child(ember)
		_embers.append(ember)
	_build_smoke(big)
	for i in 4:
		var fs := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.9, 0.3, 0.2)
		pm.direction = Vector3.UP
		pm.spread = 14.0
		pm.initial_velocity_min = 2.5
		pm.initial_velocity_max = 5.0
		pm.gravity = Vector3(0, -1.5, 0)
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		pm.color_ramp = (_sparks.process_material as ParticleProcessMaterial).color_ramp
		fs.process_material = pm
		fs.draw_pass_1 = _sparks.draw_pass_1
		fs.amount = 45
		fs.lifetime = 1.3
		fs.one_shot = true
		fs.explosiveness = 0.75
		fs.emitting = false
		fs.visible = false
		fs.visibility_aabb = big
		add_child(fs)
		_flare_sparks.append(fs)
		var fl := OmniLight3D.new()
		fl.light_color = color.lerp(hot, 0.4)
		fl.omni_range = 9.0
		fl.light_energy = 0.0
		add_child(fl)
		_flare_lights.append(fl)
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = SHIMMER_H
	cyl.radial_segments = 96
	cyl.rings = 4
	cyl.cap_top = false
	cyl.cap_bottom = false
	_shimmer = ShaderMaterial.new()
	_shimmer.shader = preload("res://systems/combat/fire_shimmer.gdshader")
	_shimmer.render_priority = -1
	_shimmer.set_shader_parameter(&"height", SHIMMER_H)
	_shimmer.set_shader_parameter(&"period", float(roundi(TAU * radius * 2.0)))
	var sh := MeshInstance3D.new()
	sh.mesh = cyl
	sh.material_override = _shimmer
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position.y = SHIMMER_H * 0.5 + 0.3
	add_child(sh)

func _build_smoke(big: AABB) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius + 0.2
	pm.emission_ring_inner_radius = radius - 0.4
	pm.emission_ring_height = 0.8
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.2, 0)
	pm.radial_accel_min = 0.05
	pm.radial_accel_max = 0.2
	pm.damping_min = 0.05
	pm.damping_max = 0.15
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.25
	pm.turbulence_noise_scale = 3.0
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -20.0
	pm.angular_velocity_max = 20.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.8)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_color = smoke
	qm.albedo_texture = _puff_tex()
	qm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	qm.distance_fade_min_distance = 2.0
	qm.distance_fade_max_distance = 6.0
	quad.material = qm
	_smoke = GPUParticles3D.new()
	_smoke.process_material = pm
	_smoke.draw_pass_1 = quad
	_smoke.amount = 70
	_smoke.lifetime = 3.5
	_smoke.emitting = false
	_smoke.visibility_aabb = big
	add_child(_smoke)
	_smoke.position.y = 3.4

func _flare() -> void:
	var i := _flare_slot
	_flare_slot = (_flare_slot + 1) % 4
	var ang := randf() * TAU
	_flare_a[i] = fposmod(ang / TAU + 0.5, 1.0) - 0.5
	var peak := randf_range(0.7, 1.0)
	var tw := _tween()
	tw.tween_method(_set_flare.bind(i), 0.0, peak, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(_set_flare.bind(i), peak, 0.0, 1.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	var spot := Vector3(sin(ang), 0, cos(ang)) * radius
	var fs := _flare_sparks[i]
	fs.transform = Transform3D(Basis(Vector3.UP, ang), spot + Vector3.UP * 0.8)
	fs.visible = true
	fs.restart()
	create_tween().tween_interval(fs.lifetime + 0.2).finished.connect(func() -> void:
		fs.emitting = false
		fs.visible = false)
	_flare_lights[i].position = spot * ((radius - 1.2) / radius) + Vector3.UP * 2.2

func _set_flare(v: float, i: int) -> void:
	_flare_s[i] = v

func _spark_tex() -> Texture2D:
	var size := 32
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = clampf(a * a * 0.7 + smoothstep(0.55, 0.85, a) * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(a, a, a, a))
	return ImageTexture.create_from_image(img)

func _puff_tex() -> Texture2D:
	var size := 128
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - d) * 1.6 - 0.2, 0.0, 1.0) * smoothstep(0.35, 0.75, n)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	_clock += delta
	if _up:
		_flare_wait -= delta
		if _flare_wait <= 0.0:
			_flare()
			_flare_wait = randf_range(0.6, 1.6)
	_mat.set_shader_parameter(&"flare_a", _flare_a)
	_mat.set_shader_parameter(&"flare_s", _flare_s)
	for i in 4:
		_flare_lights[i].light_energy = _flare_s[i] * 4.0 * glow_scale
	var e1 := 0.75 + 0.25 * sin(_clock * 6.1) * sin(_clock * 2.3 + 1.0)
	var e2 := 0.75 + 0.25 * sin(_clock * 5.3 + 2.0) * sin(_clock * 3.7)
	_embers[0].emission_energy = _heat * 2.2 * glow_scale * e1
	_embers[1].emission_energy = _heat * 2.2 * glow_scale * e2
	_embers[0].modulate.a = _heat
	_embers[1].modulate.a = _heat
	_shimmer.set_shader_parameter(&"strength", _heat)

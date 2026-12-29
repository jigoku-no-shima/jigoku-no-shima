class_name FireBarrier
extends ArenaBarrier

@export var color: Color = Color(1, 0.3, 0.05)
@export var hot: Color = Color(1, 0.85, 0.4)
@export var prop: PackedScene
@export var prop_scale: float = 0.5
@export var prop_spacing: float = 7.0
@export var glow_scale: float = 1.0

@export_group("Light")
@export var light_energy: float = 1.6
@export var light_range: float = 8.0
@export var light_height: float = 1.5
@export_range(0.0, 1.0) var light_hot: float = 0.0
@export_range(0.0, 1.0) var scorch: float = 0.9

const RingFire := preload("res://systems/combat/ring_fire.gd")
const HEIGHT := 6.0
const THICK := 2.5
const SET_BACK := 0.3
const HEART := 0.5
const PLACES := 48
const STEEP := 0.8
const SHIMMER_H := 7.0
var _fire: RingFire
var _sparks: GPUParticles3D
var _lights: Array[OmniLight3D] = []
var _props: Node3D
var _char: Decal
var _embers: Array[Decal] = []
var _shimmer: ShaderMaterial
var _haze: MeshInstance3D
var _flare_sparks: Array[GPUParticles3D] = []
var _flare_a := Vector4.ZERO
var _flare_s := Vector4.ZERO
var _flare_slot := 0
var _flare_wait := 1.0
var _heat := 0.0
var _clock := 0.0
var _raised := false

func _build() -> void:
	_fire = RingFire.new()
	_fire.radius = radius + SET_BACK
	_fire.tall = HEIGHT
	_fire.thick = THICK
	_fire.color = color
	_fire.hot = hot
	_fire.heart = HEART
	_fire.ground = _ground()
	_fire.rise = 0.0
	add_child(_fire)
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
		light.position = Vector3(sin(ang), 0, cos(ang)) * (radius - 1.0) + Vector3.UP * light_height
		light.light_color = color.lerp(hot, light_hot)
		light.omni_range = light_range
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
	_fire.fed = true
	_raised = true
	_flare_wait = 0.9
	var tw := _tween().set_parallel()
	tw.tween_method(_set_rise, _fire.rise, 1.15, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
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
		lt.tween_property(light, ^"light_energy", light_energy * 3.125 * glow_scale, 0.15)
		lt.tween_property(light, ^"light_energy", light_energy * glow_scale, 1.0)
	_tween().tween_property(_props, ^"position:y", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _lower() -> void:
	super()
	_sparks.emitting = false
	_fire.fed = false
	_raised = false
	_tween().tween_method(_set_rise, _fire.rise, 0.0, 1.0).set_ease(Tween.EASE_IN)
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
	_fire.rise = v

func _set_strength(v: float) -> void:
	_fire.heat(v)

func _ground() -> PackedFloat32Array:
	var found := PackedFloat32Array()
	var space := get_world_3d().direct_space_state
	for k in PLACES:
		var ang := TAU * (k + 0.5) / PLACES
		var spot := global_position + Vector3(sin(ang), 0, cos(ang)) * (radius - 0.1)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * STEEP, spot + Vector3.DOWN * 2.0, 1))
		found.append(hit.position.y - global_position.y if not hit.is_empty() else 0.0)
	return found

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
		Save.keep_drawing()
		for x in size:
			var w := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5) / px
			var d := w.length() - radius
			var n := noise.get_noise_2dv(w) * 0.5 + 0.5
			var burn := (1.0 - smoothstep(0.6 + n * 1.2, 1.4 + n * 1.6, absf(d))) * (0.65 + 0.35 * n)
			albedo.set_pixel(x, y, Color(0.04, 0.03, 0.025, clampf(burn * scorch, 0.0, 1.0)))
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
			var middle := Vector2(512.0 + sin(a) * r * epx, 512.0 + cos(a) * r * epx)
			var c := Vector2i(middle)
			var e := hot.lerp(color, rng.randf()) * rng.randf_range(0.5, 1.0)
			var s := rng.randf_range(1.1, 2.0)
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var away := (Vector2(c) + Vector2(dx, dy) + Vector2.ONE * 0.5 - middle).length()
					var glow := exp(-away * away / (s * s)) * smoothstep(3.0, 1.5, away)
					if glow > img.get_pixel(c.x + dx, c.y + dy).a:
						img.set_pixel(c.x + dx, c.y + dy, Color(e.r * glow, e.g * glow, e.b * glow, glow))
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
	sh.visible = false
	_haze = sh
	add_child(sh)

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
		Save.keep_drawing()
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = clampf(a * a * 0.7 + smoothstep(0.55, 0.85, a) * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(a, a, a, a))
	return ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	_clock += delta
	if _raised:
		_flare_wait -= delta
		if _flare_wait <= 0.0:
			_flare()
			_flare_wait = randf_range(0.6, 1.6)
	_fire.surge(_flare_a, _flare_s, 1.8 / (TAU * radius))
	for i in 4:
		_flare_lights[i].light_energy = _flare_s[i] * 4.0 * glow_scale
	var e1 := 0.75 + 0.25 * sin(_clock * 6.1) * sin(_clock * 2.3 + 1.0)
	var e2 := 0.75 + 0.25 * sin(_clock * 5.3 + 2.0) * sin(_clock * 3.7)
	_embers[0].emission_energy = _heat * 2.2 * glow_scale * e1
	_embers[1].emission_energy = _heat * 2.2 * glow_scale * e2
	_embers[0].modulate.a = _heat
	_embers[1].modulate.a = _heat
	_shimmer.set_shader_parameter(&"strength", _heat)
	_haze.visible = _heat > 0.0

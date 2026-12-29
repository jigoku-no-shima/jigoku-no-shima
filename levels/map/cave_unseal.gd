extends Node3D

const ROPE_LOOK := preload("res://levels/map/seal_rope.gdshader")
const PAPER_LOOK := preload("res://levels/map/seal_paper.gdshader")
const FLAME_LOOK := preload("res://assets/vfx/live_fire/small_fire.tres")
const PULSE_LOOK := preload("res://levels/map/seal_pulse.gdshader")
const Spot := preload("res://systems/audio/spot_sound.gd")
const Fall := preload("res://levels/map/seal_fall.gd")
const FIRE_SOUND := preload("res://assets/sfx/seal/fire.wav")
const SNAP_SOUND := preload("res://assets/sfx/seal/snap.wav")
const BIG_SNAP_SOUND := preload("res://assets/sfx/seal/snap_big.wav")
const GUST_SOUND := preload("res://assets/sfx/seal/gust.wav")
const HEAR := 80.0
const FLAME := Color(1.0, 0.5, 0.12)
const HOT := Color(1.0, 0.8, 0.4)
const EMBER_END := Color(0.8, 0.15, 0.05, 0.0)
const DARK := Color(0.004, 0.003, 0.01)
const CHARMS := ["shide_*", "ofuda_*"]
const KNOT := Vector2(1.85, 1.7)
const HALF_SPAN := 4.35

enum Rope { TOP, MID, LOW, CROSS }

@export var seal: Node3D
@export var boss: ArenaBoss
@export var delay: float = 1.0
@export var wake_seconds: float = 0.7
@export var fire_speed: float = 3.9
@export var burn_length: float = 3.0
@export var eat_speed: float = 1.9
@export var charm_seconds: float = 0.65
@export var snap_seconds: Vector3 = Vector3(3.2, 2.55, 2.2)
@export var flash_seconds: float = 0.6
@export var settle_seconds: float = 1.9
@export var flare_energy: float = 16.0
@export var rope_center: Vector3 = Vector3(0.0, 2.35, -0.37)

@onready var _shot: Marker3D = $Shot
@onready var _flare: OmniLight3D = $Flare

var _beaten := false
var _burning := false
var _clock := 0.0
var _flash := 0.0
var _place := Transform3D.IDENTITY
var _ropes: Array[ShaderMaterial] = []
var _charms: Array[Dictionary] = []
var _points: Array[Dictionary] = []
var _flames: GPUParticles3D
var _fall: Fall
var _blaze := MultiMeshInstance3D.new()

func _ready() -> void:
	set_process(false)
	_flare.light_energy = 0.0
	_flare.hide()
	if not is_instance_valid(boss) or not is_instance_valid(seal):
		_remove()
		return
	boss.beaten.connect(_on_beaten)
	boss.tree_exiting.connect(_on_boss_gone)

func _on_beaten() -> void:
	if _beaten:
		return
	_beaten = true
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_start)

func _on_boss_gone() -> void:
	if not _beaten:
		_remove()

func _remove() -> void:
	if is_instance_valid(seal):
		seal.queue_free()
	queue_free()

func _start() -> void:
	if _burning:
		return
	_burning = true
	var cutscene := _cutscene()
	if cutscene == null:
		_burn()
	else:
		cutscene.play(_shot.global_transform, _burn)

func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene

func _shake(strength: float, seconds: float) -> void:
	var cutscene := _cutscene()
	if cutscene != null:
		cutscene.shake(strength, seconds)

func charms() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if not is_instance_valid(seal):
		return found
	for pattern: String in CHARMS:
		for charm: MeshInstance3D in seal.find_children(pattern, "MeshInstance3D", true, false):
			found.append(charm)
	return found

func _burn() -> float:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_instance_valid(seal):
		queue_free()
		return 0.0
	var body := seal as CollisionObject3D
	if body != null:
		body.collision_layer = 0
		body.collision_mask = 0
	_place = seal.global_transform
	var player := get_tree().get_first_node_in_group(&"player") as CollisionObject3D
	var skip: Array[RID] = []
	if player != null:
		skip.append(player.get_rid())
	_fall = Fall.new(_place, get_world_3d().direct_space_state, skip)
	_sound(FIRE_SOUND)
	_dress_ropes()
	_dress_charms()
	_plan_flames()
	_flames = _make_flames()
	_add(_flames, Vector3.ZERO)
	_flare.show()
	set_process(true)
	var gone := snap_seconds.x + HALF_SPAN / eat_speed + 0.2
	var tween := create_tween().set_parallel()
	tween.tween_callback(_seep).set_delay(0.1)
	tween.tween_callback(_burst.bind(Vector3(0.0, 0.7, -0.2), 26, 0.4)).set_delay(wake_seconds)
	for rope: int in [Rope.LOW, Rope.MID, Rope.TOP]:
		tween.tween_callback(_snap.bind(rope)).set_delay(snap_seconds[rope])
	tween.tween_callback(_breathe_out).set_delay(snap_seconds.x)
	tween.tween_property(self, ^"_flash", flare_energy, 0.12).set_delay(snap_seconds.x + flash_seconds)
	tween.tween_callback(_scatter).set_delay(snap_seconds.x + flash_seconds)
	tween.tween_property(self, ^"_flash", 0.0, 1.3).set_delay(snap_seconds.x + flash_seconds + 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_drop_seal).set_delay(gone)
	tween.chain().tween_interval(settle_seconds + 1.5)
	tween.chain().tween_callback(queue_free)
	return snap_seconds.x + flash_seconds + settle_seconds

func _process(delta: float) -> void:
	_clock += delta
	var fire := maxf(_clock - wake_seconds, 0.0) * fire_speed
	var strain := smoothstep(0.0, wake_seconds, _clock) * 0.35 + smoothstep(snap_seconds.x - 0.7, snap_seconds.x, _clock) * 0.65
	_fall.tick(delta, (Vector3.ONE * _clock - snap_seconds) * eat_speed)
	for look in _ropes:
		look.set_shader_parameter(&"nodes", _fall.spots)
		look.set_shader_parameter(&"fire", fire)
		look.set_shader_parameter(&"strain", strain)
		look.set_shader_parameter(&"snapped", Vector3.ONE * _clock - snap_seconds)
	for charm in _charms:
		_burn_charm(charm, fire, delta)
	_place_blaze(fire)
	_feed_flames(fire, delta)
	var spread := clampf(fire / 7.8, 0.0, 1.0)
	var flicker := 0.85 + 0.15 * sin(_clock * 23.0) * sin(_clock * 9.1)
	var left := 1.0 - smoothstep(snap_seconds.x, snap_seconds.x + 0.9, _clock)
	var hush := 1.0 - 0.7 * smoothstep(snap_seconds.x - 0.45, snap_seconds.x - 0.05, _clock)
	_flare.light_energy = (0.5 * smoothstep(0.0, wake_seconds, _clock) + 4.5 * spread) * flicker * left * hush + _flash

func fuse(rope: int, at: Vector3) -> float:
	var side := absf(at.x)
	match rope:
		Rope.TOP:
			return minf(5.84 + side, 6.07 + absf(side - 3.63))
		Rope.LOW:
			return 0.3 + side
	return side

func _dress_ropes() -> void:
	var ropes := seal.find_child("ropes", true, false) as MeshInstance3D
	if ropes == null:
		return
	var tagged := ArrayMesh.new()
	for surface in ropes.mesh.get_surface_count():
		var arrays := ropes.mesh.surface_get_arrays(surface)
		arrays[Mesh.ARRAY_TEX_UV] = _rope_tags(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
		tagged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var look := ShaderMaterial.new()
		look.shader = ROPE_LOOK
		look.set_shader_parameter(&"base", _tint(ropes.mesh.surface_get_material(surface)))
		look.set_shader_parameter(&"burn_length", burn_length)
		look.set_shader_parameter(&"eat_speed", eat_speed)
		look.set_shader_parameter(&"rope_half", HALF_SPAN)
		look.set_shader_parameter(&"rope_swing", 0.07)
		look.set_shader_parameter(&"snapped", -snap_seconds)
		tagged.surface_set_material(surface, look)
		_ropes.append(look)
	ropes.mesh = tagged
	ropes.extra_cull_margin = 4.0

func _rope_tags(points: PackedVector3Array, order: PackedInt32Array) -> PackedVector2Array:
	var parent := {}
	var keys: Array[Vector3i] = []
	for point in points:
		var key := Vector3i((point * 2000.0).round())
		keys.append(key)
		parent[key] = key
	for i in range(0, order.size(), 3):
		var a := _root_of(parent, keys[order[i]])
		parent[_root_of(parent, keys[order[i + 1]])] = a
		parent[_root_of(parent, keys[order[i + 2]])] = a
	var bounds := {}
	for i in points.size():
		var key := _root_of(parent, keys[i])
		if bounds.has(key):
			bounds[key] = (bounds[key] as AABB).expand(points[i])
		else:
			bounds[key] = AABB(points[i], Vector3.ZERO)
	var tags := PackedVector2Array()
	for i in points.size():
		tags.append(Vector2(_rope_kind(bounds[_root_of(parent, keys[i])]), 0.0))
	return tags

func _root_of(parent: Dictionary, key: Vector3i) -> Vector3i:
	while parent[key] != key:
		parent[key] = parent[parent[key]]
		key = parent[key]
	return key

func _rope_kind(bounds: AABB) -> int:
	var middle := bounds.get_center()
	if bounds.size.x < 4.0 and absf(middle.x) < 3.0:
		return Rope.CROSS
	if middle.y > 3.0:
		return Rope.TOP
	return Rope.MID if middle.y > 0.85 else Rope.LOW

func _tint(look: Material) -> Color:
	return (look as ShaderMaterial).get_shader_parameter(&"albedo") if look is ShaderMaterial else (look as BaseMaterial3D).albedo_color

func _dress_charms() -> void:
	for charm in charms():
		var at := _place.affine_inverse() * charm.global_position
		var rope := Rope.TOP if at.y > 3.0 else (Rope.MID if at.y > 0.85 else Rope.LOW)
		var looks: Array[ShaderMaterial] = []
		for surface in charm.mesh.get_surface_count():
			var look := ShaderMaterial.new()
			look.shader = PAPER_LOOK
			look.set_shader_parameter(&"base", _tint(charm.mesh.surface_get_material(surface)))
			look.set_shader_parameter(&"drop", 0.8)
			look.set_shader_parameter(&"size", charm.mesh.get_aabb().size.y)
			look.set_shader_parameter(&"top", Vector3.ZERO)
			look.set_shader_parameter(&"flap", 0.11)
			look.set_shader_parameter(&"seed", at.x * 3.7 + at.y)
			charm.set_surface_override_material(surface, look)
			looks.append(look)
		_charms.append({"node": charm, "looks": looks, "fuse": fuse(rope, at), "burn": 0.0, "spin": randf_range(-3.0, 3.0), "rest": charm.rotation, "lead": String(charm.name).begins_with("ofuda")})

func _burn_charm(charm: Dictionary, fire: float, delta: float) -> void:
	var node := charm["node"] as MeshInstance3D
	if not node.visible:
		return
	var was: float = charm["burn"]
	var burn := clampf((fire - float(charm["fuse"])) / fire_speed / charm_seconds, 0.0, 1.0)
	charm["burn"] = burn
	if was == 0.0 and burn > 0.0:
		_burst(_place.affine_inverse() * node.global_position + Vector3.DOWN * 0.45, 7, 0.15)
	for look: ShaderMaterial in charm["looks"]:
		look.set_shader_parameter(&"burn", burn)
		if charm["lead"]:
			look.set_shader_parameter(&"heat", smoothstep(0.0, wake_seconds, _clock) * (0.75 + 0.25 * sin(_clock * 19.0)))
	var fear := smoothstep(0.0, wake_seconds, _clock) * (1.0 - burn)
	var rest: Vector3 = charm["rest"]
	node.rotation = rest + Vector3(0.32 + 0.12 * sin(_clock * 21.0 + rest.y * 90.0 + float(charm["fuse"]) * 5.0), 0.0, 0.1 * sin(_clock * 17.0 + float(charm["fuse"]) * 3.0)) * fear
	if burn > 0.55:
		node.position += Vector3(float(charm["spin"]) * 0.12, 0.9, 0.7) * delta
		node.rotation.y = rest.y + float(charm["spin"]) * (burn - 0.55)
	if burn >= 1.0:
		node.hide()

func _plan_flames() -> void:
	var lines := {Rope.TOP: [3.95, 0.5, -0.37], Rope.MID: [0.99, 0.12, -0.24], Rope.LOW: [0.54, 0.08, -0.51]}
	for rope: int in lines:
		var line := PackedVector3Array()
		var burns := PackedFloat32Array()
		for i in 41:
			var side := lerpf(-HALF_SPAN, HALF_SPAN, i / 40.0)
			line.append(Vector3(side, lines[rope][0] + lines[rope][1] * pow(side / HALF_SPAN, 2.0), lines[rope][2]))
			burns.append(fuse(rope, line[i]))
		_add_line(rope, line, burns)
	for way: float in [-1.0, 1.0]:
		var up := PackedVector3Array()
		var down := PackedVector3Array()
		var up_burns := PackedFloat32Array()
		var down_burns := PackedFloat32Array()
		for i in 25:
			var rise := Vector2(0.28, -0.14).lerp(Vector2(3.63, 4.31), i / 24.0)
			var fall := Vector2(0.0, 3.98).lerp(Vector2(3.72, -0.14), i / 24.0)
			up.append(Vector3(rise.x * way, rise.y, -0.37))
			up_burns.append(0.5 + rise.distance_to(Vector2(0.28, -0.14)))
			down.append(Vector3(fall.x * way, fall.y, -0.37))
			down_burns.append(2.9 + fall.distance_to(KNOT))
		_add_line(Rope.CROSS, up, up_burns)
		_add_line(Rope.CROSS, down, down_burns)
	var box := BoxMesh.new()
	box.size = Vector3(1.7, 3.0, 1.7)
	_blaze.multimesh = MultiMesh.new()
	_blaze.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_blaze.multimesh.mesh = box
	_blaze.multimesh.instance_count = _points.size()
	_blaze.material_override = FLAME_LOOK
	_blaze.custom_aabb = AABB(Vector3(-7.0, -3.0, -5.0), Vector3(14.0, 11.0, 10.0))
	_blaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blaze)
	_blaze.global_transform = _place
	_place_blaze(0.0)

func _place_blaze(fire: float) -> void:
	for i in _blaze.multimesh.instance_count:
		var point := _points[i]
		var rope: int = point["rope"]
		var at: Vector3 = point["at"]
		var lit := fire - float(point["fuse"])
		var grow := smoothstep(0.0, 0.45, lit) * (1.0 - 0.45 * smoothstep(0.8, 2.4, lit))
		if rope == Rope.CROSS:
			grow *= 1.0 - smoothstep(burn_length - 0.7, burn_length + 0.2, lit)
		else:
			var loose: float = _clock - snap_seconds[rope]
			if loose > 0.0:
				grow *= 1.3 * smoothstep(0.0, 0.35, absf(at.x) - loose * eat_speed)
				at = _fall.spot(rope, at.x)
		var size := maxf(grow * (1.5 if rope == Rope.TOP else 1.15) * (0.8 + 0.4 * fposmod(i * 0.618, 1.0)), 0.001)
		_blaze.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at + Vector3.DOWN * 0.1))

func _add_line(rope: Rope, line: PackedVector3Array, burns: PackedFloat32Array) -> void:
	for i in line.size():
		_points.append({"rope": rope, "at": line[i], "fuse": burns[i]})

func _feed_flames(fire: float, delta: float) -> void:
	for point in _points:
		var lit := fire - float(point["fuse"])
		if lit <= 0.0:
			continue
		var at: Vector3 = point["at"]
		var rate := lerpf(12.0, 1.5, clampf(lit / 1.2, 0.0, 1.0))
		if point["rope"] == Rope.CROSS:
			if lit > burn_length:
				continue
			rate *= 0.5
		else:
			var loose: float = _clock - snap_seconds[int(point["rope"])]
			if loose > 0.0:
				if absf(at.x) < loose * eat_speed:
					continue
				at = _fall.spot(int(point["rope"]), at.x)
				rate = 30.0
		if randf() < rate * delta:
			var jitter := Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))
			_flames.emit_particle(Transform3D(Basis.IDENTITY, at + jitter), Vector3(randf_range(-0.2, 0.2), randf_range(0.7, 1.7), randf_range(0.0, 0.4)), Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)

func _snap(rope: Rope) -> void:
	var big := rope == Rope.TOP
	_fall.snap(rope, 0.3 * (1.0 if big else 0.35))
	_sound(BIG_SNAP_SOUND if big else SNAP_SOUND)
	_burst(Vector3(0.0, [3.95, 1.0, 0.55][rope], -0.3), 70 if big else 26, 0.3)
	_shake(0.14 if big else 0.04, 0.9 if big else 0.3)

func _add(effect: GPUParticles3D, at: Vector3) -> void:
	add_child(effect)
	effect.global_transform = _place * Transform3D(Basis.IDENTITY, at)

func _play_once(effect: GPUParticles3D, at: Vector3, burst: float) -> void:
	effect.one_shot = true
	effect.explosiveness = burst
	effect.emitting = false
	_add(effect, at)
	effect.restart()
	effect.finished.connect(effect.queue_free)

func _burst(at: Vector3, amount: int, area: float) -> void:
	var sparks := _particles(amount, 1.1, 0.13, _ramp([HOT, FLAME, EMBER_END]), true)
	var motion := sparks.process_material as ParticleProcessMaterial
	motion.emission_box_extents = Vector3.ONE * area
	motion.direction = Vector3(0.0, 0.5, 1.0)
	motion.spread = 75.0
	motion.initial_velocity_min = 1.0
	motion.initial_velocity_max = 4.5
	motion.gravity = Vector3(0.0, -3.0, 0.0)
	motion.damping_min = 1.0
	motion.damping_max = 2.0
	_play_once(sparks, at, 1.0)

func _seep() -> void:
	var wisps := _particles(26, 1.8, 1.7, _ramp([Color(DARK, 0.0), Color(DARK, 0.4), Color(DARK, 0.0)]), false)
	var motion := wisps.process_material as ParticleProcessMaterial
	motion.emission_box_extents = Vector3(3.6, 1.4, 0.2)
	motion.direction = Vector3(0.0, 0.1, 1.0)
	motion.spread = 20.0
	motion.initial_velocity_min = 0.4
	motion.initial_velocity_max = 1.0
	_play_once(wisps, Vector3(0.0, 1.8, -1.6), 0.0)

func _sound(sound: AudioStream) -> void:
	Spot.play_at(get_parent(), sound, _place * rope_center, HEAR)

func _breathe_out() -> void:
	_sound(GUST_SOUND)
	var gust := _particles(130, 1.5, 2.8, _ramp([Color(DARK, 0.0), Color(DARK, 0.75), Color(DARK, 0.45), Color(DARK, 0.0)]), false)
	var motion := gust.process_material as ParticleProcessMaterial
	motion.emission_box_extents = Vector3(3.4, 1.9, 0.8)
	motion.direction = Vector3(0.0, 0.05, 1.0)
	motion.spread = 28.0
	motion.initial_velocity_min = 4.0
	motion.initial_velocity_max = 12.0
	motion.damping_min = 3.0
	motion.damping_max = 6.0
	motion.scale_curve = _growth(0.45, 1.6)
	_play_once(gust, Vector3(0.0, 2.1, -2.4), 0.85)
	var look := ShaderMaterial.new()
	look.shader = PULSE_LOOK
	var ring := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 26.0
	ring.mesh = quad
	ring.material_override = look
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_transform = _place * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.1, -0.5))
	var tween := create_tween()
	tween.tween_method(func(spread: float) -> void: look.set_shader_parameter(&"spread", spread), 0.0, 1.0, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(ring.queue_free)

func _scatter() -> void:
	var embers := _particles(200, 3.0, 0.16, _ramp([HOT, FLAME, FLAME, EMBER_END]), true)
	var motion := embers.process_material as ParticleProcessMaterial
	motion.emission_box_extents = Vector3(4.2, 2.2, 0.3)
	motion.direction = Vector3(0.25, 0.35, 1.0)
	motion.spread = 40.0
	motion.initial_velocity_min = 1.0
	motion.initial_velocity_max = 5.5
	motion.gravity = Vector3(2.8, 0.7, 1.2)
	motion.scale_min = 0.35
	motion.scale_max = 1.5
	motion.damping_min = 0.2
	motion.damping_max = 0.6
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 1.2
	motion.turbulence_noise_scale = 3.0
	_play_once(embers, rope_center, 0.9)

func _drop_seal() -> void:
	_charms.clear()
	if is_instance_valid(seal):
		seal.queue_free()

func _make_flames() -> GPUParticles3D:
	var flames := _particles(700, 0.6, 0.5, _ramp([Color(HOT, 0.0), Color(HOT, 0.8), Color(FLAME, 0.55), EMBER_END]), true)
	var motion := flames.process_material as ParticleProcessMaterial
	motion.gravity = Vector3(0.0, 1.5, 0.0)
	motion.scale_curve = _growth(1.0, 0.25)
	flames.emitting = false
	return flames

func _ramp(colors: Array[Color]) -> GradientTexture1D:
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / (colors.size() - 1))
	ramp.offsets = offsets
	ramp.colors = PackedColorArray(colors)
	var texture := GradientTexture1D.new()
	texture.gradient = ramp
	return texture

func _growth(from: float, to: float) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = maxf(from, to)
	curve.add_point(Vector2(0.0, from))
	curve.add_point(Vector2(1.0, to))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture

func _particles(amount: int, lifetime: float, size: float, ramp: GradientTexture1D, glowing: bool) -> GPUParticles3D:
	var effect := GPUParticles3D.new()
	effect.amount = amount
	effect.lifetime = lifetime
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.visibility_aabb = AABB(Vector3(-12.0, -6.0, -8.0), Vector3(24.0, 18.0, 28.0))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.gravity = Vector3.ZERO
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	motion.color_ramp = ramp
	motion.lifetime_randomness = 0.4
	effect.process_material = motion
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.disable_fog = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.albedo_texture = GroundBurst._soft_dot()
	if glowing:
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	else:
		look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		look.distance_fade_min_distance = 1.0
		look.distance_fade_max_distance = 4.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = look
	effect.draw_pass_1 = quad
	return effect

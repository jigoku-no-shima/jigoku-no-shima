extends Node3D

const EMBER := Color(1.0, 0.62, 0.2)
const EMBER_END := Color(0.8, 0.15, 0.05, 0.0)
const BURN_START := Color(1.0, 0.5, 0.1, 0.0)
const BURN_GLOW := Color(1.0, 0.45, 0.1, 0.85)
const BURN_END := Color(0.1, 0.06, 0.05, 1.0)
const CHARMS := ["shide_*", "ofuda_*"]

@export var seal: Node3D
@export var boss: ArenaBoss
@export var delay: float = 1.0
@export var peak_seconds: float = 0.3
@export var fade_seconds: float = 1.4
@export var flare_energy: float = 16.0
@export var ember_area: Vector3 = Vector3(4.3, 2.35, 0.3)
@export var ember_center: Vector3 = Vector3(0.0, 2.35, -0.37)
@export var spread_per_meter: float = 0.12
@export var charm_seconds: float = 0.6
@export var charm_glow_energy: float = 4.0
@export var settle_seconds: float = 0.6

@onready var _shot: Marker3D = $Shot
@onready var _flare: OmniLight3D = $Flare

var _beaten := false
var _burning := false

func _ready() -> void:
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
	get_tree().create_timer(delay, false).timeout.connect(_start)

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
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if cutscene == null:
		_burn()
	else:
		cutscene.play(_shot.global_transform, _burn)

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
	var from := _viewer()
	var list := charms()
	var last := 0.0
	if not list.is_empty():
		var first := list[0]
		for charm in list:
			if _flat_distance(charm.global_position, from) < _flat_distance(first.global_position, from):
				first = charm
		for charm in list:
			var wait := first.global_position.distance_to(charm.global_position) * spread_per_meter
			last = maxf(last, wait)
			_burn_charm(charm, wait)
		last += charm_seconds
	_flare.show()
	var tween := create_tween()
	if last > 0.0:
		tween.tween_property(_flare, ^"light_energy", charm_glow_energy, last)
	tween.tween_callback(_burn_ropes)
	return last + peak_seconds + fade_seconds + settle_seconds

func _viewer() -> Vector3:
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		return eye.global_position
	return _shot.global_position

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

func _burn_charm(charm: MeshInstance3D, wait: float) -> void:
	var burn := StandardMaterial3D.new()
	burn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burn.cull_mode = BaseMaterial3D.CULL_DISABLED
	burn.albedo_color = BURN_START
	var tween := create_tween()
	tween.tween_interval(wait)
	tween.tween_callback(_ignite.bind(charm, burn))
	tween.tween_property(burn, ^"albedo_color", BURN_GLOW, charm_seconds * 0.3)
	tween.tween_property(burn, ^"albedo_color", BURN_END, charm_seconds * 0.7)
	tween.parallel().tween_property(charm, ^"scale:y", 0.05, charm_seconds * 0.7).set_ease(Tween.EASE_IN)
	tween.tween_callback(charm.hide)

func _ignite(charm: MeshInstance3D, burn: StandardMaterial3D) -> void:
	charm.material_overlay = burn
	var sparks := _make_embers(12, 0.8, Vector3.ONE * 0.12, 0.04)
	add_child(sparks)
	sparks.global_position = charm.global_position + Vector3.DOWN * 0.3
	sparks.restart()
	sparks.finished.connect(sparks.queue_free)

func _burn_ropes() -> void:
	var embers := _make_embers(220, 1.6, ember_area, 0.08)
	add_child(embers)
	embers.position = ember_center
	embers.restart()
	var tween := create_tween()
	tween.tween_property(_flare, ^"light_energy", flare_energy, peak_seconds).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_drop_seal)
	tween.tween_property(_flare, ^"light_energy", 0.0, fade_seconds).set_ease(Tween.EASE_IN)
	tween.tween_callback(_flare.hide)
	tween.tween_interval(settle_seconds)
	tween.tween_callback(queue_free)

func _drop_seal() -> void:
	if is_instance_valid(seal):
		seal.queue_free()

func _make_embers(amount: int, lifetime: float, area: Vector3, size: float) -> GPUParticles3D:
	var embers := GPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = amount
	embers.lifetime = lifetime
	embers.one_shot = true
	embers.explosiveness = 0.8
	embers.emitting = false
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.visibility_aabb = AABB(Vector3(-6.0, -3.0, -3.0), Vector3(12.0, 11.0, 6.0))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = area
	motion.direction = Vector3.UP
	motion.spread = 40.0
	motion.initial_velocity_min = 0.5
	motion.initial_velocity_max = 2.0
	motion.gravity = Vector3(0.0, 1.5, 0.0)
	motion.damping_min = 0.5
	motion.damping_max = 1.0
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, EMBER)
	ramp.set_color(1, EMBER_END)
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	motion.color_ramp = ramp_texture
	embers.process_material = motion
	var spark := BoxMesh.new()
	spark.size = Vector3.ONE * size
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark.material = glow
	embers.draw_pass_1 = spark
	return embers

extends Node3D

const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const Debris := preload("res://systems/combat/debris.gd")
const VEIL := preload("res://systems/combat/blow_veil.gdshader")
const FLASH_SIZE := 3.6
const RING_SIZE := 5.0
const GRAVITY := 13.0
const LIES := 4.2
const LOW := 0.05
const WORLD := 1
const OFF_THE_MARKS := 2
const LASTS := 6.0
const PAPER := Color(0.95, 0.91, 0.8)
const SHEET := Vector3(0.3, 0.42, 0.008)
const TOO_NEAR := 1.6
const HEAD_START := 0.09
const LIGHT := 5.0

static var _link: ArrayMesh

var _pieces: Array[Dictionary] = []
var _age := 0.0


static func spawn(parent: Node, at: Vector3, along: Vector3, feet: Vector3, look: Dictionary) -> Node3D:
	var burst := new()
	parent.add_child(burst)
	burst._flash(at, along, look["flash"])
	burst._throw_pieces(at, along, look["pieces"])
	GroundBurst.spawn(burst, feet, 1.3, 0.0, 0.8).to_stone(look["dust"], look["stone"]).thin_out(0.8)
	if look.has("splash"):
		var wet: Array = look["splash"]
		var spray := WaterFx.spray(wet[0], wet[2], 1.1, (along + Vector3.UP * 1.3).normalized(), 75.0, Vector2(2.5, 9.0), 0.45, wet[1])
		var gloss := spray.draw_pass_1.surface_get_material(0) as StandardMaterial3D
		gloss.roughness = 0.12
		gloss.emission_enabled = true
		gloss.emission = wet[0]
		gloss.emission_energy_multiplier = 0.3
		spray.one_shot = true
		spray.explosiveness = 0.95
		burst.add_child(spray)
		spray.global_position = at
		var drops := WaterFx.drops(1.5, wet[0], roundi(wet[2] * 0.25))
		drops.one_shot = true
		drops.explosiveness = 0.95
		(drops.draw_pass_1 as SphereMesh).radial_segments = 12
		(drops.draw_pass_1 as SphereMesh).rings = 6
		burst.add_child(drops)
		drops.global_position = at
		_ahead(burst)
	if look.has("sparks"):
		var style := SlashStyle.new()
		style.spark_color = look["sparks"][0]
		style.sparks = look["sparks"][1]
		style.flash_size = 0.01
		_ahead(ImpactEffect.spawn(burst, at, along, style, 1.7))
	if look.has("embers"):
		Sparks.burst(burst, at, look["embers"], Vector2(3.0, 12.0), 0.5, 1.6)
	if look.has("leaves"):
		LeafBurst.spawn(burst, at, look["leaves"], Vector3(0.7, 0.8, 0.7), Vector2(2.0, 6.0), 0.35)
	if look.has("sheets"):
		burst._throw_sheets(at, along, look["sheets"])
	burst.create_tween().tween_callback(burst.queue_free).set_delay(LASTS)
	return burst


static func veil(tint: Color) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = -1
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = VEIL
	look.set_shader_parameter(&"tint", tint)
	shade.material = look
	layer.add_child(shade)
	return layer


static func _ahead(of: Node) -> void:
	for part: GPUParticles3D in of.find_children("*", "GPUParticles3D", true, false):
		part.preprocess = HEAD_START
		part.restart()


func _flash(at: Vector3, along: Vector3, tint: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var out := (camera.global_position - at).normalized()
	var across := along - out * along.dot(out)
	across = across.normalized() if across.length() > 0.05 else camera.global_basis.x
	var place := Transform3D(Basis(across, out.cross(across), out), at + out * 0.5)
	_play_quad(ImpactEffect.FLASH, FLASH_SIZE, place, tint, [[0.38, 0.05], [0.5, 0.22], [1.0, 0.4]])
	var ring := _play_quad(ImpactEffect.RING, RING_SIZE, place, tint, [[0.5, 0.07], [0.62, 0.14], [1.0, 0.18]])
	ring.set_shader_parameter(&"tint", Color(tint, 0.4))
	ring.set_shader_parameter(&"core", Color(tint.lerp(Color.WHITE, 0.6), 0.6))
	var glow := OmniLight3D.new()
	glow.light_color = tint
	glow.omni_range = 8.0
	add_child(glow)
	glow.global_position = at + out * 0.7
	var dims := create_tween().set_ignore_time_scale()
	dims.tween_property(glow, ^"light_energy", 0.0, 0.7).from(LIGHT).set_ease(Tween.EASE_IN)
	dims.tween_callback(glow.queue_free)


func _play_quad(shader: Shader, size: float, place: Transform3D, tint: Color, steps: Array) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"tint", tint)
	look.set_shader_parameter(&"seed", randi() % 1000)
	look.set_shader_parameter(&"age", 0.0)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = Vector2.ONE * size
	quad.material_override = look
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	quad.global_transform = place
	var ages := create_tween().set_ignore_time_scale()
	for step: Array in steps:
		ages.tween_property(look, ^"shader_parameter/age", step[0], step[1])
	ages.tween_callback(quad.queue_free)
	return look


func _throw_pieces(at: Vector3, along: Vector3, kinds: Array) -> void:
	for kind: Array in kinds:
		var look: Material = _iron(kind[3]) if kind[0] == -1 else Debris.look(kind[3], 0.0, kind[4])
		for i: int in kind[2]:
			var piece := MeshInstance3D.new()
			piece.mesh = _chain_link() if kind[0] == -1 else Debris.mesh(kind[0], kind[1], i % Debris.VARIANTS)
			piece.material_override = look
			piece.layers = OFF_THE_MARKS
			add_child(piece)
			var out := Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 1.0), randf_range(-1.0, 1.0)).normalized()
			piece.global_position = at + out * randf_range(0.2, 0.75)
			piece.global_basis = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.6))
			_pieces.append({
				"node": piece,
				"speed": out * randf_range(2.5, 6.0) + along * randf_range(0.5, 4.0) + Vector3.UP * randf_range(1.5, 4.5),
				"spin": Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)) * 6.0,
				"bounced": false,
			})


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_inside_tree():
		var scene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
		if scene != null and scene.is_playing():
			queue_free()


func _process(delta: float) -> void:
	_age += delta
	var eye := get_viewport().get_camera_3d()
	for piece in _pieces.duplicate():
		var node: MeshInstance3D = piece["node"]
		node.visible = eye == null or eye.global_position.distance_to(node.global_position) > TOO_NEAR
		if _age > LIES:
			node.scale = node.scale * maxf(1.0 - 6.0 * delta, 0.01)
			continue
		var speed: Vector3 = piece["speed"]
		if speed == Vector3.ZERO:
			continue
		speed.y -= GRAVITY * delta
		var way := speed * delta
		var ray := PhysicsRayQueryParameters3D.create(node.global_position, node.global_position + way + Vector3.DOWN * LOW, WORLD)
		var ground := get_world_3d().direct_space_state.intersect_ray(ray) if speed.y < 0.0 else {}
		if ground.is_empty() or ground["collider"] is CharacterBody3D:
			node.global_position += way
			node.global_basis = Basis.from_euler(piece["spin"] * delta) * node.global_basis
		else:
			node.global_position = ground["position"] + Vector3.UP * LOW
			speed = Vector3.ZERO if piece["bounced"] else Vector3(speed.x * 0.4, -speed.y * 0.3, speed.z * 0.4)
			piece["bounced"] = true
		piece["speed"] = speed


func _iron(color: Color) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.albedo_color = color
	look.metallic = 0.5
	look.roughness = 0.42
	return look


static func _chain_link() -> ArrayMesh:
	if _link == null:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.055
		ring.outer_radius = 0.1
		ring.rings = 20
		ring.ring_segments = 8
		var tool := SurfaceTool.new()
		tool.append_from(ring, 0, Transform3D(Basis.from_scale(Vector3(1.05, 1.2, 1.95)), Vector3.ZERO))
		_link = tool.commit()
	return _link


func _throw_sheets(at: Vector3, along: Vector3, count: int) -> void:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 0.6
	motion.direction = (along + Vector3.UP).normalized()
	motion.spread = 100.0
	motion.initial_velocity_min = 4.0
	motion.initial_velocity_max = 11.0
	motion.damping_min = 4.0
	motion.damping_max = 6.0
	motion.gravity = Vector3(0.0, -1.5, 0.0)
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.9
	motion.turbulence_noise_scale = 2.5
	motion.turbulence_influence_min = 0.04
	motion.turbulence_influence_max = 0.09
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	var sheets := GPUParticles3D.new()
	sheets.amount = count
	sheets.lifetime = 2.6
	sheets.one_shot = true
	sheets.explosiveness = 1.0
	sheets.local_coords = false
	sheets.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	sheets.process_material = motion
	sheets.draw_pass_1 = Debris.mesh(Debris.Kind.BOARD, SHEET)
	sheets.material_override = Debris.look(PAPER, 9.0, 0.2)
	sheets.preprocess = HEAD_START
	sheets.emitting = false
	add_child(sheets)
	sheets.global_position = at
	sheets.restart()

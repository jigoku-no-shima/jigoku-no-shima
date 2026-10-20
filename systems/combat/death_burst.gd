class_name DeathBurst
extends GPUParticles3D

static func spawn(parent: Node, at: Vector3) -> void:
	var burst := DeathBurst.new()
	parent.add_child(burst)
	burst.global_position = at
	burst.restart()

func _ready() -> void:
	amount = 30
	lifetime = 0.8
	one_shot = true
	explosiveness = 1.0
	emitting = false
	local_coords = false

	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = 3.0
	motion.initial_velocity_max = 6.0
	motion.damping_min = 4.0
	motion.damping_max = 4.0
	motion.gravity = Vector3(0.0, -4.0, 0.0)
	motion.scale_min = 0.5
	motion.scale_max = 1.0
	process_material = motion

	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.1
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color.WHITE
	cube.material = white
	draw_pass_1 = cube

	finished.connect(queue_free)

extends RefCounted

const LOOK := preload("res://assets/secrets/glint.gdshader")

static func flash(parent: Node, at: Vector3, size: float, seconds: float) -> void:
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	star.mesh = quad
	var look := ShaderMaterial.new()
	look.shader = LOOK
	star.material_override = look
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(star)
	star.global_position = at
	var tween := star.create_tween()
	tween.tween_method(func(value: float) -> void: look.set_shader_parameter(&"progress", value), 0.0, 1.0, seconds)
	tween.tween_callback(star.queue_free)

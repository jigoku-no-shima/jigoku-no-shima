extends RefCounted

const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const LEAF := preload("res://characters/enemies/cedar/loose_leaf.gdshader")
const GREEN := Color(0.27, 0.36, 0.16)
const DRY := Color(0.55, 0.32, 0.13)
const LIES := 3.0

static func make(count: int, seconds: float, burst: bool, box: Vector3, speed: Vector2, dry: float) -> GPUParticles3D:
	var leaves := Fall.make(count, seconds + LIES, burst, box, speed)
	var motion := leaves.process_material as ShaderMaterial
	motion.set_shader_parameter(&"level", 0.75 if burst else 0.0)
	motion.set_shader_parameter(&"tone_a", GREEN.lerp(DRY, dry))
	motion.set_shader_parameter(&"tone_b", GREEN.lerp(DRY, minf(dry + 0.5, 1.0)))
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.15, 0.24)
	var look := ShaderMaterial.new()
	look.shader = LEAF
	leaf.material = look
	leaves.draw_pass_1 = leaf
	return leaves

static func spawn(parent: Node, at: Vector3, count: int, box: Vector3, speed: Vector2, dry: float) -> void:
	Fall.throw(parent, at, make(count, 2.6, true, box, speed, dry))

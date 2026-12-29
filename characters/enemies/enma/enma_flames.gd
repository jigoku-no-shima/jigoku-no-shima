extends Node3D

const LOOK := preload("res://characters/enemies/enma/fire/enma_blaze.gdshader")
const RECORDED := preload("res://assets/vfx/live_fire/bowl_far.png")
const TALLER := 1.35
const SUNK := 0.04
const ROOM := 1.5

var stay: float = 1.0
var rise: float = 0.25
var fade: float = 0.5
var burning := true
var ground_fade := 0.0: set = _set_ground_fade

var _age := 0.0
var _mesh: MultiMeshInstance3D
var _look: ShaderMaterial
var _light: OmniLight3D
var _energy := 0.0

static func spawn(parent: Node, at: Vector3, spots: Array[Vector3], sizes: Vector2, seconds: float, light: float = 0.0) -> Node3D:
	var flames: Node3D = new()
	flames.stay = seconds
	flames._energy = light
	parent.add_child(flames)
	flames.global_position = at
	flames._lay(spots, sizes)
	return flames

static func blocks(count: int, shader: Shader = LOOK) -> MultiMeshInstance3D:
	var look := ShaderMaterial.new()
	look.shader = shader
	look.render_priority = 1
	look.set_shader_parameter(&"recorded", RECORDED)
	var box := BoxMesh.new()
	box.material = look
	var fire := MultiMeshInstance3D.new()
	fire.multimesh = MultiMesh.new()
	fire.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	fire.multimesh.mesh = box
	fire.multimesh.instance_count = count
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.layers = EnmaBoss.BODY_LAYER
	return fire

static func look_of(fire: MultiMeshInstance3D) -> ShaderMaterial:
	return (fire.multimesh.mesh as BoxMesh).material

func _lay(spots: Array[Vector3], sizes: Vector2) -> void:
	_mesh = blocks(spots.size())
	_look = look_of(_mesh)
	_look.set_shader_parameter(&"up", 0.0)
	var camera := get_viewport().get_camera_3d()
	var far_first := spots.duplicate()
	if camera != null:
		var eye := camera.global_position - global_position
		far_first.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) > b.distance_squared_to(eye))
	var bounds := AABB(far_first[0], Vector3.ZERO)
	for i in spots.size():
		var tall := randf_range(sizes.x, sizes.y) * TALLER
		_mesh.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * tall), far_first[i] + Vector3.DOWN * tall * SUNK))
		bounds = bounds.expand(far_first[i])
	_mesh.custom_aabb = bounds.grow(sizes.y * ROOM)
	add_child(_mesh)
	if _energy > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.45, 0.15)
		_light.omni_range = 6.0
		_light.light_energy = 0.0
		_light.position.y = 1.2
		add_child(_light)

func _set_ground_fade(soft: float) -> void:
	ground_fade = soft
	_look.set_shader_parameter(&"foot", maxf(soft, 0.07))

func _process(delta: float) -> void:
	_age += delta
	var up := smoothstep(0.0, rise, _age)
	var down := smoothstep(stay, stay + fade, _age)
	burning = _age < stay
	_look.set_shader_parameter(&"up", up)
	_look.set_shader_parameter(&"down", down)
	if _light != null:
		_light.light_energy = _energy * up * (1.0 - down)
	if _age >= stay + fade:
		queue_free()

func put_out() -> void:
	stay = minf(stay, _age)

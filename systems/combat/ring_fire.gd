## A wall of fire in a ring, or straight if radius is 0. All of them draw the same strip of fire
extends MeshInstance3D

const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const RingSim := preload("res://systems/combat/ring_sim.gd")
const LOOK := preload("res://systems/combat/ring_fire.gdshader")
const FLAT_LOOK := preload("res://systems/combat/fire_barrier.gdshader")
const STRIP_LONG := float(RingSim.STRIP.x) / RingSim.STRIP.y
const PLACES := 128
const CORNERS := 96
const FAR := 60.0
const KEEP := 1.2
const WARM_STEPS := 90
const TOP := 1.7
const EVEN_TOP := 1.26
const GOES_OUT := 0.8
const SURGE := 0.35
const SMOULDER := 0.55
const SOOT := 0.15
const BOTTOM := 0.12

static var _strip: RingSim
static var _users: Array[MeshInstance3D] = []
static var _ticked := -1
static var _fed := 1.0

@export var radius := 0.0
@export var long := 10.0
@export var tall := 6.0
@export var thick := 2.5
@export var color := Color(1.0, 0.3, 0.05)
@export var hot := Color(1.0, 0.85, 0.4)
## Share of the glowing heart, lower shows more of the colour
@export var heart := 0.6
## Metres from the camera where the fire is gone and where it is whole
@export var clear := Vector2(0.8, 3.0)
@export var clear_outside := Vector2(2.5, 7.0)

## Size of one step through the fire in cells, higher is cheaper and rougher
@export var finest := 2.7

## 0 out, 1 burning
var rise := 1.0: set = _set_rise
## False while it goes out
var fed := true
## Height of the ground at each place round the ring, seen from this node
var ground := PackedFloat32Array()

var _surge := 0.0
var _look := ShaderMaterial.new()
var _near := MeshInstance3D.new()
var _seen := VisibleOnScreenNotifier3D.new()


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = LOOK
	_look.set_shader_parameter(&"rise", 1.0)
	material_override = _look
	_near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_near.material_override = _look
	add_child(_near)
	add_child(_seen)


func _enter_tree() -> void:
	LiveFire.hold()
	if RingSim.can_run():
		RingSim.prepare(RingSim.FIRE)


func _exit_tree() -> void:
	_leave()
	LiveFire.let_go()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if RingSim.can_run():
		_build()
	else:
		_build_flat()
	_set_rise(rise)


func _set_rise(value: float) -> void:
	rise = value
	_look.set_shader_parameter(&"rise", value)
	_look.set_shader_parameter(&"top", EVEN_TOP * maxf(value, 0.01) * (1.0 + SURGE * _surge))
	_show()


func _show() -> void:
	visible = rise > 0.0 and (self in _users or not RingSim.can_run())


## Up to 4 places round the ring that shoot up: where, as a share of the turn, and how strong
func surge(places: Vector4, strengths: Vector4, wide: float) -> void:
	_look.set_shader_parameter(&"flare_a", places)
	_look.set_shader_parameter(&"flare_s", strengths)
	_look.set_shader_parameter(&"flare_w", wide)
	_surge = strengths[strengths.max_axis_index()]
	_set_rise(rise)


## 1 as it is painted, 3 white hot
func heat(value: float) -> void:
	_look.set_shader_parameter(&"brighter", 1.0 + (value - 1.0) * 0.25 if value > 1.0 else value)
	_look.set_shader_parameter(&"strength", value)


func _process(delta: float) -> void:
	if not RingSim.can_run():
		return
	var camera := get_viewport().get_camera_3d()
	if rise <= 0.0 or camera == null or camera.global_position.distance_to(global_position) - radius > FAR * (KEEP if self in _users else 1.0):
		_leave()
		return
	if not self in _users:
		_join()
	if _ticked == Engine.get_process_frames():
		return
	_ticked = Engine.get_process_frames()
	if _strip.done < WARM_STEPS or _users.any(func(user: MeshInstance3D) -> bool: return user._seen.is_on_screen()):
		_fed = 1.0 if _users.any(func(user: MeshInstance3D) -> bool: return user.fed) else move_toward(_fed, 0.0, delta / GOES_OUT)
		_strip.burn(delta, _fed)


func _join() -> void:
	if _strip == null:
		_strip = RingSim.new()
		_fed = 1.0
	_users.append(self)
	_look.set_shader_parameter(&"fire", _strip.fire)
	_look.set_shader_parameter(&"glow", _strip.glow)
	_show()


func _leave() -> void:
	if not self in _users:
		return
	_users.erase(self)
	_look.set_shader_parameter(&"fire", null)
	_look.set_shader_parameter(&"glow", null)
	hide()
	if _users.is_empty():
		_strip.drop()
		_strip = null


func _build() -> void:
	var far := radius / tall
	var half := thick / tall * 0.5
	var low: float = (Array(ground).min() if not ground.is_empty() else 0.0) / tall - BOTTOM
	scale = Vector3.ONE * tall
	mesh = _round_shell(far - half, (far + half) / cos(PI / CORNERS), low) if radius > 0.0 else _box(Vector3(long / tall, TOP - low, half * 2.0), low)
	if radius > 0.0:
		_near.mesh = _side(far - half, low, false)
		sorting_offset = -radius
		_near.sorting_offset = radius
	_seen.aabb = mesh.get_aabb()
	_look.set_shader_parameter(&"grid", Vector3(RingSim.STRIP))
	_look.set_shader_parameter(&"straight", radius <= 0.0)
	_look.set_shader_parameter(&"radius", far)
	_look.set_shader_parameter(&"thick", half * 2.0)
	_look.set_shader_parameter(&"half_long", long / tall * 0.5)
	_look.set_shader_parameter(&"copies", maxf(roundf(TAU * far / STRIP_LONG), 1.0) if radius > 0.0 else 2.0 * long / tall / STRIP_LONG)
	_look.set_shader_parameter(&"surge_by", SURGE)
	_look.set_shader_parameter(&"inner", heart)
	_look.set_shader_parameter(&"finest", finest)
	_look.set_shader_parameter(&"bottom", low)
	_look.set_shader_parameter(&"clear", clear / tall)
	_look.set_shader_parameter(&"clear_outside", clear_outside / tall)
	_look.set_shader_parameter(&"smoulder", Color(color.r * color.r, color.g * color.g, color.b * color.b) * SMOULDER)
	_look.set_shader_parameter(&"body", color)
	_look.set_shader_parameter(&"heart", hot)
	_look.set_shader_parameter(&"soot_color", color * SOOT)
	_look.set_shader_parameter(&"lie", ImageTexture.create_from_image(_uneven()))


func _uneven() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.16
	noise.fractal_octaves = 2
	var image := Image.create_empty(PLACES, 1, false, Image.FORMAT_RGBAF)
	for i in PLACES:
		var turn := TAU * (i + 0.5) / PLACES
		var at := Vector2(sin(turn), cos(turn)) * maxf(radius, long * 0.5)
		var low: float = ground[i * ground.size() / PLACES] / tall if not ground.is_empty() else 0.0
		image.set_pixel(i, 0, Color(low, clampf(noise.get_noise_3d(at.x, at.y, 0.0) * 2.0, -1.0, 1.0), clampf(noise.get_noise_3d(at.x, at.y, 90.0) * 2.0, -1.0, 1.0), clampf(noise.get_noise_3d(at.x, at.y, 180.0) * 2.0, -1.0, 1.0)))
	return image


func _round_shell(inner: float, outer: float, low: float) -> ArrayMesh:
	var made := _side(outer, low, true)
	for up: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in CORNERS:
			var a := _corner(i)
			var b := _corner(i + 1)
			var high := Vector3.UP * (TOP if up else low)
			_quad(tool, a * inner + high, b * inner + high, b * outer + high, a * outer + high, up)
		tool.commit(made)
	return made


func _side(far: float, low: float, outward: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in CORNERS:
		var a := _corner(i) * far
		var b := _corner(i + 1) * far
		_quad(tool, a + Vector3.UP * low, b + Vector3.UP * low, b + Vector3.UP * TOP, a + Vector3.UP * TOP, not outward)
	return tool.commit()


func _corner(i: int) -> Vector3:
	return Vector3(sin(TAU * (i % CORNERS) / CORNERS), 0.0, cos(TAU * (i % CORNERS) / CORNERS))


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, turned: bool) -> void:
	for point: Vector3 in ([a, b, c, a, c, d] if turned else [a, c, b, a, d, c]):
		tool.add_vertex(point)


func _box(size: Vector3, low: float) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	var tool := SurfaceTool.new()
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3.UP * (low + size.y * 0.5)))
	return tool.commit()


## Without a graphics device: the flat flames
func _build_flat() -> void:
	_look.shader = FLAT_LOOK
	_look.set_shader_parameter(&"color", color)
	_look.set_shader_parameter(&"hot", hot)
	_look.set_shader_parameter(&"height", tall)
	_look.set_shader_parameter(&"mesh_h", tall * 1.4)
	_look.set_shader_parameter(&"period", float(roundi((TAU * radius if radius > 0.0 else long) * 0.225) * 2))
	_look.set_shader_parameter(&"near_start", clear_outside.x)
	_look.set_shader_parameter(&"near_end", clear_outside.y)
	if radius > 0.0:
		var ring := CylinderMesh.new()
		ring.top_radius = radius
		ring.bottom_radius = radius
		ring.height = tall * 1.4
		ring.radial_segments = CORNERS
		ring.cap_top = false
		ring.cap_bottom = false
		mesh = ring
	else:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(long, tall * 1.4)
		mesh = sheet
	position.y += tall * 0.5

extends Node3D

const FIRE := preload("res://assets/vfx/toon_fire.gdshader")
const Lane := preload("res://characters/enemies/gozu/fire/gozu_lane.gd")
const Trail := preload("res://characters/enemies/gozu/fire/gozu_trail.gd")
const STAY := 2.4
const FADE := 0.5
const RISE := 0.16
const BITES_AFTER := 0.1
const BITE_EVERY := 0.8
const ROW := 0.34
const LONGEST := 26.0
const WIDTH := 1.3
const BEHIND := 0.75
const DIES_DOWN := 0.8
const AHEAD := 0.6

var damage: float = 6.0
var lane: Lane

var _boss: GozuBoss
var _length := 0.0
var _age := 0.0
var _bite_wait := 0.0
var _growing := false
var _lit: Array[float] = []
var _places: Array[Vector3] = []
var _flames: MultiMeshInstance3D
var _trail: Trail
var _lights: Array[OmniLight3D] = []
var _out := false

static func spawn(boss: GozuBoss, from: Vector3, to: Vector3) -> Node3D:
	var burn := _lay(boss, from, to)
	burn._reach(from.distance_to(to))
	return burn

static func trail(boss: GozuBoss, from: Vector3, along: Vector3) -> Node3D:
	var burn := _lay(boss, from, from + along)
	burn._growing = true
	return burn

static func _lay(boss: GozuBoss, from: Vector3, to: Vector3) -> Node3D:
	var burn: Node3D = new()
	burn._boss = boss
	boss.get_parent().add_child(burn)
	burn.global_transform = Transform3D(Basis(), from).looking_at(to)
	burn.lane = Lane.start(boss.get_parent(), from, to - from, boss.bodies_to_skip())
	if Trail.Sim.can_run():
		burn._trail = Trail.along(burn, burn.lane)
		burn._flames.hide()
	return burn

func _ready() -> void:
	var quad := QuadMesh.new()
	var look := ShaderMaterial.new()
	look.shader = FIRE
	look.set_shader_parameter(&"speed", 1.4)
	look.set_shader_parameter(&"width", 0.36)
	quad.material = look
	_flames = MultiMeshInstance3D.new()
	_flames.multimesh = MultiMesh.new()
	_flames.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_flames.multimesh.mesh = quad
	_flames.multimesh.instance_count = int(LONGEST / ROW) * 2
	_flames.multimesh.visible_instance_count = 0
	_flames.custom_aabb = AABB(Vector3(-1.5, -0.5, -LONGEST), Vector3(3.0, 3.0, LONGEST + 1.0))
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flames)
	for i in 2:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.45, 0.15)
		light.light_energy = 0.0
		light.omni_range = 5.0
		add_child(light)
		_lights.append(light)
	_show()

func follow(point: Vector3) -> void:
	_reach(-(global_transform.affine_inverse() * point).z - BEHIND)

func stop_growing() -> void:
	_growing = false
	if _trail != null:
		_trail.running = false

func go_out() -> void:
	_out = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	lane.process_mode = Node.PROCESS_MODE_ALWAYS
	lane.go_out()
	stop_growing()
	_age = maxf(_age, (_lit[-1] if not _lit.is_empty() else 0.0) + STAY)

func _reach(length: float) -> void:
	if _out:
		return
	_length = clampf(length, _length, LONGEST)
	lane.lead(to_global(Vector3.FORWARD * (_length + AHEAD)))
	lane.burn_to(_length)
	while _lit.size() < int(_length / ROW):
		var row := _lit.size()
		_lit.append(_age)
		for side in [-0.3, 0.3]:
			var size := randf_range(0.6, 1.25)
			_places.append(Vector3(side + randf_range(-0.16, 0.16), size, -ROW * (row + randf())))
	_flames.multimesh.visible_instance_count = _places.size()

func holds(point: Vector3, slack: float = 0.0) -> bool:
	var local := global_transform.affine_inverse() * point
	if _out or absf(local.x) > WIDTH / 2.0 + slack or absf(local.y) >= 1.5 or _lit.is_empty():
		return false
	var first := maxi(floori((-local.z - slack) / ROW), 0)
	var last := mini(floori((-local.z + slack) / ROW), _lit.size() - 1)
	for row in range(first, last + 1):
		if _heat(row) >= 1.0:
			return true
	return false

func _heat(row: int) -> float:
	var burning := _age - _lit[row]
	if burning < BITES_AFTER:
		return 0.5 * burning / BITES_AFTER
	return 1.0 if burning < STAY else maxf(1.0 - (burning - STAY) / FADE, 0.0)

func _physics_process(delta: float) -> void:
	_age += delta
	if not _growing and _age - (_lit[-1] if not _lit.is_empty() else 0.0) > STAY + FADE + DIES_DOWN:
		queue_free()
		return
	_bite_wait -= delta
	if _out or _bite_wait > 0.0 or not is_instance_valid(_boss) or not _boss.is_fighting() or _boss.player_calms_enemies():
		return
	var player := _boss.get_player() as Player
	if player == null or not player.is_alive() or not player.is_on_floor() or not holds(player.global_position):
		return
	_bite_wait = BITE_EVERY
	player.hurtbox.take_hit(damage, player.global_position - global_basis.x, true)

func _process(_delta: float) -> void:
	_show()

func _show() -> void:
	_light_up()
	if not _flames.visible:
		return
	for i in _places.size():
		var row := i >> 1
		var burning := _age - _lit[row]
		var tall := smoothstep(0.0, RISE, burning) * (1.0 + 0.35 * (1.0 - smoothstep(RISE, 0.5, burning))) * clampf(1.0 - (burning - STAY) / FADE, 0.0, 1.0)
		var place := _places[i]
		var size := maxf(place.y * tall, 0.001)
		_flames.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(lerpf(place.y, size, 0.5) if tall > 0.0 else 0.001, size, size)), Vector3(place.x, size * 0.27, place.z)))

func _light_up() -> void:
	var tail := 0.0
	for row in _lit.size():
		tail += clampf((_age - _lit[row] - STAY) / FADE, 0.0, 1.0) * ROW
	var burns := maxf(_length - tail, 0.0)
	for i in _lights.size():
		_lights[i].position = Vector3(0.0, 0.8, -(tail + burns * (0.25 + 0.5 * i)))
		_lights[i].light_energy = 2.0 * minf(burns / 1.5, 1.0) * (1.0 + 0.12 * sin(_age * 13.0 + i * 2.0) * sin(_age * 7.3 + i))

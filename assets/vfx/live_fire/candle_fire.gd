extends MeshInstance3D

const WIND_WAY := Vector3(0.981, 0.0, 0.196)
const NEAR := 7.0
const FADE := 0.7
const AGES := 6
const AIRTIME := 0.24
const STEP := 0.02

static var _noise := FastNoiseLite.new()

var blown := 0.0

var _near := 0.0
var _path := PackedVector3Array()
var _time := 0.0
var _player: Player


func _ready() -> void:
	_time = randf() * 700.0
	set_instance_shader_parameter(&"own_seed", randf())
	for i in AGES:
		_path.append(Vector3.UP * i / (AGES - 1))


func _process(delta: float) -> void:
	if delta <= 0.0 or not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	var close := camera != null and camera.global_position.distance_to(global_position) < NEAR
	if not close and _near <= 0.0:
		return
	_near = move_toward(_near, 1.0 if close else 0.0, delta / FADE)
	set_instance_shader_parameter(&"near", smoothstep(0.0, 1.0, _near))
	_time += delta
	_blow(minf(delta, 0.1))
	_show_path()


func _blow(delta: float) -> void:
	var size := global_basis.y.length()
	var along := global_position.dot(WIND_WAY)
	var air := WIND_WAY * (0.36 + 0.2 * sin(_time * 0.52 - along * 0.11) + 0.1 * sin(_time * 0.87 - along * 0.2)) * 0.55
	var rough := 0.1 + 0.3 * air.length()
	var push := _hero_push()
	var parts := ceili(delta / STEP)
	var step := delta / parts
	for part in parts:
		for i in range(AGES - 1, 0, -1):
			var age := float(i) / (AGES - 1)
			var beat := _time * 126.0 - i * 11.0
			var shiver := Vector3(_noise.get_noise_2d(beat, 0.0), 0.35 * _noise.get_noise_2d(beat, 90.0), _noise.get_noise_2d(beat, 40.0)) * rough
			var speed := (air * (0.5 + age) + shiver + Vector3.UP) / AIRTIME + push / size * 0.7
			_path[i] += step * (speed - (_path[i] - _path[i - 1]) * (AGES - 1) / AIRTIME)
	blown = maxf(blown * exp(-3.0 * delta), clampf(push.length() * 0.22, 0.0, 0.6))


func _hero_push() -> Vector3:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return Vector3.ZERO
	var off := global_position - _player.global_position
	if absf(off.y) > 1.5:
		return Vector3.ZERO
	return _player.velocity * Vector3(1, 0, 1) * (1.0 - smoothstep(0.4, 1.0, Vector2(off.x, off.z).length()))


func _show_path() -> void:
	var end := _path[AGES - 1]
	var fit := minf(1.0, (1.12 - blown * 0.6) / maxf(end.length(), 0.01))
	var low := _path[1].lerp(_path[2], 2.0 / 3.0) * fit
	var high := _path[3].lerp(_path[4], 1.0 / 3.0) * fit
	end *= fit
	set_instance_shader_parameter(&"low_path", Vector4(low.x, low.z, high.x, high.z))
	set_instance_shader_parameter(&"high_path", Vector4(end.x, end.z, clampf(end.y, 0.3, 1.3), 0.0))

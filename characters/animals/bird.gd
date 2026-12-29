extends Animal

enum Mode { REST, STARTLED, FLY }

const HOP_START := 0.07
const HOP_AIR := 0.27
const SHRINK_FROM := 14.0
const LAST_SECONDS := 2.0
const ALARM_NEAR := 4.0
const WINGS: Array[AudioStream] = [preload("res://assets/sfx/ambience/wings_1.ogg"), preload("res://assets/sfx/ambience/wings_2.ogg")]
const WINGS_DB := -17.0

@export var speed: float = 8.0
@export var climb: float = 2.6
@export var far: float = 60.0
@export var longest_flight: float = 14.0
@export_range(0.0, 1.0) var glide_share: float = 0.4

var _mode: Mode = Mode.REST
var _clock: float = 0.0
var _air: float = 0.0
var _yaw: float = 0.0
var _turn: float = 0.0
var _gliding: bool = false
var _hop: Tween


func settle(home: Transform3D) -> void:
	super(home)
	_mode = Mode.REST
	_clock = randf_range(0.5, 4.0)
	anim.play(&"idle")
	anim.seek(randf() * anim.current_animation_length)


func scare(from: Vector3, _motion: Vector3) -> void:
	if gone or _mode != Mode.REST:
		return
	_mode = Mode.STARTLED
	var distance := global_position.distance_to(from)
	_clock = randf_range(0.0, 0.15) + (distance - ALARM_NEAR) * 0.06 if distance > ALARM_NEAR else 0.0
	_yaw = spot.escape_yaw(global_position, from) + randf_range(-0.3, 0.3)


func is_busy() -> bool:
	return not gone and _mode != Mode.REST


func _process(delta: float) -> void:
	_clock -= delta
	if _mode == Mode.FLY:
		_fly(delta)
	elif _clock <= 0.0:
		if _mode == Mode.STARTLED:
			_take_off()
		else:
			_fidget()


func _fidget() -> void:
	var clips: Array[StringName] = [&"look", &"look", &"hop"]
	if perch == null:
		clips.append_array([&"peck", &"peck", &"hop"])
	var clip: StringName = clips.pick_random()
	if clip == &"hop":
		_hop_on()
	anim.play(clip, 0.12)
	_clock = anim.current_animation_length + randf_range(0.2, 3.0)
	anim.queue(&"idle")


func _hop_on() -> void:
	var yaw := rotation.y + randf_range(-0.9, 0.9)
	var to := global_position
	if perch != null:
		yaw = perch.global_rotation.y + randf_range(-0.35, 0.35)
	else:
		var step := global_position + Basis(Vector3.UP, yaw) * Vector3.FORWARD * randf_range(0.25, 0.45)
		if spot.is_inside(step) and spot.is_dry(step):
			to = Vector3(step.x, spot.ground_height(step), step.z)
		else:
			yaw = rotation.y + PI * 0.6
	_hop = create_tween().set_parallel()
	_hop.tween_property(self, ^"global_position", to, HOP_AIR).set_delay(HOP_START)
	_hop.tween_property(self, ^"rotation:y", rotation.y + angle_difference(rotation.y, yaw), HOP_AIR).set_delay(HOP_START)


func _take_off() -> void:
	for tween: Tween in [_hop, _grow]:
		if tween != null:
			tween.kill()
	_mode = Mode.FLY
	if spot.animals()[0] == self:
		get_tree().call_group(&"ambience", &"play_at", WINGS.pick_random(), global_position, WINGS_DB)
	_air = 0.0
	_gliding = false
	_clock = randf_range(1.8, 2.6)
	_turn = randf_range(0.12, 0.4) * (1.0 if randf() < 0.5 else -1.0)
	perch = null
	anim.clear_queue()
	anim.play(&"fly", 0.1, 1.7)


func _fly(delta: float) -> void:
	_air += delta
	if _clock <= 0.0:
		_gliding = not _gliding and randf() < glide_share
		_clock = randf_range(0.5, 1.1) if _gliding else randf_range(0.8, 1.6)
		anim.play(&"glide" if _gliding else &"fly", 0.25, 1.0 if _gliding else 1.15)
	var push := smoothstep(0.0, 0.7, _air)
	_yaw += _turn * push * delta
	var ahead := Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var rise := lerpf(climb * 1.5, climb * (0.35 if _gliding else 1.0), push)
	if spot.ground_height(global_position + ahead * speed) > global_position.y - 2.0:
		rise = maxf(rise, climb * 2.0)
	global_position += (ahead * speed * lerpf(0.5, 1.0, push) + Vector3.UP * rise) * delta
	rotation = Vector3(lerpf(0.5, 0.12, push), lerp_angle(rotation.y, _yaw, 1.0 - exp(-10.0 * delta)), _turn * push * 0.9)
	var camera := get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(global_position) if camera != null else far
	var left := minf((far - distance) / SHRINK_FROM, (longest_flight - _air) / LAST_SECONDS)
	if left <= 0.02:
		vanish()
	else:
		scale = Vector3.ONE * minf(left, 1.0)

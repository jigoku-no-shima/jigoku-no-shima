extends Area3D

@export var cave_light_color := Color(0.3, 0.38, 0.5)
@export var cave_light_energy: float = 0.7
@export var fade_time: float = 2.0
@export var drips: AudioStreamPlayer
@export var drip_gap_min: float = 3.0
@export var drip_gap_max: float = 8.0
@export var glare: Node3D
@export var night_sky: float = 0.3
@export var day_sky: float = 1.0

var _dark := false
var _world_environment: WorldEnvironment
var _sun: DirectionalLight3D
var _fireflies: Array[Node] = []
var _outside: Environment
var _inside: Environment
var _sounds: Array[AudioStreamPlayer] = []
var _volumes: Array[float] = []
var _fade: Tween
var _light_fade: Tween
var _next_drip := 0.0
var _looked := false
var _glare_transparency := -1.0
var _daylight: Dictionary[Light3D, float] = {}


func _ready() -> void:
	for child in get_children():
		if child is AudioStreamPlayer and child != drips:
			_sounds.append(child)
			_volumes.append(child.volume_db)
	if glare != null:
		for child in glare.get_children():
			var light := child as Light3D
			if light != null:
				_daylight[light] = light.light_energy
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_find_environment.call_deferred()


func _process(delta: float) -> void:
	_update_glare()
	if _inside != null:
		_inside.background_energy_multiplier = _outside.background_energy_multiplier
	if not _dark or drips == null:
		return
	_next_drip -= delta
	if _next_drip <= 0.0:
		drips.play()
		_next_drip = randf_range(drip_gap_min, drip_gap_max)


func is_dark() -> bool:
	return _dark


func _on_body_entered(body: Node3D) -> void:
	if not body is Player or _dark:
		return
	_dark = true
	_fade_light(true)
	_fade_sounds(true)
	_next_drip = randf_range(drip_gap_min, drip_gap_max)


func _on_body_exited(body: Node3D) -> void:
	if not body is Player or not _dark:
		return
	_dark = false
	_fade_light(false)
	_fade_sounds(false)


func _fade_light(inside: bool) -> void:
	if _light_fade != null:
		_light_fade.kill()
	_find_environment()
	if _sun != null and not _sun.shadow_enabled:
		_sun.visible = not inside
	for fireflies in _fireflies:
		if is_instance_valid(fireflies):
			fireflies.visible = not inside
	if _inside == null:
		if _world_environment == null or _world_environment.environment == null:
			return
		var source = _world_environment.get_parent().get("environment")
		_outside = source if source is Environment else _world_environment.environment
		_inside = _outside.duplicate()
		_world_environment.environment = _inside
	var target := _outside
	if inside:
		target = _outside.duplicate()
		target.ambient_light_sky_contribution = 0.0
		target.ambient_light_color = cave_light_color
		target.ambient_light_energy = cave_light_energy
	_light_fade = create_tween().set_parallel()
	_light_fade.tween_property(_inside, "ambient_light_sky_contribution", target.ambient_light_sky_contribution, fade_time)
	_light_fade.tween_property(_inside, "ambient_light_color", target.ambient_light_color, fade_time)
	_light_fade.tween_property(_inside, "ambient_light_energy", target.ambient_light_energy, fade_time)
	if not inside:
		_light_fade.chain().tween_callback(_restore_environment)


func _update_glare() -> void:
	if glare == null:
		return
	var sky := _outside
	if sky == null:
		if _world_environment == null and not _looked:
			_looked = true
			_find_environment()
		if _world_environment == null or _world_environment.environment == null:
			return
		sky = _world_environment.environment
	var daylight := clampf(inverse_lerp(night_sky, day_sky, sky.background_energy_multiplier), 0.0, 1.0)
	if is_equal_approx(1.0 - daylight, _glare_transparency):
		return
	_glare_transparency = 1.0 - daylight
	for quad in glare.get_children():
		if quad is GeometryInstance3D:
			quad.transparency = _glare_transparency
			quad.set_instance_shader_parameter(&"day", daylight)
	for light in _daylight:
		light.light_energy = _daylight[light] * daylight


func _restore_environment() -> void:
	if _world_environment != null and _world_environment.environment == _inside:
		_world_environment.environment = _outside
	_inside = null
	_outside = null


func _find_environment() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _world_environment == null:
		var found := scene.find_children("*", "WorldEnvironment", true, false)
		if not found.is_empty():
			_world_environment = found[0]
	if _sun == null:
		var found := scene.find_children("*", "DirectionalLight3D", true, false)
		if not found.is_empty():
			_sun = found[0]
	if _fireflies.is_empty():
		_fireflies = scene.find_children("Fireflies", "GPUParticles3D", true, false)


func _fade_sounds(inside: bool) -> void:
	if _fade != null:
		_fade.kill()
	if _sounds.is_empty():
		return
	_fade = create_tween().set_parallel()
	for i in _sounds.size():
		var sound := _sounds[i]
		if inside:
			if not sound.playing:
				sound.volume_db = -60.0
				sound.play()
			_fade.tween_property(sound, "volume_db", _volumes[i], fade_time)
		else:
			_fade.tween_property(sound, "volume_db", -60.0, fade_time)
	if not inside:
		_fade.chain().tween_callback(_stop_sounds)


func _stop_sounds() -> void:
	for sound in _sounds:
		sound.stop()

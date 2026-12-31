extends GutTest

const DAY_NIGHT := preload("res://levels/map/day_night.tscn")
const PHASE := 180.0
const DAY := PHASE * 4.0
const OLD_NIGHT_LIGHT := 0.12
const OLD_NIGHT_SKY := 0.3

var _sky: Node3D


func before_each() -> void:
	_sky = DAY_NIGHT.instantiate()
	add_child_autofree(_sky)
	_sky.set_process(false)


func _go(seconds: float) -> void:
	_sky.timer.start(PHASE - fmod(seconds, PHASE))
	_sky.timer.wait_time = PHASE
	[_sky.set_day, _sky.set_sunset, _sky.set_night, _sky.set_sunrise][int(seconds / PHASE)].call()


func _way(part: StringName) -> Vector3:
	return (_sky.environment.sky.sky_material as ShaderMaterial).get_shader_parameter(part)


func test_the_sun_is_up_by_day_and_the_moon_by_night() -> void:
	for seconds: float in [5.0, 90.0, 180.0, 270.0]:
		_go(seconds)
		assert_gt(_way(&"sun_way").y, 0.05, "sun at %d s" % seconds)
	for seconds: float in [360.0, 450.0, 539.0]:
		_go(seconds)
		assert_lt(_way(&"sun_way").y, -0.05, "no sun at %d s" % seconds)
		assert_gt(_way(&"moon_way").y, 0.05, "moon at %d s" % seconds)
	_go(640.0)
	assert_gt(_way(&"sun_way").y, 0.05, "sun back in the morning")


func test_sun_moon_and_light_never_jump() -> void:
	_go(DAY - 1.0)
	var sun := _way(&"sun_way")
	var energy: float = _sky.sun_light.light_energy
	var air: float = _sky.environment.background_energy_multiplier
	var turned := 0.0
	var jumped := 0.0
	for seconds in int(DAY):
		_go(float(seconds))
		turned = maxf(turned, sun.angle_to(_way(&"sun_way")))
		jumped = maxf(jumped, maxf(absf(energy - _sky.sun_light.light_energy), absf(air - _sky.environment.background_energy_multiplier)))
		sun = _way(&"sun_way")
		energy = _sky.sun_light.light_energy
		air = _sky.environment.background_energy_multiplier
	assert_lt(rad_to_deg(turned), 1.2, "degrees in one second")
	assert_lt(jumped, 0.06, "light in one second")


func test_light_comes_from_the_sun_and_is_out_when_it_changes_to_the_moon() -> void:
	_go(90.0)
	assert_gt(_sky.sun_light.global_basis.z.dot(_way(&"sun_way")), 0.999)
	_go(450.0)
	assert_gt(_sky.sun_light.global_basis.z.dot(_way(&"moon_way")), 0.999)
	var last := 0.0
	for tenth in int(DAY * 10.0):
		_go(tenth / 10.0)
		var up := signf(_way(&"sun_way").y)
		if last != 0.0 and up != last:
			assert_lt(_sky.sun_light.light_energy, 0.02, "dark at %.1f s" % (tenth / 10.0))
		last = up


func test_nights_are_not_darker_than_before() -> void:
	for seconds: float in [365.0, 450.0, 535.0]:
		_go(seconds)
		assert_gte(_sky.sun_light.light_energy, OLD_NIGHT_LIGHT)
		assert_gte(_sky.environment.background_energy_multiplier, OLD_NIGHT_SKY)
		assert_gte(_sky.environment.ambient_light_energy, OLD_NIGHT_SKY)


func test_fireflies_come_only_at_night() -> void:
	for seconds: float in [10.0, 190.0, 550.0]:
		_go(seconds)
		assert_false(_sky.fireflies.emitting)
	_go(370.0)
	assert_true(_sky.fireflies.emitting)


func test_sky_follows_the_player() -> void:
	var player := Node3D.new()
	player.add_to_group(&"player")
	add_child_autofree(player)
	player.global_position = Vector3(200.0, 5.0, 370.0)
	_sky.set_process(true)
	await wait_process_frames(2)
	assert_eq(_sky.sky_anchor.global_position, player.global_position)


func test_shadows_hold_still_until_the_view_moves() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	_go(90.0)
	_sky._stepped = 1.0
	_sky.refresh()
	var held: Basis = _sky.sun_light.global_basis
	for tenth in 80:
		_go(90.0 + tenth / 10.0)
	assert_eq(_sky.sun_light.global_basis, held, "nothing turns while he stands and looks")
	for step in 60:
		camera.position.x += 0.1
		_sky._stepped = 1.0
		_go(98.0)
	assert_lt(rad_to_deg(_sky.sun_light.global_basis.z.angle_to(_way(&"sun_way"))), 0.4, "caught up")
	for second in 60:
		_go(98.0 + second)
	assert_lt(rad_to_deg(_sky.sun_light.global_basis.z.angle_to(_way(&"sun_way"))), 6.5, "never far behind")

extends RefCounted

const HOUR := 3600.0
const SLOW := 1.5
const QUICKEN := 0.09
const FULL_SPEED := 8.5
const FULL_AWAY := (FULL_SPEED - SLOW) / QUICKEN
const MIDDLE := Vector2(256.0, 256.0)
const FIELD_HALF := 1022.0
const FINE := 0.5
const MASK := 0xFFFFFFFF
const SWELL: Array[Vector3] = [
	Vector3(37.0, 23.0, 0.3), Vector3(24.0, -24.0, 0.22), Vector3(15.1, 72.0, 0.13),
	Vector3(9.9, -37.0, 0.085), Vector3(6.8, -168.0, 0.055), Vector3(4.7, 201.0, 0.036), Vector3(3.2, -297.0, 0.022),
]

var _shore: Image
var _noise: Image
var _field: Image
var _map_size := Vector2(512.0, 512.0)
var _wave_height := 0.0
var _wave_speed := 0.0
var _wind := Vector2.ZERO
var _wave_lean := 0.0
var _gusts := 0.0
var _breaker_height := 0.0
var _breaker_seconds := 1.0
var _wash_height := 0.0


func read(look: ShaderMaterial) -> void:
	_shore = (look.get_shader_parameter(&"shore_map") as Texture2D).get_image()
	_noise = (look.get_shader_parameter(&"sea_noise") as Texture2D).get_image()
	_field = (look.get_shader_parameter(&"sea_field") as Texture2D).get_image()
	_map_size = look.get_shader_parameter(&"map_size")


func height(at: Vector2, look: ShaderMaterial, t: float) -> float:
	_wave_height = look.get_shader_parameter(&"wave_height")
	_wave_speed = look.get_shader_parameter(&"wave_speed")
	_wind = Vector2.from_angle(deg_to_rad(look.get_shader_parameter(&"wind_angle")))
	_wave_lean = look.get_shader_parameter(&"wave_lean")
	_gusts = look.get_shader_parameter(&"gusts")
	_breaker_height = look.get_shader_parameter(&"breaker_height")
	_breaker_seconds = look.get_shader_parameter(&"breaker_seconds")
	_wash_height = look.get_shader_parameter(&"wash_height")
	var move := _move(at, t)
	return _move(at - Vector2(move.x, move.z), t).y


func bed(at: Vector2) -> float:
	return _shore_at(at).r


func _move(p: Vector2, t: float) -> Vector3:
	var shore := _shore_at(p)
	if shore.g <= -9.0 - FINE * 1.5:
		return Vector3.ZERO
	var field := _field_at(p)
	var past := (-p).max(p - _map_size)
	var far_out := maxf(smoothstep(24.0, 60.0, shore.g), smoothstep(-22.0, -3.0, maxf(past.x, past.y)))
	var d := lerpf(shore.g, field.x, far_out)
	var inward := -Vector2(_shore_at(p + Vector2(3.0, 0.0)).g - _shore_at(p - Vector2(3.0, 0.0)).g, _shore_at(p + Vector2(0.0, 3.0)).g - _shore_at(p - Vector2(0.0, 3.0)).g) / 6.0
	var away := (-inward).lerp(Vector2(field.y, field.z), far_out)
	var face := lerpf(lerpf(0.6, 1.0, clampf(inward.dot(_wind) + 0.4, 0.0, 1.0)) * smoothstep(0.25, 0.7, inward.length()), 1.0, far_out)
	var near := _noise_at(p.rotated(0.4) / 760.0 + _drift(_wind * 0.9, 760.0, t))
	var wide := _noise_at(p.rotated(-0.9) / 1310.0 + _drift(_wind * 1.7, 1310.0, t))
	var bend := _noise_at(p.rotated(0.7) / 830.0)
	var turn := roundf(HOUR / _breaker_seconds) / HOUR * t + ((bend.b - 0.5) * 0.9 + (bend.a - 0.5) * 0.25) * SLOW / _speed(d)
	d += ((wide.a - 0.5) * 14.0 + (_noise_at(p.rotated(1.7) / 3700.0).b - 0.5) * 42.0) * clampf((d - 20.0) / 140.0, 0.0, 1.0)
	var gust := lerpf(1.0, lerpf(0.35, 1.35, wide.g), _gusts)
	var power: Array[float] = [wide.b, near.b, near.a, wide.a]
	var at := turn + _travel(d)
	var count := floori(at)
	var size := lerpf(_wave_size(count, p), _wave_size(count + 1, p), smoothstep(0.5, 0.8, at - count))
	var move := _swells(p, d, away, at, size, power, gust, t) + _breakers(d, away, at - count, size * face, -shore.r)
	var beach := 1.0 - smoothstep(48.0, 66.0, shore.g)
	if beach > 0.0:
		var part := fposmod(turn, 1.0)
		var wash := smoothstep(0.0, 0.2, part) * (1.0 - smoothstep(0.24, 0.92, part)) * _wave_size(floori(turn), p)
		wash -= 0.1 * smoothstep(0.5, 0.95, part) * (1.0 - smoothstep(0.95, 1.0, part))
		move.y += wash * _wash_height * 1.25 * (1.0 - smoothstep(0.0, 9.0, shore.g)) * beach * shore.a
	return move * lerpf(shore.a, 1.0, smoothstep(6.0, 9.0, shore.g))


func _swells(p: Vector2, d: float, away: Vector2, at: float, size: float, power: Array[float], gust: float, t: float) -> Vector3:
	var open := smoothstep(9.0, 46.0, d)
	if open <= 0.0:
		return Vector3.ZERO
	var arm := p - MIDDLE
	var around := arm.angle() / TAU
	var across := Vector2(-arm.y, arm.x) / (arm.length_squared() * TAU)
	var part := 0.3 * size * 1.25 * lerpf(1.0, gust, 0.5)
	var sum := part * cos(TAU * at)
	var lean := -away * part * sin(TAU * at) * 0.8
	for i in SWELL.size():
		var wave := SWELL[i]
		var keep := 1.0 - smoothstep(wave.x * 0.13, wave.x * 0.3, FINE)
		var beat := d / wave.x + around * wave.y + (power[(i + 1) % 4] - 0.5) * 5.0 / wave.x + fposmod(roundf(_wave_speed * 0.8 * sqrt(9.81 / (TAU * wave.x)) * HOUR) / HOUR * t, 1.0)
		part = wave.z * lerpf(0.4, 1.5, power[i % 4]) * lerpf(1.0, gust, 0.6 if i < 2 else 1.0) * keep
		sum += part * cos(TAU * beat)
		lean -= (away / wave.x + across * wave.y).normalized() * part * sin(TAU * beat) * (0.8 if i < 3 else 0.5)
	var lift := 1.25 * pow(clampf(0.5 + 0.5 * sum, 0.0, 1.0), 1.7) - 0.12
	var crest := clampf(lift, 0.0, 1.0) * open
	var push := (lean - away * crest * crest * 0.3) * _wave_lean
	return Vector3(push.x, lift, push.y) * _wave_height * open


func _breakers(d: float, away: Vector2, s: float, strong: float, deep: float) -> Vector3:
	var beach := smoothstep(74.0, 24.0, d)
	if beach <= 0.0:
		return Vector3.ZERO
	var width := maxf(lerpf(0.09, 0.16, smoothstep(10.0, 40.0, d)), minf(FINE * 1.5 / (_speed(d) * _breaker_seconds), 0.4))
	deep = clampf(deep, 0.0, 1.4)
	var room := minf(0.06 + 0.4 * deep + 0.5 * deep * deep, 1.0) * _breaker_height
	var lift := maxf(smoothstep(1.0 - width, 1.0, s), exp(-s * 5.5) * (1.0 - smoothstep(0.6, 0.9, s)))
	lift *= strong * smoothstep(74.0, 17.0, d) * room * beach
	return Vector3(-away.x * 0.8 * _wave_lean, 1.0, -away.y * 0.8 * _wave_lean) * lift


func _wave_size(count: int, p: Vector2) -> float:
	var beat := posmod(count, roundi(HOUR / _breaker_seconds))
	var pick := Vector2(_hash(beat, 3), _hash(beat, 17))
	return minf(lerpf(0.7, 1.1, _hash(beat, 29)) * lerpf(0.45, 1.3, _noise_at(p / 610.0 + pick).b), 1.15)


func _hash(x: int, y: int) -> float:
	var n := (x * 1597334677 & MASK) ^ (y * 3812015801 & MASK)
	n = (n ^ (n >> 15)) * 2246822519 & MASK
	return (n >> 8) / 16777215.0


func _speed(away: float) -> float:
	return minf(SLOW + QUICKEN * maxf(away, 0.0), FULL_SPEED)


func _travel(away: float) -> float:
	return (log(1.0 + QUICKEN * clampf(away, 0.0, FULL_AWAY) / SLOW) / QUICKEN + maxf(away - FULL_AWAY, 0.0) / FULL_SPEED) / _breaker_seconds


func _drift(speed: Vector2, tile: float, t: float) -> Vector2:
	return (speed * HOUR / tile).round() / HOUR * t


func _shore_at(p: Vector2) -> Color:
	var shore := _sample(_shore, p / _map_size, false)
	var away := (-p).max(p - _map_size).max(Vector2.ZERO).length()
	shore.g += away
	shore.r = lerpf(shore.r, -0.9, clampf(away * 0.1, 0.0, 1.0))
	return shore


func _field_at(p: Vector2) -> Vector3:
	var inside := p.clamp(MIDDLE - Vector2.ONE * FIELD_HALF, MIDDLE + Vector2.ONE * FIELD_HALF)
	var field := _sample(_field, (inside - MIDDLE) / 2048.0 + Vector2(0.5, 0.5), false)
	return Vector3(field.r + p.distance_to(inside), field.g, field.b)


func _noise_at(uv: Vector2) -> Color:
	return _sample(_noise, uv, true)


func _sample(image: Image, uv: Vector2, repeat: bool) -> Color:
	var size := image.get_size()
	var spot := uv * Vector2(size) - Vector2(0.5, 0.5)
	var low := Vector2i(spot.floor())
	var high := low + Vector2i.ONE
	var part := spot - Vector2(low)
	if repeat:
		low = Vector2i(posmod(low.x, size.x), posmod(low.y, size.y))
		high = Vector2i(posmod(high.x, size.x), posmod(high.y, size.y))
	else:
		low = low.clamp(Vector2i.ZERO, size - Vector2i.ONE)
		high = high.clamp(Vector2i.ZERO, size - Vector2i.ONE)
	return image.get_pixel(low.x, low.y).lerp(image.get_pixel(high.x, low.y), part.x).lerp(image.get_pixel(low.x, high.y).lerp(image.get_pixel(high.x, high.y), part.x), part.y)

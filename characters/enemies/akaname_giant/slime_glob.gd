class_name SlimeGlob
extends Node3D

const ARC := 2.6
const HIGH := 2.0
const POOL := 1.7
const Stream := preload("res://characters/enemies/akaname_giant/slime_stream.gd")
const THICK := 0.4
const TRAILS := 0.24

var radius: float = 1.5
var damage: float = 14.0

var _boss: AkanameGiant
var _from: Vector3
var _to: Vector3
var _flight: float = 1.0
var _elapsed: float = 0.0
var _drawn: float = 0.0
var _landed := false
var _stream := Stream.new()
var _mark: DangerMarker

static func spit(boss: AkanameGiant, from: Vector3, to: Vector3, seconds: float) -> SlimeGlob:
	var glob := SlimeGlob.new()
	glob._boss = boss
	glob._from = from
	glob._to = to
	glob._flight = seconds
	glob.damage = boss.spit_damage
	glob.radius = boss.spit_radius
	boss.get_parent().add_child(glob)
	return glob

func _ready() -> void:
	global_position = _to
	_mark = DangerMarker.new()
	add_child(_mark)
	_mark.show_circle(0.0, radius, _flight, _flight + 0.12)
	_stream.layers = AkanameGiant.BODY_LAYER
	add_child(_stream)

func _process(delta: float) -> void:
	_drawn += delta
	_draw_gush(_drawn)

## Thick in front and drawn out behind, still tied to his mouth as it leaves. The rest runs into the pool where it falls
func _draw_gush(now: float) -> void:
	var spots: PackedVector4Array = []
	var born: PackedFloat32Array = []
	var long := minf(now, TRAILS)
	var down := maxf(now - _flight, 0.0) / TRAILS
	if down >= 1.0:
		_stream.hide()
		return
	for i in Stream.SPOTS:
		var back := lerpf(down, 1.0, pow(1.0 - float(i) / (Stream.SPOTS - 1), 1.5))
		var spot := _way((now - back * long) / _flight)
		var wide := sqrt(1.0 - pow(1.0 - minf(back / 0.2, 1.0), 2.0)) * pow(1.0 - back, 1.1) * (1.0 + 0.25 * sin(back * 14.0 - now * 9.0))
		spots.append(Vector4(spot.x, spot.y, spot.z, THICK * wide))
		born.append(back * TRAILS)
	_stream.lay(spots, born, _to.y)

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _landed:
		if _elapsed >= _flight + TRAILS + 0.1:
			queue_free()
		return
	if _elapsed >= _flight:
		_land()

func _way(t: float) -> Vector3:
	return _from.lerp(_to, t) + Vector3.UP * ARC * 4.0 * t * (1.0 - t)

func _land() -> void:
	_landed = true
	_drawn = maxf(_drawn, _flight)
	if not is_instance_valid(_boss) or not _boss.is_alive():
		return
	_boss.play_sound(_boss.splat_sound)
	_boss.slime.pour(_to, _to, POOL, _boss.slime_life)
	var player := _boss.get_player() as Player
	if player == null or not player.is_alive() or _boss.player_calms_enemies() or not holds(player.global_position):
		return
	player.hurtbox.take_hit(damage, _from)

func holds(point: Vector3, slack: float = 0.0) -> bool:
	var off := point - _to
	return Vector2(off.x, off.z).length() <= radius + slack and absf(off.y) <= HIGH

func is_flying() -> bool:
	return not _landed

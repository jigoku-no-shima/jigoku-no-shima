## With his horns on fire his club opens a burning crack that runs on ahead of it.
## It lies marked on the ground from the first moment of the blow, turns with it and stops at walls and pillars
extends Node3D

const Burn := preload("res://characters/enemies/gozu/gozu_burn.gd")
const LONG := 8.0
const WIDE := 1.3
const FROM := 1.6
const RUNS := 13.0
const LEAST := 1.5

var _boss: GozuBoss
var _mark: DangerMarker
var _burn: Burn
var _long := 0.0
var _shown := 0.0
var _gone := 0.0
var _way: Vector3

static func aim(boss: GozuBoss, wait: float) -> Node3D:
	var line: Node3D = new()
	line._boss = boss
	boss.get_parent().add_child(line)
	line._lie()
	line._mark = DangerMarker.new()
	line.add_child(line._mark)
	boss.keep_off_bodies(line._mark)
	line._shown = line._long
	line._mark.show_strip(WIDE, FROM, line._long, wait, wait + 0.1, true, true)
	return line

func _lie() -> void:
	global_transform = Transform3D(Basis(Vector3.UP, _boss.marker.global_rotation.y), _boss.global_position)
	_way = -global_basis.z
	_long = maxf(_boss.room_ahead(_way, FROM + LONG) - FROM, 0.0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_boss) or (_burn == null and not _boss.is_smashing()):
		queue_free()
		return
	if _burn == null:
		_lie()
		_mark.set_step(_long - _shown)
		return
	_gone = minf(_gone + RUNS * delta, _long)
	_burn.follow(global_position + _way * (_gone + Burn.BEHIND))
	if _gone >= _long:
		_burn.stop_growing()
		queue_free()

func light() -> Burn:
	if _long < LEAST:
		queue_free()
		return null
	global_position += _way * FROM
	_mark.position.z += FROM
	_burn = Burn.trail(_boss, global_position, _way)
	return _burn

func _exit_tree() -> void:
	if is_instance_valid(_burn):
		_burn.stop_growing()

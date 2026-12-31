extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CAGE := preload("res://assets/cave/gozu_cage.tscn")
const PILLAR := preload("res://assets/cave/gozu_pillar.tscn")
const Flail := preload("res://characters/enemies/gozu/gozu_flail.gd")
const OWN_ATTACKS: Array[Array] = [[&"sweep", &"kick"], [&"cast", &"whirl", &"heave"], [&"gore"]]


class StubBarrier extends ArenaBarrier:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


var _player: Player
var _gozu: GozuBoss
var _more_cages: Array[Vector3] = []


func _start() -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0, 0.05, 5)
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	_gozu = GOZU.instantiate()
	for spot: Vector3 in ([Vector3(1.3, 3.1, -1.3), Vector3(6, 3.1, 3)] as Array[Vector3]) + _more_cages:
		var cage: Node3D = CAGE.instantiate()
		cage.position = spot
		_root.add_child(cage)
		_gozu.cages.append(cage)
	var pillar: Node3D = PILLAR.instantiate()
	pillar.position = Vector3(0, 0, -7)
	_root.add_child(pillar)
	_gozu.pillars.append(pillar)
	_root.add_child(_gozu)
	await wait_physics_frames(5)


func _to_phase(phase: int) -> void:
	for health: float in [_gozu.phase_two_health, _gozu.phase_three_health].slice(0, phase - 1):
		_gozu.stats.current_health = health - 1.0
		_gozu.state_machine.change_state(&"Chase")
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) == &"Shift", 4.0), "changes")
		_skip_rage()
		assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return _state(_gozu) != &"Shift", 12.0), "changed")
	assert_eq(_gozu.phase, phase)


func _skip_rage() -> void:
	_gozu.state_machine.current_state._elapsed = 2.9


func _look_away() -> void:
	var other_view := Camera3D.new()
	_root.add_child(other_view)
	other_view.make_current()


func _assert_fresh() -> void:
	assert_eq(_state(_gozu), &"Idle")
	assert_eq(_gozu.phase, 1)
	assert_eq(_gozu.stats.current_health, _gozu.stats.get_stat(StatNames.MAX_HEALTH))
	assert_null(_gozu.flail)
	assert_false(_gozu.look.burning)
	assert_eq(_gozu._burns.size() + _gozu._drops.size(), 0)
	assert_false(_gozu.hurtbox.ignores_hits)
	for cage in _gozu.cages:
		assert_false(cage.down, "hangs again")
		assert_true(cage.model.visible)
	for pillar in _gozu.pillars:
		assert_false(pillar.broken, "stands again")
	assert_eq(_gozu.attacks, _gozu._first_attacks)

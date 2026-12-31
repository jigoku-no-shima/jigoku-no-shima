extends "res://dev/test/boss_yard.gd"

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const BARS := preload("res://ui/enemy_bars/enemy_bars.tscn")
const ALL: Array[PackedScene] = [GOZU, MEZU, CEDAR, GIANT]
const LEAVING: Array = [[GOZU, 0.1], [GOZU, 3.4], [MEZU, 0.1], [MEZU, 3.4], [CEDAR, 0.1], [CEDAR, 3.4], [GIANT, 0.1], [GIANT, 3.4]]


class StubBarrier extends ArenaBarrier:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


var _player: Player
var _scene: Cutscene
var _boss: Boss
var _bag: Dictionary


func before_each() -> void:
	super()
	_bag = Inventory.save_state()
	Inventory.load_state({})
	Missions.load_state({"active": []})


func after_each() -> void:
	get_tree().paused = false
	Missions.set_process(true)
	Inventory.load_state(_bag)
	for action in [&"ui_accept", &"attack"]:
		Input.action_release(action)


func _start(kind: PackedScene, at := Vector3(0, 0.05, 3)) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	_root.add_child(_player)
	_scene = CUTSCENE.instantiate()
	_root.add_child(_scene)
	_boss = kind.instantiate()
	if _boss is ArenaBoss:
		(_boss as ArenaBoss).wakes_for = &""
	_root.add_child(_boss)
	await wait_physics_frames(20)


func _beat() -> void:
	_boss.hurtbox.ignores_hits = false
	_boss.stats.take_damage(99999.0)


func _play_through() -> void:
	assert_true(await Fixtures.wait_for(get_tree(), _scene.is_playing, 3.0), "the scene starts")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not _scene.is_playing(), 18.0), "and ends")


func _assert_free() -> void:
	assert_false(get_tree().paused)
	assert_true(Missions.is_processing())
	assert_false(_player.is_talking)
	assert_true(_player.camera.current)
	assert_eq(_player.state_machine.current_state.name, &"Idle")
	await wait_physics_frames(20)
	assert_eq(_player.find_children("*", "HandAct", true, false).size(), 0, "hands free")
	assert_false(_root.has_node(^"BossEnding"))

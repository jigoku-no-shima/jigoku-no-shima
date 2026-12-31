extends "res://dev/test/boss_yard.gd"

const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const CUTSCENE := preload("res://ui/cutscene/cutscene.tscn")
const ENMA_STOMP := preload("res://characters/enemies/enma/enma_stomp.tres")
const CEDAR_WAKES := {"active": ["sticky_situation"], "steps": {"sticky_situation": 1}}
const ENMA_WAKES := {"active": ["jigoku_no_shima"], "steps": {"jigoku_no_shima": 0}}

var _player: Player
var _hits: Array[float] = []
var _clock := 0


func before_each() -> void:
	super.before_each()
	Inventory.load_state({})
	Missions.load_state({"active": []})
	_hits.clear()


func after_each() -> void:
	for action in [&"attack", &"forward", &"back"]:
		Input.action_release(action)
	if is_instance_valid(_root):
		_root.free()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Missions.set_process(true)
	Missions.load_state({"active": []})


func _begin(kind: PackedScene, at := Vector3(0, 0.05, 3), wakes := {}) -> Boss:
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	_root.add_child(_player)
	_player.set_checkpoint(Vector3(-60, 0.05, 0))
	assert_true(await wait_until(_player.is_on_floor, 2.0), "player landed")
	if not wakes.is_empty():
		Missions.load_state(wakes)
	var boss: Boss = kind.instantiate()
	if boss is ArenaBoss:
		(boss as ArenaBoss).wakes_for = &""
	_root.add_child(boss)
	await wait_physics_frames(5)
	_player.hurtbox.hit_received.connect(func(_damage: float) -> void: _hits.append(Engine.get_physics_frames() / 60.0))
	return boss


func _hold(boss: Boss) -> void:
	boss.state_machine.process_mode = Node.PROCESS_MODE_DISABLED

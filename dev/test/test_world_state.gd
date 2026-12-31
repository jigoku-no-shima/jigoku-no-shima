extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const NPC_SCENE := preload("res://characters/npcs/npc.tscn")
const CUBE_SCENE := preload("res://systems/items/temp_cube.tscn")
const WORLD_STATE_SCENE := preload("res://systems/world_state/world_state.tscn")
const Fixtures := preload("res://dev/test/fixtures.gd")
const SLOT := 1

var _game: Node3D
var _world: Node
var _player: Player
var _npc: NPC
var _cube: CarryItem
var _missions: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real saves"
	return false


func before_all() -> void:
	_missions = Missions.save_state()


func before_each() -> void:
	_build()


func after_each() -> void:
	if is_instance_valid(_game):
		_game.free()


func after_all() -> void:
	Save.delete_slot(SLOT)
	Save._slot = 0
	Inventory.load_state({})
	Missions.load_state(_missions)


func _build() -> void:
	if is_instance_valid(_game):
		_game.free()
	_game = Node3D.new()
	_player = PLAYER_SCENE.instantiate()
	_npc = NPC_SCENE.instantiate()
	_npc.name = "Villager"
	_cube = CUBE_SCENE.instantiate()
	_cube.name = "Cube"
	_world = WORLD_STATE_SCENE.instantiate()
	for node in [_player, _npc, _cube, _world]:
		_game.add_child(node)
	add_child(_game)


func _reload(data: Dictionary) -> void:
	var text := JSON.stringify(data)
	_build()
	_world.load_state(JSON.parse_string(text))


func _wait_for_game() -> Node:
	var entered := func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.scene_file_path == Save.GAME_SCENE and not Save.is_loading()
	assert_true(await Fixtures.wait_for(get_tree(), entered, 60), "game scene opened")
	return get_tree().current_scene


func _leave_game() -> void:
	if Dialogue.active:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		get_viewport().push_input(key)
	get_tree().unload_current_scene()
	await get_tree().process_frame


func test_saves_each_npc_and_cube_by_its_path_from_the_game_root() -> void:
	var data: Dictionary = _world.save_state()
	assert_eq(data["npcs"].keys(), ["Villager"])
	assert_eq(data["items"].keys(), ["Cube"])


func test_npc_flags_survive_a_json_round_trip() -> void:
	_npc.has_received_item = true
	_npc._heard_conversation = true
	_reload(_world.save_state())
	assert_true(_npc.has_received_item)
	assert_true(_npc._heard_conversation)


func test_a_given_cube_stays_gone() -> void:
	_cube.consume(_npc)
	var data: Dictionary = _world.save_state()
	assert_eq(data["gone"], ["Cube"])
	assert_false(data["items"].has("Cube"))
	_reload(data)
	assert_true(_cube.is_queued_for_deletion())
	data = _world.save_state()
	assert_eq(data["gone"], ["Cube"])
	assert_false(data["items"].has("Cube"))


func test_a_moved_cube_loads_where_it_was_left() -> void:
	_cube.global_position = Vector3(3.0, 1.5, -2.0)
	_cube.global_rotation = Vector3(0.0, 1.2, 0.0)
	_reload(_world.save_state())
	assert_almost_eq(_cube.global_position.distance_to(Vector3(3.0, 1.5, -2.0)), 0.0, 0.0001)
	assert_almost_eq(_cube.global_rotation.y, 1.2, 0.0001)
	assert_false(_cube.is_held)


func test_a_held_cube_loads_in_the_players_hands() -> void:
	assert_true(_player.pick_up(_cube))
	_reload(_world.save_state())
	assert_eq(_player.held_item, _cube)
	assert_true(_cube.is_held)


func test_unknown_saved_paths_are_reported() -> void:
	_world.load_state({"npcs": {"Old/Villager": {}}, "items": {"Old/Cube": {}}, "gone": ["Old/Other"]})
	assert_push_error("no NPC at Old/Villager")
	assert_push_error("no carry item at Old/Cube")
	assert_push_error("no carry item at Old/Other")
	assert_false(_cube.is_queued_for_deletion())


func test_malformed_parts_fall_back_with_an_error() -> void:
	var start := _cube.global_position
	_world.load_state({"npcs": "none", "items": {"Cube": {"position": [1.0, "up", 3.0]}}, "gone": "Cube"})
	assert_push_error("saved npcs has the wrong type")
	assert_push_error("saved gone has the wrong type")
	assert_push_error("saved position is not three numbers")
	assert_eq(_cube.global_position, start)
	assert_false(_cube.is_queued_for_deletion())


func test_continue_keeps_a_given_cube_gone_and_npcs_remember() -> void:
	_game.free()
	assert_true(Save.start_new_game(SLOT))
	Save.play_opening = false
	var game := await _wait_for_game()
	var villager: NPC = game.get_node("Map/Village/NPCs/Tetsu")
	var hisako: NPC = game.get_node("Map/Village/NPCs/Hisako")
	var cube: CarryItem = game.get_node("Map/Cave/SmithingCube")
	cube.consume(villager)
	villager.has_received_item = true
	hisako._heard_conversation = true
	assert_true(Save.save_game())
	await _leave_game()
	assert_true(Save.start_slot(SLOT))
	game = await _wait_for_game()
	assert_true(game.get_node("Map/Village/NPCs/Tetsu").has_received_item)
	assert_true(game.get_node("Map/Village/NPCs/Hisako")._heard_conversation)
	var cube_gone := func() -> bool: return game.get_node_or_null("Map/Cave/SmithingCube") == null
	assert_true(await Fixtures.wait_for(get_tree(), cube_gone, 2), "given cube removed")
	await _leave_game()


func test_two_owed_drops_are_paid_once_each() -> void:
	Fixtures.register_items()
	Inventory.load_state({})
	_world.owe(Fixtures.BAIT)
	_world.owe(Fixtures.SWORD)
	_world._pay_owed()
	assert_eq(Inventory.count(Fixtures.BAIT), 1)
	assert_eq(Inventory.count(Fixtures.SWORD), 1)

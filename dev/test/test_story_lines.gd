extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const KAZUO := preload("res://characters/npcs/kazuo.tscn")
const HISAKO := preload("res://characters/npcs/hisako.tscn")
const TETSU := preload("res://characters/npcs/tetsu.tscn")
const JOEN := preload("res://characters/npcs/joen.tscn")
const KAIRI := preload("res://characters/npcs/kairi.tscn")
const FARMER := preload("res://characters/npcs/farmer.tscn")
const YOHEI := preload("res://characters/npcs/yohei.tscn")
const CEDAR := preload("res://characters/enemies/cedar/cedar.tscn")

var _player: Player


func before_each() -> void:
	Inventory.load_state({})
	Missions.load_state({"active": []})
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.state_machine.process_mode = Node.PROCESS_MODE_DISABLED


func after_each() -> void:
	if Dialogue.active:
		Dialogue.hide_dialogue()
	Missions.load_state({"active": []})
	Inventory.load_state({})
	get_tree().paused = false


func _read() -> Array[String]:
	var pages: Array[String] = []
	while Dialogue.active:
		pages.append("%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)])
		Dialogue.hide_dialogue()
		Dialogue.choice_made.emit(0)
	return pages


func test_kazuo_says_why_he_hid_it_and_what_comes_next() -> void:
	var kazuo: NPC = KAZUO.instantiate()
	add_child_autofree(kazuo)
	await wait_process_frames(2)
	Missions.load_state({"active": ["the_truth"], "done": ["jigoku_no_shima"]})
	kazuo.start_dialogue(_player)
	kazuo.begin_talking()
	var pages := _read()
	Missions._popups.clear()
	assert_eq(pages.size(), 8)
	assert_eq(pages[1], "You still had hope, and nobody wanted to be the one to take it away. [...]")
	assert_eq(pages[4], "Of all of us, only Kairi is innocent. She was born here. [...]")
	assert_eq(pages[5], "Who judges the dead now, I can't say. [...]")
	assert_eq(pages[6], "Nobody can banish us anymore. What we did stays with us. But the island is ours now, and we can make it better. [...]")
	assert_string_ends_with(pages[7], "I offer you this Halo. [Thank you]")
	assert_true(Missions.is_done(&"the_truth"))
	assert_eq(Inventory.count(&"halo"), 1)


func _first_page(scene: PackedScene) -> String:
	var npc: NPC = scene.instantiate()
	add_child_autofree(npc)
	npc.start_dialogue(_player)
	npc.begin_talking()
	return _read_one()


func _read_one() -> String:
	var page := "%s [%s]" % [Dialogue.text_label.text, ", ".join(Dialogue._options)]
	Dialogue.hide_dialogue()
	return page


func test_everyone_sends_you_to_kazuo_before_the_truth() -> void:
	const GO := "Go and see Kazuo. He should be the one to tell you. [Goodbye]"
	var story: Array[StringName] = [&"where_am_i", &"seek_the_elder", &"lost_kairi", &"shore_pests", &"foul_water", &"sticky_situation", &"find_joen", &"warden", &"jigoku_no_shima"]
	Missions._done.assign(story)
	Missions._active.assign([&"the_truth"])
	Missions._step[&"the_truth"] = 0
	assert_eq(_first_page(TETSU), GO)
	assert_eq(_first_page(FARMER), GO)
	assert_eq(_first_page(KAIRI), "Papa is waiting for you. He looks sad. [Goodbye]")
	assert_string_ends_with(_first_page(YOHEI), "[Shop, Goodbye]")
	assert_string_starts_with(_first_page(HISAKO), "Kairi keeps asking about the cliff")
	assert_string_starts_with(_first_page(JOEN), "Don't tell my brother")
	Missions._done.append_array([&"kairis_flower", &"smithing_cube"])
	assert_eq(_first_page(HISAKO), GO)
	assert_eq(_first_page(JOEN), GO)
	Missions._active.clear()
	Missions._done.append(&"the_truth")
	assert_string_starts_with(_first_page(TETSU), "Joen and I were conmen.")
	assert_string_starts_with(_first_page(HISAKO), "Kazuo and I envied")
	assert_string_starts_with(_first_page(YOHEI), "I sold medicine to the sick.")


func test_cedar_hints_on_the_second_talk() -> void:
	var cedar: CedarBoss = CEDAR.instantiate()
	cedar.position = Vector3(0, 0, 60)
	add_child_autofree(cedar)
	await wait_process_frames(2)
	var heard: Array[String] = []
	for i in 13:
		cedar.start_dialogue(_player)
		heard.append_array(_read())
	assert_eq(heard[1], "Everyone else was sent here for something. Me? I never did anything. [Goodbye]")
	assert_string_ends_with(heard[10], "It just isn't fair... [Goodbye]")
	assert_eq(heard[11], "Go. Leave me with my trees. [Goodbye]")
	assert_eq(heard[12], "Go. Leave me with my trees. [Goodbye]")

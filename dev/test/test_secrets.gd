extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MAP := preload("res://levels/map/map.tscn")
const PLAYER := preload("res://characters/player/character_1.tscn")
const CHEST := preload("res://assets/route/chest.tscn")
const CHEST_SCRIPT := preload("res://levels/map/islet_chest.gd")
const JIZO := preload("res://levels/map/secrets/offering_jizo.tscn")
const DIG_SPOT := preload("res://levels/map/secrets/dig_spot.tscn")
const BOTTLE := preload("res://levels/map/secrets/message_bottle.tscn")
const TANTO := preload("res://levels/map/secrets/tanto_find.tscn")
const NAGINATA := preload("res://levels/map/secrets/naginata_find.tscn")
const JIZO_SCRIPT := preload("res://levels/map/secrets/offering_jizo.gd")
const DIG_SCRIPT := preload("res://levels/map/secrets/dig_spot.gd")
const FOUND_SCRIPTS: Array[Script] = [preload("res://levels/map/secrets/message_bottle.gd"), preload("res://levels/map/secrets/pulled_weapon.gd")]
const CLIPS := preload("res://characters/player/clips/secret_acts.res")
const POSE := preload("res://levels/map/secrets/clip_pose.gd")
const ODD := preload("res://levels/map/secrets/odd_scarecrow.gd")
const PAINTING := &"painting_gate"
const STATUES := 8

var _inventory: Dictionary
var _money: Dictionary
var _missions: Dictionary
var _player: Player


func before_each() -> void:
	_inventory = Inventory.save_state()
	_money = Money.save_state()
	_missions = Missions.save_state()
	Inventory.load_state({})
	Money.set_balance(0)
	Missions.load_state({"active": []})
	Missions._popups.clear()
	Missions.set_process(false)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Missions._popups.clear()
	Missions.set_process(true)
	Missions.load_state(_missions)
	Money.load_state(_money)
	Inventory.load_state(_inventory)


func _placed(scripts: Array[Script], key: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var state := MAP.get_state()
	for i in state.get_node_count():
		var values := {&"path": str(state.get_node_path(i))}
		var scene := state.get_node_instance(i)
		var mine := false
		if scene != null:
			var root := scene.get_state()
			for k in root.get_node_property_count(0):
				values[root.get_node_property_name(0, k)] = root.get_node_property_value(0, k)
		for k in state.get_node_property_count(i):
			values[state.get_node_property_name(i, k)] = state.get_node_property_value(i, k)
		mine = values.get(&"script") in scripts
		if mine:
			assert_ne(str(values.get(key, "")), "", "%s has a name in saves" % values[&"path"])
			found.append(values)
	return found


func _floor() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)


func _free_again() -> bool:
	return await Fixtures.wait_for(get_tree(), func() -> bool: return not _player.is_talking, 8.0)


func _nothing_left_on_the_player() -> void:
	await wait_process_frames(3)
	var poses := _player.get_node("Armature/Skeleton3D").get_children().filter(func(node: Node) -> bool: return node.get_script() == POSE)
	assert_eq(poses, [])
	assert_eq(get_viewport().get_camera_3d(), _player.camera)
	assert_true(_player.equipment.right_hand.get_children().all(func(node: Node) -> bool: return not node is Node3D or node.visible))


func _texts() -> Array:
	return Missions._popups.map(func(popup: Dictionary) -> String: return popup.text)


func _max_health(of: Player) -> float:
	return of.stats.get_stat(StatNames.MAX_HEALTH)


func _statue(id := &"jizo_test") -> Node3D:
	var statue := JIZO.instantiate()
	statue.statue_id = id
	return add_child_autofree(statue)


func _buried(coins := 30) -> Node3D:
	var place := Node3D.new()
	var chest := CHEST.instantiate()
	chest.set_script(CHEST_SCRIPT)
	chest.name = "Chest"
	chest.save_id = "test_buried_chest"
	chest.coins = coins
	chest.collision_layer = 9
	place.add_child(chest)
	var spot := DIG_SPOT.instantiate()
	spot.name = "DigSpot"
	spot.save_id = "test_dig"
	spot.painting = PAINTING
	spot.chest = chest
	place.add_child(spot)
	place.position = Vector3(2, 0, 0)
	return add_child_autofree(place)


func test_every_secret_on_the_map_has_its_own_name_in_saves() -> void:
	var statues := _placed([JIZO_SCRIPT], &"statue_id")
	assert_eq(statues.size(), STATUES)
	var ids := statues.map(func(one: Dictionary) -> String: return str(one[&"statue_id"]))
	var names := ids.duplicate()
	var bottles: Array[StringName] = []
	for found in _placed(FOUND_SCRIPTS, &"save_id"):
		names.append(found[&"save_id"])
		assert_true(Items.exists(found[&"item_id"]), str(found[&"path"]))
		if String(found[&"item_id"]).begins_with("painting_"):
			bottles.append(found[&"item_id"])
	var wanted: Array[StringName] = []
	for spot in _placed([DIG_SCRIPT], &"save_id"):
		names.append(spot[&"save_id"])
		wanted.append(spot[&"painting"])
	bottles.sort()
	wanted.sort()
	assert_eq(bottles, wanted, "each painting leads to one place")
	assert_eq(bottles.size(), 3)
	for id: String in names:
		assert_eq(names.count(id), 1, id)
		assert_false(is_instance_valid(Save._systems.get(id)), "%s belongs to another system" % id)


func test_a_rice_ball_raises_health_once_for_good() -> void:
	var statue := _statue()
	var before := _max_health(_player)
	assert_true(statue.is_interactable())
	statue.start_dialogue(_player)
	assert_eq(_texts(), ["The little dish is empty. A rice ball would fit in it."])
	assert_eq(_max_health(_player), before)
	assert_true(statue.is_interactable(), "come back with one")
	_floor()
	Inventory.add(&"rice_ball", 2)
	statue.start_dialogue(_player)
	assert_eq(Inventory.count(&"rice_ball"), 2, "not before he sets it down")
	assert_false(statue.is_interactable())
	assert_true(await _free_again())
	assert_eq(Inventory.count(&"rice_ball"), 1)
	assert_eq(_max_health(_player), before + Player.OFFERING_HEALTH)
	assert_eq(_player.stats.current_health, before + Player.OFFERING_HEALTH)
	assert_true(statue.get_node("RiceBall").visible)
	assert_false(statue.is_interactable())
	_player.leave_offering(&"jizo_test")
	assert_eq(_max_health(_player), before + Player.OFFERING_HEALTH, "one statue counts once")
	await _nothing_left_on_the_player()


func test_a_hit_during_the_bow_keeps_the_rice_ball() -> void:
	_floor()
	var statue := _statue()
	Inventory.add(&"rice_ball", 1)
	statue.start_dialogue(_player)
	await wait_seconds(0.9)
	_player.stats.take_damage(3.0)
	assert_false(_player.is_talking)
	await wait_seconds(0.5)
	assert_eq(Inventory.count(&"rice_ball"), 1)
	assert_false(statue.get_node("RiceBall").visible)
	assert_true(statue.is_interactable())
	await _nothing_left_on_the_player()


func test_offerings_survive_a_save() -> void:
	var before := _max_health(_player)
	for id: StringName in [&"jizo_test", &"jizo_other"]:
		_player.leave_offering(id)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_player.save_state()))
	_player.free()
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	var statue := _statue()
	var untouched := _statue(&"jizo_third")
	assert_false(statue.get_node("RiceBall").visible)
	for i in 2:
		_player.load_state(saved)
		assert_eq(_max_health(_player), before + 2.0 * Player.OFFERING_HEALTH)
		assert_eq(_player.stats.current_health, before + 2.0 * Player.OFFERING_HEALTH)
	assert_true(statue.get_node("RiceBall").visible)
	assert_false(statue.is_interactable())
	assert_true(untouched.is_interactable())


func test_a_save_from_before_the_statues_loads() -> void:
	var before := _max_health(_player)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_player.save_state()))
	saved.erase("offerings")
	_player.leave_offering(&"jizo_test")
	_player.load_state(saved)
	assert_eq(_max_health(_player), before)
	assert_false(_player.has_offered_at(&"jizo_test"))
	saved["offerings"] = "broken"
	_player.load_state(saved)
	assert_eq(_max_health(_player), before)


func test_a_bottle_gives_its_painting_once() -> void:
	var bottle := BOTTLE.instantiate()
	bottle.save_id = "test_bottle"
	bottle.item_id = PAINTING
	add_child_autofree(bottle)
	Inventory.add(&"axe", Inventory.capacity())
	bottle.start_dialogue(_player)
	assert_eq(_texts(), ["Your inventory is full. Make room for the %s, then come back." % Items.get_item(PAINTING).display_name])
	assert_true(bottle.is_interactable())
	Missions._popups.clear()
	Inventory.remove(&"axe", 1)
	_floor()
	bottle.start_dialogue(_player)
	assert_false(bottle.is_interactable())
	assert_false(Inventory.has(PAINTING))
	assert_true(await _free_again())
	assert_true(Inventory.has(PAINTING))
	assert_eq(Missions._popups[0]["item"]["picture"], Items.get_item(PAINTING).picture)
	assert_false(bottle.is_interactable())
	assert_false(bottle.visible)
	var saved: Dictionary = bottle.save_state()
	bottle.load_state({})
	assert_true(bottle.is_interactable(), "an old save still has the bottle")
	bottle.load_state(saved)
	assert_false(bottle.visible)


func test_paintings_show_large_and_other_items_do_not() -> void:
	Dialogue._show_item(Missions._obtained_popup(Items.get_item(PAINTING))["item"])
	assert_eq(Dialogue._item_icon.texture, Items.get_item(PAINTING).picture)
	assert_gt(Dialogue._item_icon.offset_right, 100.0)
	Dialogue._show_item(Missions._obtained_popup(Items.get_item(&"tanto"))["item"])
	assert_eq(Dialogue._item_icon.texture, Items.get_item(&"tanto").icon)
	assert_eq(Dialogue._item_icon.offset_right, 52.0)
	assert_eq(Dialogue._item_picture.custom_minimum_size.y, 138.0)
	var info := ItemInfo.new()
	add_child_autofree(info)
	info.show_item(Items.get_item(PAINTING), Rect2())
	assert_eq(info.find_children("*", "TextureRect", true, false).size(), 1)
	info.show_item(Items.get_item(&"tanto"), Rect2())
	assert_eq(info.find_children("*", "TextureRect", true, false).size(), 0)


func test_digging_needs_the_painting_and_brings_up_the_chest() -> void:
	var place := _buried()
	var spot := place.get_node("DigSpot")
	var chest := place.get_node("Chest") as StaticBody3D
	assert_false(spot.is_interactable(), "nothing gives the place away")
	assert_false(chest.visible)
	assert_eq(chest.collision_layer, 0)
	Inventory.add(PAINTING, 1)
	spot.load_state({})
	assert_true(spot.is_interactable())
	_floor()
	_player.global_position = place.position + Vector3(0.6, 0, 0.6)
	await wait_physics_frames(2)
	var start := Time.get_ticks_msec()
	spot.start_dialogue(_player)
	assert_true(_player.is_talking)
	assert_false(spot.is_interactable())
	await wait_seconds(1.0)
	assert_false(chest.visible)
	assert_false(spot.save_state()["dug"])
	assert_true(Inventory.has(PAINTING), "a save now has neither")
	assert_true(await _free_again())
	assert_between((Time.get_ticks_msec() - start) / 1000.0, 4.5, 6.5)
	assert_true(chest.visible)
	assert_almost_eq(chest.position, Vector3.ZERO, Vector3.ONE * 0.001)
	assert_eq(chest.collision_layer, 9)
	assert_false(Inventory.has(PAINTING))
	assert_true(spot.save_state()["dug"])
	assert_false(spot.is_interactable())
	var away := _player.global_position - place.position
	assert_gt(Vector2(away.x, away.z).length(), 0.65, "never inside the chest")
	await _nothing_left_on_the_player()
	assert_false(chest.is_interactable(), "it opened by itself")
	await wait_seconds(0.6)
	assert_eq(Money.balance, 30)


func test_a_full_bag_leaves_the_dug_chest_shut() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	var chest := place.get_node("Chest")
	chest.item_id = &"stew"
	Inventory.add(&"axe", Inventory.capacity() - 1)
	place.get_node("DigSpot").start_dialogue(_player)
	await wait_seconds(1.5)
	assert_true(await _free_again())
	assert_false(Inventory.has(PAINTING))
	assert_eq(Inventory.count(&"stew") + int(chest.is_interactable()), 1, "given or still in the chest, never lost")


func test_a_death_stops_the_digging() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	place.get_node("DigSpot").start_dialogue(_player)
	await wait_seconds(1.2)
	_player.stats.take_damage(9999.0)
	assert_false(_player.is_talking)
	assert_eq(_player.state_machine.current_state.name, &"Dead")
	await wait_seconds(0.5)
	assert_true(Inventory.has(PAINTING))
	assert_false(place.get_node("Chest").visible)
	await _nothing_left_on_the_player()


func test_a_pause_holds_the_act() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	var spot := place.get_node("DigSpot")
	spot.start_dialogue(_player)
	await wait_seconds(1.5)
	get_tree().paused = true
	var at: float = spot._act.time
	for i in 20:
		await get_tree().process_frame
	assert_eq(spot._act.time, at)
	get_tree().paused = false
	assert_true(await _free_again())
	assert_true(place.get_node("Chest").visible)


func test_leaving_in_the_middle_of_an_act() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	place.get_node("DigSpot").start_dialogue(_player)
	await wait_seconds(1.2)
	place.free()
	await wait_seconds(0.3)
	assert_true(Inventory.has(PAINTING))
	assert_eq(_player.get_node("Armature/Skeleton3D").get_children().filter(func(node: Node) -> bool: return node.get_script() == POSE), [])


func test_every_clip_moves_real_bones() -> void:
	var skeleton: Skeleton3D = _player.get_node("Armature/Skeleton3D")
	assert_eq(CLIPS.get_animation_list().size(), 6)
	for clip_name in CLIPS.get_animation_list():
		var clip := CLIPS.get_animation(clip_name)
		assert_between(clip.length, 2.0, 5.0)
		assert_gt(clip.get_marker_names().size(), 3)
		for track in clip.get_track_count():
			assert_ne(skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames()), -1)


func test_a_hit_stops_the_digging_and_loses_nothing() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	var spot := place.get_node("DigSpot")
	spot.start_dialogue(_player)
	await wait_seconds(2.0)
	assert_true(place.get_node("Chest").visible, "its lid shows already")
	_player.stats.take_damage(5.0)
	assert_false(_player.is_talking)
	await wait_seconds(2.6)
	await _nothing_left_on_the_player()
	assert_false(place.get_node("Chest").visible)
	assert_true(Inventory.has(PAINTING))
	assert_true(spot.is_interactable())


func _assert_mound(spot: Node, there: bool) -> void:
	await wait_physics_frames(2)
	assert_eq(spot.get_node("Earth").visible, there)
	assert_eq(spot.get_node("Mound/Dome").disabled, not there)
	assert_eq(spot.is_in_group(DIG_SCRIPT.GROUP), there, "the ground is lowered only for a mound")


func test_a_place_without_its_painting_is_plain_ground() -> void:
	var spot := _buried().get_node("DigSpot")
	await _assert_mound(spot, false)
	spot.load_state({})
	Inventory.add(&"painting_cart", 1)
	_player.global_position = Vector3(0, 0, 200)
	await _assert_mound(spot, false)
	assert_false(spot.is_interactable())


func test_a_load_shows_the_mound_with_the_painting_and_never_a_dug_place_shut() -> void:
	Inventory.add(PAINTING, 1)
	var fresh := _buried().get_node("DigSpot")
	await _assert_mound(fresh, true)
	assert_true(fresh.is_interactable(), "a save from before the dig spots")
	fresh.get_parent().free()
	Inventory.remove(PAINTING, 1)
	var dug := _buried().get_node("DigSpot")
	dug.load_state({"dug": true})
	await _assert_mound(dug, true)
	assert_true(dug.get_node("../Chest").visible)
	assert_false(dug.is_interactable())


func test_the_mound_never_appears_in_view() -> void:
	var place := _buried()
	var spot := place.get_node("DigSpot")
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.look_at_from_position(place.position + Vector3(0, 3, 20), place.position)
	camera.make_current()
	await wait_process_frames(2)
	Inventory.add(PAINTING, 1)
	await wait_process_frames(3)
	await _assert_mound(spot, false)
	assert_false(spot.is_interactable())
	camera.look_at_from_position(place.position + Vector3(0, 3, 4), place.position + Vector3(0, 3, 40))
	await wait_process_frames(3)
	await _assert_mound(spot, false)
	camera.look_at_from_position(place.position + Vector3(0, 3, 20), place.position + Vector3(0, 3, 40))
	await wait_process_frames(3)
	await _assert_mound(spot, true)
	assert_true(spot.is_interactable())
	Inventory.remove(PAINTING, 1)
	camera.look_at_from_position(place.position + Vector3(0, 3, 20), place.position)
	await wait_process_frames(3)
	await _assert_mound(spot, true)
	assert_false(spot.is_interactable(), "nothing to dig without the painting")


func test_a_dug_chest_loads_on_the_ground() -> void:
	var place := _buried()
	place.get_node("DigSpot").load_state({})
	assert_false(place.get_node("Chest").visible)
	place.get_node("DigSpot").load_state({"dug": true})
	assert_true(place.get_node("Chest").visible)
	assert_eq(place.get_node("Chest").collision_layer, 9)
	assert_eq(place.get_node("Chest").position, Vector3.ZERO)


func _walk_over(middle: Vector3, crown: float) -> void:
	for i in 8:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0)
		_player.velocity = Vector3.ZERO
		_player.global_position = middle + way * 1.8 + Vector3.UP * 0.02
		_player.spring_arm_pivot.rotation.y = _player.yaw_toward(middle)
		await wait_physics_frames(3)
		Input.action_press(&"forward")
		var highest := 0.0
		for k in 120:
			await get_tree().physics_frame
			highest = maxf(highest, _player.global_position.y - middle.y)
			if (_player.global_position - middle).dot(way) < -1.6:
				break
		Input.action_release(&"forward")
		assert_lt((_player.global_position - middle).dot(way), -1.5, "way %d goes across" % i)
		assert_between(highest, crown - 0.03, crown + 0.06, "way %d on top of it, not thrown up" % i)


func test_the_mound_carries_the_player_from_every_side() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	await _walk_over(place.position, 0.165)
	assert_true(place.get_node("DigSpot").is_interactable())
	place.get_node("DigSpot").load_state({"dug": true, "turn": 0.0, "heap": [0.0, 0.0, 5.0]})
	await wait_physics_frames(2)
	await _walk_over(place.position + Vector3(0, 0, 5), 0.24)


func test_the_weapons_are_given_once() -> void:
	_floor()
	for scene: PackedScene in [TANTO, NAGINATA]:
		var find := scene.instantiate()
		add_child_autofree(find)
		find.start_dialogue(_player)
		assert_true(await _free_again())
		assert_eq(Inventory.count(find.item_id), 1)
		assert_false(find.is_interactable())
		var again := {}
		again.merge(find.save_state())
		find.load_state(again)
		assert_false(find.is_interactable())
		assert_false(find.visible)


func test_a_pulled_weapon_is_in_his_hands_at_once(scene: PackedScene = use_parameters([TANTO, NAGINATA])) -> void:
	_floor()
	for id: StringName in [&"sword", &"iron_shield"]:
		Inventory.add(id, 1)
		_player.equip(id)
	var find := scene.instantiate()
	add_child_autofree(find)
	var id: StringName = find.item_id
	var old_shown := 0
	find.start_dialogue(_player)
	var sword := _player.equipment.weapon_model()
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not sword.visible, 1.0), "put away for the pull")
	while _player.is_talking:
		await get_tree().process_frame
		old_shown += int(is_instance_valid(sword) and sword.is_inside_tree() and sword.visible)
	for i in 10:
		await get_tree().process_frame
		old_shown += int(is_instance_valid(sword) and sword.is_inside_tree() and sword.visible)
	assert_eq(old_shown, 0, "the old weapon never comes back")
	var item := Items.get_item(id) as EquipmentData
	assert_true(_player.equipment.is_equipped(item), "in his hands")
	assert_true(_player.equipment.weapon_model().visible)
	assert_eq(Inventory.slot(Inventory.equipped_slot(id)).get("id"), id, "the bag marks the right copy")
	var shield := _player.equipment.get_equipped(&"left_hand")
	assert_eq(shield != null, item.slot != &"both_hands", "a shield stays only beside one hand")
	assert_eq(Inventory.count(&"sword"), 1)
	await _nothing_left_on_the_player()


func _field() -> Dictionary:
	var spots := Node3D.new()
	for i in 3:
		var spot := Marker3D.new()
		spots.add_child(spot)
		spot.position = Vector3(i * 4.0, 0, -8)
	add_child_autofree(spots)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees.x = -80
	add_child_autofree(sun)
	var crow := StaticBody3D.new()
	crow.set_script(ODD)
	crow.spots = spots
	crow.sun = sun
	crow.position = Vector3(0, 0, -8)
	add_child_autofree(crow)
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.position = Vector3(0, 1.5, 0)
	camera.make_current()
	_player.global_position = Vector3(0, 0, 3)
	return {"crow": crow, "camera": camera, "spots": spots}


func _look(field: Dictionary, degrees: float, seconds: float) -> void:
	field.camera.rotation_degrees.y = degrees
	for i in ceili(seconds / 0.05):
		field.crow._process(0.05)


func test_the_scarecrow_moves_only_after_he_was_seen_and_left() -> void:
	var field := _field()
	var crow: Node3D = field.crow
	crow.set_process(false)
	_look(field, 180, 2.0)
	assert_eq(crow._at, 0, "nobody saw him yet")
	_look(field, 0, 2.0)
	assert_eq(crow._at, 0, "never in view")
	_look(field, 180, 0.1)
	assert_eq(crow._at, 0, "a glance away is too short")
	_look(field, 180, 1.0)
	assert_eq(crow._at, 1)
	assert_eq(crow.global_position, field.spots.get_child(1).global_position)
	_look(field, 180, 5.0)
	assert_eq(crow._at, 1, "one step for each look")
	_look(field, 0, 0.1)
	_look(field, 180, 1.0)
	assert_eq(crow._at, 2)
	_look(field, 0, 0.1)
	_look(field, 180, 3.0)
	assert_eq(crow._at, 2, "the last spot is the end")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crow.save_state()))
	crow.load_state({})
	assert_eq(crow._at, 0)
	crow.load_state(saved)
	assert_eq(crow._at, 2)


func test_the_scarecrow_waits_while_the_next_spot_is_in_view() -> void:
	var field := _field()
	var crow: Node3D = field.crow
	crow.set_process(false)
	field.spots.get_child(1).position = Vector3(0, 0, 8)
	_look(field, 0, 0.5)
	_look(field, 180, 3.0)
	assert_eq(crow._at, 0, "he would appear before the player's eyes")
	_look(field, 90, 1.0)
	assert_eq(crow._at, 1)


func test_he_never_moves_in_view_of_a_turning_camera() -> void:
	var field := _field()
	var crow: Node3D = field.crow
	var camera: Camera3D = field.camera
	crow.set_process(false)
	seed(7)
	var moves := 0
	for round_number in 40:
		crow._stand(0)
		crow._seen = true
		var speed := randf_range(40.0, 900.0)
		var turn := randf() * 360.0
		for i in 200:
			turn += speed / 60.0
			camera.rotation_degrees.y = turn
			var before := crow.global_position
			var hidden := not _shows(camera, before)
			crow._process(1.0 / 60.0)
			if crow.global_position != before:
				moves += 1
				assert_true(hidden and not _shows(camera, crow.global_position), "seen at %.0f degrees a second" % speed)
	assert_gt(moves, 20)


func _shows(camera: Camera3D, foot: Vector3) -> bool:
	for up: float in [0.0, 0.7, 1.4, 2.1]:
		for side: float in [-0.9, 0.0, 0.9]:
			if camera.is_position_in_frustum(foot + Vector3(side, up, 0)):
				return true
	return false


func test_no_enemy_hurts_him_while_he_digs_a_chest_up() -> void:
	_floor()
	Inventory.add(PAINTING, 1)
	var place := _buried()
	await wait_process_frames(2)
	place.get_node("DigSpot").start_dialogue(_player)
	var health := _player.stats.current_health
	while _player.is_talking:
		_player.hurtbox.take_hit(5.0, Vector3.ZERO, true)
		await wait_physics_frames(10)
	assert_eq(_player.stats.current_health, health)
	assert_false(Inventory.has(PAINTING), "dug up")
	await wait_seconds(0.4)
	_player.hurtbox.take_hit(5.0, Vector3.ZERO, true)
	assert_lt(_player.stats.current_health, health, "over after it")

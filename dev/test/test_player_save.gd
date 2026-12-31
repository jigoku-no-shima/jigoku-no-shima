extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const TORCH := &"torch"
const AMULET := &"test_amulet"
const BONUS := 50.0

var _player: Player
var _stats: StatsComponent


func before_all() -> void:
	if not Items.exists(AMULET):
		var bonus := StatModifier.new()
		bonus.stat_name = "max_health"
		bonus.value = BONUS
		var amulet := EquipmentData.new()
		amulet.id = AMULET
		amulet.category = ItemData.Category.TOOL
		amulet.max_stack = 1
		amulet.slot = &"left_hand"
		amulet.modifiers.append(bonus)
		Items.register(amulet)


func before_each() -> void:
	_player = add_child_autofree(PLAYER_SCENE.instantiate())
	_stats = _player.stats


func after_all() -> void:
	Inventory.load_state({})


func _bag(id: StringName) -> void:
	var slots := []
	slots.resize(Inventory.capacity())
	slots.fill({})
	slots[0] = {"id": String(id), "count": 1}
	Inventory.load_state({"slots": slots})


func _max_health() -> float:
	return _stats.get_stat(StatNames.MAX_HEALTH)


func _max_stamina() -> float:
	return _stats.get_stat(StatNames.MAX_STAMINA)


func test_spot_facing_and_bars_survive_a_json_round_trip() -> void:
	_player.global_position = Vector3(12.5, 3.0, -4.25)
	_player.armature.rotation.y = 1.5
	_player.spring_arm_pivot.rotation.y = -2.0
	_player.spring_arm.rotation.x = 0.5
	_stats.take_damage(27.0)
	assert_true(_stats.try_spend_stamina(60.0))
	var text := JSON.stringify(_player.save_state())
	_player.load_state({})
	_player.load_state(JSON.parse_string(text))
	assert_eq(_player.global_position, Vector3(12.5, 3.0, -4.25))
	assert_almost_eq(_player.armature.rotation.y, 1.5, 0.0001)
	assert_almost_eq(_player.spring_arm_pivot.rotation.y, -2.0, 0.0001)
	assert_almost_eq(_player.spring_arm.rotation.x, 0.5, 0.0001)
	assert_eq(_stats.current_health, 73.0)
	assert_eq(_stats.current_stamina, 40.0)


func test_empty_data_resets_spot_facing_and_bars() -> void:
	var spawn := _player.global_position
	var yaw := _player.spring_arm_pivot.rotation.y
	_player.global_position = Vector3(5.0, 1.0, 5.0)
	_player.velocity = Vector3(1.0, 2.0, 3.0)
	_player.spring_arm_pivot.rotation.y = yaw + 2.0
	_stats.take_damage(50.0)
	_stats.try_spend_stamina(50.0)
	_player.load_state({})
	assert_eq(_player.global_position, spawn)
	assert_eq(_player.velocity, Vector3.ZERO)
	assert_almost_eq(_player.spring_arm_pivot.rotation.y, yaw, 0.0001)
	assert_eq(_stats.current_health, _max_health())
	assert_eq(_stats.current_stamina, _max_stamina())


func test_old_save_keeps_hands_and_resets_the_rest() -> void:
	_bag(TORCH)
	var spawn := _player.global_position
	_player.global_position = Vector3(5.0, 1.0, 5.0)
	_stats.take_damage(50.0)
	_player.load_state({"equipped": ["torch"]})
	assert_eq(_player.equipment.get_equipped(&"waist_right").id, TORCH)
	assert_eq(_player.global_position, spawn)
	assert_eq(_stats.current_health, _max_health())


func test_save_while_dead_stores_the_respawn_spot_and_full_bars() -> void:
	var spawn := _player.global_position
	_player.global_position = Vector3(5.0, 1.0, 5.0)
	_stats.try_spend_stamina(50.0)
	_stats.take_damage(_max_health())
	var data := _player.save_state()
	assert_eq(data["position"], [spawn.x, spawn.y, spawn.z])
	assert_eq(data["health"], _max_health())
	assert_eq(data["stamina"], _max_stamina())


func test_save_while_dead_uses_the_respawn_point_when_set() -> void:
	var shrine: Node3D = add_child_autofree(Node3D.new())
	shrine.position = Vector3(3.0, 0.0, -3.0)
	_player.respawn_point = shrine
	_stats.take_damage(_max_health())
	assert_eq(_player.save_state()["position"], [3.0, 0.0, -3.0])


func test_saved_zero_health_loads_full_and_can_still_die() -> void:
	_player.load_state({"health": 0.0})
	assert_eq(_stats.current_health, _max_health())
	watch_signals(_stats)
	_stats.take_damage(_max_health())
	assert_signal_emitted(_stats, "died")


func test_hud_bars_follow_a_load() -> void:
	var hud = add_child_autofree(HUD_SCENE.instantiate())
	_stats.stamina_regen_enabled = false
	_player.load_state({"health": 40.0, "stamina": 25.0})
	await wait_process_frames(1)
	assert_string_starts_with(hud.health_value.text, "40 / ")
	assert_string_starts_with(hud.stamina_value.text, "25 / ")


func test_max_health_item_does_not_cap_loaded_health() -> void:
	_bag(AMULET)
	var health := _max_health() + BONUS - 10.0
	_player.load_state({"equipped": [String(AMULET)], "health": health})
	assert_eq(_stats.current_health, health)


func test_saved_camera_pitch_is_clamped() -> void:
	_player.load_state({"facing": [0.0, 0.0, 3.0]})
	assert_almost_eq(_player.spring_arm.rotation.x, Player.LOOK_UP_LIMIT, 0.0001)


func test_malformed_values_fall_back_with_an_error() -> void:
	var spawn := _player.global_position
	_player.load_state({"position": [1.0, "up", 3.0], "facing": "north", "health": "lots", "stamina": null})
	assert_push_error("saved position is not three numbers")
	assert_push_error("saved facing is not three numbers")
	assert_push_error("saved health is not a number")
	assert_push_error("saved stamina is not a number")
	assert_eq(_player.global_position, spawn)
	assert_eq(_stats.current_health, _max_health())
	assert_eq(_stats.current_stamina, _max_stamina())

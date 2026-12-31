extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const HALO := preload("res://systems/items/models/halo.tscn")


func after_each() -> void:
	get_tree().paused = false


func after_all() -> void:
	Inventory.load_state({})


func test_halo_floats_and_turns_while_paused_under_an_always_parent() -> void:
	var holder := Node3D.new()
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child_autofree(holder)
	var halo: Node3D = HALO.instantiate()
	holder.add_child(halo)
	var crown: Node3D = halo.get_node(^"Crown")
	var rays: Node3D = crown.get_node(^"halo_hat/halo_rays")
	var hoop: Node3D = crown.get_node(^"halo_hat/halo_hoop")
	get_tree().paused = true
	await get_tree().process_frame
	var height := crown.position.y
	var rays_turn := rays.rotation.y
	var hoop_turn := hoop.rotation.y
	for i in 10:
		await get_tree().process_frame
	assert_ne(crown.position.y, height, "bobs")
	assert_gt(rays.rotation.y, rays_turn, "rays turn")
	assert_lt(hoop.rotation.y, hoop_turn, "hoop turns the other way")


func test_halo_goes_on_and_off_the_head() -> void:
	var player: Player = add_child_autofree(PLAYER_SCENE.instantiate())
	var item := Items.get_item(&"halo") as EquipmentData
	for i in 2:
		player.equipment.equip(item)
		assert_eq(player.equipment.head.get_child_count(), 1)
		assert_eq(player.equipment.head.get_child(0).name, &"Halo")
		await get_tree().process_frame
		player.equipment.unequip(&"head")
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(player.equipment.head.get_child_count(), 0)


func test_halo_stays_light_to_draw() -> void:
	var halo: Node3D = autofree(HALO.instantiate())
	var lights := halo.find_children("*", "Light3D", true, false)
	assert_eq(lights.size(), 1)
	assert_false((lights[0] as Light3D).shadow_enabled)
	var sparks := halo.find_children("*", "GPUParticles3D", true, false)
	assert_eq(sparks.size(), 1)
	assert_lte((sparks[0] as GPUParticles3D).amount, 20)


func _fight_scene() -> Player:
	var root := Node3D.new()
	add_child_autofree(root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -0.5
	root.add_child(body)
	var player: Player = PLAYER_SCENE.instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	assert_true(await wait_until(player.is_on_floor, 2.0), "player landed")
	return player


func _add_enemy(player: Player, path: String, at: Vector3) -> Enemy:
	var enemy: Enemy = (load(path) as PackedScene).instantiate()
	enemy.position = at
	player.get_parent().add_child(enemy)
	await wait_physics_frames(4)
	return enemy


func _is_flashing(enemy: Enemy) -> bool:
	return enemy.find_children("*", "MeshInstance3D", true, false).any(func(mesh: MeshInstance3D) -> bool: return mesh.material_overlay != null)


func _swing(player: Player) -> void:
	player.state_machine.change_state(&"Attack")
	await wait_seconds(player.attack_duration + 0.1)


func test_a_real_swing_hurts_only_without_the_halo() -> void:
	var player := await _fight_scene()
	var enemy := await _add_enemy(player, "res://characters/enemies/samishi/samishi.tscn", Vector3(0, 0.05, -1.3))
	enemy.stats.current_health = enemy.stats.get_stat(StatNames.MAX_HEALTH)
	player.stats.current_health = 9999.0
	var toward := player.yaw_toward(enemy.global_position)
	player.spring_arm_pivot.rotation.y = toward
	watch_signals(player.hitbox)
	watch_signals(enemy.hurtbox)
	var full := enemy.stats.current_health
	Fixtures.equip(player, &"halo")
	await _swing(player)
	assert_signal_emitted(player.hitbox, "hit_withheld", "the swing reached it")
	assert_eq(enemy.stats.current_health, full)
	assert_signal_not_emitted(player.hitbox, "hit_landed")
	assert_signal_not_emitted(enemy.hurtbox, "hit_received")
	assert_eq(enemy.state_machine.current_state.name, &"Idle", "not even noticed")
	player.unequip_item(&"halo")
	player.spring_arm_pivot.rotation.y = player.yaw_toward(enemy.global_position)
	await _swing(player)
	assert_signal_emitted(player.hitbox, "hit_landed")
	assert_lt(enemy.stats.current_health, full, "fights again at once")


func test_every_enemy_is_safe_from_the_wearer(path: String = use_parameters([
	"res://characters/enemies/gaki/gaki.tscn",
	"res://characters/enemies/akaname/akaname.tscn",
	"res://characters/enemies/samishi/samishi.tscn",
	"res://characters/enemies/onibi/onibi.tscn",
	"res://characters/enemies/cedar/cedar.tscn",
	"res://characters/enemies/mezu/mezu.tscn",
	"res://characters/enemies/gozu/gozu.tscn",
	"res://characters/enemies/enma/enma.tscn",
])) -> void:
	var player := await _fight_scene()
	Fixtures.equip(player, &"halo")
	var enemy := await _add_enemy(player, path, Vector3(0, 0.05, -4))
	var state: StringName = enemy.state_machine.current_state.name
	var health := enemy.stats.current_health
	var push := player.velocity
	watch_signals(player.hitbox)
	player.hitbox.activate()
	player.hitbox.strike(enemy.hurtbox)
	assert_eq(enemy.stats.current_health, health, "no damage")
	assert_eq(enemy.state_machine.current_state.name, state, "not stirred")
	assert_false(_is_flashing(enemy), "no flash")
	assert_eq(player.velocity, push, "no recoil")
	assert_signal_not_emitted(player.hitbox, "hit_landed")
	assert_signal_emit_count(player.hitbox, "hit_withheld", 1)
	player.unequip_item(&"halo")
	player.hitbox.activate()
	player.hitbox.strike(enemy.hurtbox)
	assert_lt(enemy.stats.current_health, health, "same hit without the Halo")
	assert_true(_is_flashing(enemy))
	assert_signal_emit_count(player.hitbox, "hit_landed", 1)
	await wait_seconds(0.2)


func test_the_words_say_peace_goes_both_ways() -> void:
	assert_string_contains(Items.get_item(&"halo").description, "you can't hurt them")
	assert_string_contains(Missions.get_mission(&"the_truth").complete_notice, "Take it off to fight.")

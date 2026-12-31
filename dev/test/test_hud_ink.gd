extends "res://dev/test/boss_yard.gd"

const BARS_SCENE := preload("res://ui/enemy_bars/enemy_bars.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const ENMA_BAR := preload("res://ui/boss_bar/enma_bar.gd")


func before_each() -> void:
	await super.before_each()
	_calm()


func after_each() -> void:
	_calm()


func _calm() -> void:
	if Dialogue.active:
		Dialogue.hide_dialogue()
	get_tree().paused = false


func _boss_fight(scene: PackedScene) -> Array:
	var player: Player = PLAYER_SCENE.instantiate()
	_root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	var arena := Area3D.new()
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = 20.0
	round_shape.height = 10.0
	shape.shape = round_shape
	arena.add_child(shape)
	_root.add_child(arena)
	var boss: Boss = scene.instantiate()
	boss.position = Vector3(0, 0, -8)
	boss.arena = arena
	_root.add_child(boss)
	boss.state_machine.set_physics_process(false)
	var bars := BARS_SCENE.instantiate()
	_root.add_child(bars)
	return [boss, bars]


func test_a_bar_grows_with_the_maximum_and_trails_a_loss() -> void:
	var bar := StatBar.new()
	add_child_autofree(bar)
	bar.set_values(100.0, 100.0)
	var before := bar.custom_minimum_size.x
	bar.set_values(60.0, 100.0)
	assert_eq(bar._shown, 0.6, "health drops at once")
	assert_eq(bar._chip, 1.0, "trail still shows what went")
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return bar._chip == bar._shown, 3.0))
	bar.set_values(75.0, 125.0)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return not bar.is_processing(), 5.0), "comes to rest")
	assert_gt(bar.custom_minimum_size.x, before)


func test_other_bosses_use_the_common_bar() -> void:
	var fight := _boss_fight(GOZU)
	var bars: Node = fight[1]
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return bars.shows_boss_bar(), 5.0))
	assert_false(bars._boss_bar.get_script() == ENMA_BAR)
	assert_eq(bars._boss_bar._name.text, "Gozu")


func test_enma_brings_his_own_bar_and_it_plays_an_ending() -> void:
	Missions.load_state({"active": ["jigoku_no_shima"]})
	var fight := _boss_fight(ENMA)
	var boss: Boss = fight[0]
	var bars: Node = fight[1]
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return bars.shows_boss_bar(), 5.0))
	var bar: BossBar = bars._boss_bar
	assert_true(bar.get_script() == ENMA_BAR)
	assert_eq(bar._name.text, "Enma")
	assert_eq(bar._title.text, "King of Jigoku")
	boss.stats.take_damage(boss.stats.current_health * 0.8)
	await wait_process_frames(3)
	assert_true(bar._raging)
	bars._update_boss_bar(true)
	assert_false(bar.visible, "hidden with the rest")
	Missions.load_state({})
	boss.stats.take_damage(9999.0)
	await wait_process_frames(3)
	assert_false(bars.shows_boss_bar())
	assert_true(is_instance_valid(bar), "ending plays")
	var left: WeakRef = weakref(bar)
	assert_true(await Fixtures.wait_for(get_tree(), func() -> bool: return left.get_ref() == null, 12.0), "then it goes")

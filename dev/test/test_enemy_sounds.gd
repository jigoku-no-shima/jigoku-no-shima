extends GutTest

const PLAYER := preload("res://characters/player/character_1.tscn")
const AKANAME := preload("res://characters/enemies/akaname/akaname.tscn")
const SAMISHI := preload("res://characters/enemies/samishi/samishi.tscn")
const GAKI := preload("res://characters/enemies/gaki/gaki.tscn")
const ONIBI := preload("res://characters/enemies/onibi/onibi.tscn")
const GIANT := preload("res://characters/enemies/akaname_giant/akaname_giant.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const BASIC: Array[StringName] = [&"notice_sound", &"hurt_sound", &"stun_sound", &"dash_sound"]

var _root: Node3D
var _balance: int


func before_all() -> void:
	_balance = Money.balance


func after_all() -> void:
	Money.set_balance(_balance)


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(80, 1, 80)
	body.add_child(shape)
	body.position.y = -0.5
	_root.add_child(body)
	var player: Player = PLAYER.instantiate()
	player.position = Vector3(0, 0.05, -1.4)
	_root.add_child(player)


func _spawn(scene: PackedScene) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position.y = 0.02
	enemy.aggro_range = 0.0
	_root.add_child(enemy)
	return enemy


func _attacks(scene: PackedScene) -> Array[EnemyAttack]:
	var enemy: Prowler = autofree(scene.instantiate())
	return enemy.attacks


func _heard(sound: AudioStream) -> bool:
	for speaker: AudioStreamPlayer3D in _root.find_children("*", "AudioStreamPlayer3D", true, false):
		if speaker.stream == sound and speaker.playing:
			assert_eq(speaker.bus, &"SFX")
			return true
	return false


func test_every_slot_is_filled() -> void:
	for scene: PackedScene in [AKANAME, SAMISHI, GAKI, ONIBI]:
		var enemy := _spawn(scene) as Prowler
		for slot in BASIC:
			assert_not_null(enemy.get(slot), "%s %s" % [enemy.name, slot])
		for attack in enemy.attacks:
			assert_not_null(attack.warn_sound, attack.resource_path)
			assert_not_null(attack.strike_sound, attack.resource_path)
	var giant := _spawn(GIANT)
	for slot: StringName in [&"rise_sound", &"roar_sound", &"warn_sound", &"climb_sound", &"fall_sound"]:
		assert_not_null(giant.get(slot), slot)
	for attack: GiantAttack in giant.attacks + [giant.break_attack, giant.drop_attack]:
		assert_not_null(attack.strike_sound, attack.resource_path)


func test_the_warning_comes_before_the_strike() -> void:
	for scene: PackedScene in [AKANAME, SAMISHI, GAKI]:
		for attack in _attacks(scene):
			var enemy := _spawn(scene) as Prowler
			await wait_physics_frames(3)
			enemy.aggro_range = 30.0
			enemy.use_attack(attack)
			enemy.state_machine.change_state(&"Attack")
			assert_true(_heard(attack.warn_sound), "warns: " + attack.resource_path)
			assert_false(_heard(attack.strike_sound))
			var state := enemy.state_machine.current_state
			while enemy.state_machine.current_state == state and float(state.get(&"_elapsed")) < enemy.attack_hit_start:
				await wait_physics_frames(1)
			var caught := enemy.state_machine.current_state.name == &"Feed"
			assert_true(_heard(enemy.get(&"hold_sound") if caught else attack.strike_sound), "strikes: " + attack.resource_path)
			enemy.free()


func test_a_hit_cuts_the_warning_short() -> void:
	var enemy := _spawn(AKANAME) as Prowler
	await wait_physics_frames(3)
	enemy.aggro_range = 30.0
	var whip := enemy.attacks[0]
	enemy.use_attack(whip)
	enemy.state_machine.change_state(&"Attack")
	enemy.hurtbox.take_hit(1.0, Vector3.ZERO)
	assert_false(_heard(whip.warn_sound))
	assert_true(_heard(enemy.hurt_sound))


func test_the_spear_throws_up_dust_only_on_ground() -> void:
	var mezu := _spawn(MEZU) as MezuBoss
	await wait_physics_frames(3)
	mezu.on_strike(mezu.attacks[0])
	assert_eq(_bursts(), 1)
	assert_true(_heard(mezu.spear_sound))
	mezu.global_position.y = 20.0
	mezu.on_strike(mezu.attacks[0])
	assert_eq(_bursts(), 1)


func test_only_the_smash_of_gozu_throws_up_dust() -> void:
	var gozu := _spawn(GOZU) as GozuBoss
	await wait_physics_frames(3)
	gozu.on_strike(gozu.attacks[0])
	assert_eq(_bursts(), 0)
	gozu.on_strike(gozu.attacks[1])
	assert_eq(_bursts(), 1)
	gozu.global_position.y = 20.0
	gozu.on_strike(gozu.attacks[1])
	assert_eq(_bursts(), 1)


func _bursts() -> int:
	return _root.get_children().filter(func(child: Node) -> bool: return child is GroundBurst).size()

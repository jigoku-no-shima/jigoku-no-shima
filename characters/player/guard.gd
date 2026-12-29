class_name PlayerGuard
extends Node

const REACH := 0.2
const LIFT := 0.12
const FOE_REACH := 5.0
const PUSH := 2.4
const FOE_PUSH := 0.4
const FOE_PUSH_TIME := 0.16
const STOP := 0.05
const PERFECT_STOP := 0.12
const GLINT_TIME := 0.2
const BLOCK_TINT := Color(1.0, 0.93, 0.78, 0.12)
const PERFECT_TINT := Color(1.0, 0.95, 0.8, 0.3)

@export var player: Player
@export var flash: HitFlashComponent
@export var block_look: SlashStyle
@export var perfect_look: SlashStyle
@export var arms_sound: AudioStream
@export var weapon_sound: AudioStream
@export var perfect_sound: AudioStream


func block() -> void:
	var way := _toward_foe()
	var foe := _foe()
	var spot := _contact(way)
	ImpactEffect.spawn(player.get_parent(), spot, (Vector3.UP * 0.8 - way).normalized(), block_look, 1.0)
	flash.tint(BLOCK_TINT)
	player.velocity -= way * PUSH
	player._kick_camera(-way, block_look.kick)
	player._hit_stop(STOP, foe)
	player._play_sfx(&"block", _sound())


func perfect() -> void:
	var way := _toward_foe()
	var foe := _foe()
	var spot := _contact(way)
	ImpactEffect.spawn(player.get_parent(), spot, (way + Vector3.UP * 0.4).normalized(), perfect_look, 1.0)
	ImpactEffect.pierce(player.get_parent(), spot, way, perfect_look, 1.0)
	_glint(spot)
	flash.tint(PERFECT_TINT)
	player._kick_camera(way, perfect_look.kick)
	player._hit_stop(PERFECT_STOP, foe)
	player._play_sfx(&"perfect_block", perfect_sound)
	if foe is Boss:
		_hold_still(foe)
	elif foe != null:
		_shove(foe, way)


func _toward_foe() -> Vector3:
	var way := player.hurtbox.last_hit_from - player.global_position
	way.y = 0.0
	return way.normalized() if way.length_squared() > 0.0001 else -player.armature.global_basis.z


func _foe() -> Enemy:
	var nearest: Enemy = null
	var least := FOE_REACH
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var enemy := node as Enemy
		if enemy != null and enemy.is_alive():
			var away := enemy.global_position.distance_to(player.hurtbox.last_hit_from)
			if away < least:
				least = away
				nearest = enemy
	return nearest


func _contact(way: Vector3) -> Vector3:
	var gear := player.equipment
	var held := gear.left_hand if gear.get_equipped(&"left_hand") != null else gear.weapon_grip
	return held.global_position + way * REACH + Vector3.UP * LIFT


func _sound() -> AudioStream:
	for slot: StringName in [&"left_hand", &"both_hands"]:
		var item := player.equipment.get_equipped(slot)
		if item != null:
			return item.block_sound if item.block_sound != null else weapon_sound
	return arms_sound


func _glint(spot: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = perfect_look.spark_color
	light.light_energy = 1.6
	light.omni_range = 3.0
	player.get_parent().add_child(light)
	light.global_position = spot
	var fade := light.create_tween()
	fade.tween_property(light, ^"light_energy", 0.0, GLINT_TIME)
	fade.tween_callback(light.queue_free)


func _hold_still(boss: Boss) -> void:
	if boss.anim_player == null:
		return
	boss.anim_player.process_mode = Node.PROCESS_MODE_DISABLED
	boss.create_tween().tween_callback(boss.anim_player.set_process_mode.bind(Node.PROCESS_MODE_INHERIT)).set_delay(PERFECT_STOP)


func _shove(enemy: Enemy, way: Vector3) -> void:
	if not enemy.can_step_toward(way):
		return
	var push := enemy.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	push.tween_interval(PERFECT_STOP)
	var steps := ceili(FOE_PUSH_TIME * Engine.physics_ticks_per_second)
	for i in steps:
		push.tween_callback(func() -> void: enemy.move_and_collide(way * FOE_PUSH / steps)).set_delay(1.0 / Engine.physics_ticks_per_second)

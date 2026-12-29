class_name Player
extends CharacterBody3D

signal held_item_changed(item: CarryItem)
signal equipped_changed(hand: StringName, item_id: StringName)
signal eat_refused(reason: String)
signal respawned

const DEATH_COIN_LOSS := 0.25

@onready var armature: Node3D = $Armature
@onready var spring_arm_pivot: Node3D = $SpringArmPivot
@onready var spring_arm:  SpringArm3D = $SpringArmPivot/SpringArm3D
@onready var camera: Camera3D = $SpringArmPivot/SpringArm3D/Camera3D
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var stats: StatsComponent = $StatsComponent
@onready var hitbox: HitboxComponent = $Armature/HitboxComponent
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var state_machine: StateMachine = $StateMachine
@onready var equipment: EquipmentComponent = $EquipmentComponent
@onready var slash_effect: SlashEffect = $Armature/SlashEffect
@onready var lock_on: LockOnComponent = $LockOnComponent

## Run speed is walk speed times this: 2.5 runs at 7.5 m/s (the original 2.17 ran at 6.51 m/s)
@export var run_multiplier: float = 2.5
@export var death_linger: float = 2.0
@export var respawn_point: Node3D
@export var attack_stamina_cost: float = 10.0
@export var run_stamina_per_second: float = 20.0
@export var run_min_stamina: float = 20.0
@export var attack_duration: float = 0.46
@export var attack_hit_start: float = 0.12
@export var attack_hit_end: float = 0.30
@export var combo_window: float = 0.15
@export var attack_recoil: float = 2.5
@export var block_multiplier: float = 0.5
## Share of a hit that gets through while blocking with no shield or two-handed weapon. A shield sets its own
@export var block_damage_multiplier: float = 0.6
@export var two_hand_block_damage_multiplier: float = 0.75
@export var two_hand_block_sound: AudioStream = preload("res://assets/sfx/combat/block1.wav")
## Stamina each blocked hit costs, per point of damage that gets through.
## Running out breaks the guard and staggers the player
@export var block_stamina_per_damage: float = 0.5
@export var block_stamina_per_second: float = 1.0
@export var block_min_stamina: float = 10.0
@export var block_blend_time: float = 0.12

@export_group("Knockback")
@export var hurt_duration: float = 0.3
@export var knockback_force: float = 2.0
@export var knockback_friction: float = 10.0
@export var knockback_lift: float = 0.5

@export_group("Death")
@export var death_pop_delay: float = 0.1
@export var death_sound: AudioStream = preload("res://assets/sfx/player-death.mp3")
@export var death_sound_volume_db: float = 0.0

@export_group("Hurt")
@export var hurt_sound: AudioStream = preload("res://assets/sfx/player-hurt.mp3")
@export var hurt_sound_volume_db: float = 0.0

@export_group("Action Sounds")
@export var equip_sound: AudioStream
@export var eat_sound: AudioStream
@export var grab_sound: AudioStream
@export var jump_sound: AudioStream
@export var land_sound: AudioStream
@export var land_min_air_time: float = 0.25

@export_group("Footsteps")
@export var step_dirt_sound: AudioStream
@export var step_stone_sound: AudioStream
@export var step_volume_db: float = -6.0
@export var step_pitch_jitter: float = 0.07
@export var walk_step_distance: float = 1.35
@export var run_step_distance: float = 3.4

const LERP_VAL := 0.15
const MOUSE_SENSITIVITY := 0.005
const PITCH_LIMIT := PI/4
const CAMERA_RADIUS := 0.2
const CAMERA_EASE := 6.0
const CAMERA_IGNORE := &"camera_ignore"
const STICK_LOOK_SPEED := 3.0
const STICK_DEADZONE := 0.2
const EAT_COOLDOWN := 3.0
const STEP_STATES: Array[StringName] = [&"Walk", &"Run", &"Block"]
const STONE_TEXTURE_IDS: Array[int] = [1, 4, 6]
const TELEPORT_DISTANCE := 1.0
const FLOOR_REACH := 0.3

var _spawn_position: Vector3
var _spawn_facing: Vector3
# Last shrine prayed at. Respawns go here once set
var _checkpoint: Vector3
var _has_checkpoint: bool = false
var _prayed: Array[StringName] = []
var is_talking: bool = false
var held_item: CarryItem = null
var _hold_point: Node3D
var is_blocking: bool = false
var _block_tween: Tween
var _death_audio: AudioStreamPlayer
var _hurt_audio: AudioStreamPlayer
var _block_audio: AudioStreamPlayer
var _block_started_msec: int = 0
var _arm_length: float = 0.0
var _shoulder: float = 0.0
var _camera_query: PhysicsShapeQueryParameters3D
var _look_stick: Vector2 = Vector2.ZERO
var _next_eat_msec: int = 0
var _attack_anim: StringName = &"attack"
var _draw_time: float = 0.0
var _base_attack: Array[float] = []
var _hold_tween: Tween
var run_toggled: bool = false
var last_coin_loss: int = 0
var _sfx: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_spot: Vector3
var _air_time: float = -INF
var _walked: float = 0.0

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_spawn_position = global_position
	_last_spot = global_position
	_spawn_facing = Vector3(armature.rotation.y, spring_arm_pivot.rotation.y, spring_arm.rotation.x)
	_base_attack = [attack_duration, attack_hit_start, attack_hit_end]
	_arm_length = spring_arm.spring_length
	_shoulder = camera.h_offset
	camera.fov = Settings.get_fov()
	Settings.fov_changed.connect(camera.set_fov)
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_RADIUS
	_camera_query = PhysicsShapeQueryParameters3D.new()
	_camera_query.shape = ball
	_camera_query.collision_mask = spring_arm.collision_mask
	hurtbox.hit_received.connect(_on_hit_received)
	hitbox.hit_landed.connect(_on_hit_landed)
	hurtbox.parried.connect(_on_parried)
	stats.died.connect(_on_died)
	_hold_point = get_node_or_null(^"Armature/HoldPoint")
	if _hold_point == null:
		_hold_point = Marker3D.new()
		_hold_point.name = "HoldPoint"
		_hold_point.position = Vector3(0.0, 0.55, -0.5)
		armature.add_child(_hold_point)
	equipment.equipment_changed.connect(_on_equipment_changed)
	# Never rename: id is key in every save file
	Save.register("player", self)
	
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		_read_look_stick(event as InputEventJoypadMotion)

	if is_talking:
		return

	if event.is_action_pressed("run") and not Settings.get_hold_run():
		run_toggled = not run_toggled

	if event is InputEventMouseMotion and not lock_on.is_locked():
		var speed := MOUSE_SENSITIVITY * Settings.get_look_speed("mouse")
		_turn_camera(-event.screen_relative.x * speed, -event.screen_relative.y * speed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_look_stick = Vector2.ZERO

func _process(delta: float) -> void:
	if is_talking or lock_on.is_locked():
		return
	var push := _look_stick.length()
	if push < STICK_DEADZONE:
		return
	var turn := _look_stick / push * inverse_lerp(STICK_DEADZONE, 1.0, minf(push, 1.0)) * STICK_LOOK_SPEED * Settings.get_look_speed("stick") * delta
	_turn_camera(-turn.x, -turn.y)

func _read_look_stick(event: InputEventJoypadMotion) -> void:
	if event.axis == JOY_AXIS_RIGHT_X:
		_look_stick.x = event.axis_value
	elif event.axis == JOY_AXIS_RIGHT_Y:
		_look_stick.y = event.axis_value

func _turn_camera(yaw: float, pitch: float) -> void:
	spring_arm_pivot.rotate_y(yaw)
	spring_arm.rotate_x(-pitch if Settings.get_invert_y() else pitch)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x, -PITCH_LIMIT, PITCH_LIMIT)

func _physics_process(delta: float) -> void:
	_fit_camera(delta)
	_track_feet(delta)

func _fit_camera(delta: float) -> void:
	_ignore_enemies()
	var origin := spring_arm.global_position
	var back := spring_arm.global_basis.z
	var reach := _arm_length * _free_part(origin, back * _arm_length)
	spring_arm.spring_length = _ease_camera(spring_arm.spring_length, reach, delta)
	var eye := origin + back * spring_arm.spring_length
	var side := _shoulder * _free_part(eye, spring_arm.global_basis.x * _shoulder)
	camera.h_offset = _ease_camera(camera.h_offset, side, delta)

func _ignore_enemies() -> void:
	var ignore: Array[RID] = [get_rid()]
	spring_arm.clear_excluded_objects()
	for group: StringName in [LockOnComponent.GROUP, CAMERA_IGNORE]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as CollisionObject3D
			if body != null:
				ignore.append(body.get_rid())
				spring_arm.add_excluded_object(body.get_rid())
	_camera_query.exclude = ignore

func _ease_camera(current: float, target: float, delta: float) -> float:
	if absf(target) < absf(current):
		return target
	return lerpf(current, target, 1.0 - exp(-CAMERA_EASE * delta))

func _free_part(from: Vector3, motion: Vector3) -> float:
	_camera_query.transform = Transform3D(Basis.IDENTITY, from)
	_camera_query.motion = motion
	return get_world_3d().direct_space_state.cast_motion(_camera_query)[0]

func is_alive() -> bool:
	return stats.current_health > 0.0

func enter_dialogue() -> void:
	is_talking = true
	if is_alive():
		state_machine.change_state(&"Talk")

func exit_dialogue() -> void:
	is_talking = false
	camera.current = true
	if is_alive():
		state_machine.change_state(&"Idle")

## Called by the hotbar with an item id
## Pressing an already equipped item unequips
func equip(id: StringName) -> void:
	var item := Items.get_item(id) as EquipmentData
	if item == null:
		return
	if equipment.is_equipped(item):
		equipment.unequip(item.slot)
	else:
		equipment.equip(item)
		_play_sfx(&"equip", equip_sound)

## Put away whatever the hands hold, leaving worn gear like hats and armor on
func free_hands() -> void:
	for slot: StringName in [&"right_hand", &"left_hand", &"both_hands"]:
		equipment.unequip(slot)

## Take off everything, worn gear included
func unequip() -> void:
	equipment.unequip_all()

## Take one item out of its hand. Nothing if not in hand
func unequip_item(id: StringName) -> void:
	var item := Items.get_item(id) as EquipmentData
	if equipment.is_equipped(item):
		equipment.unequip(item.slot)

func holds_food() -> bool:
	return equipment.get_equipped(&"right_hand") is FoodData

func eat_held() -> void:
	var food := equipment.get_equipped(&"right_hand") as FoodData
	if food == null or Time.get_ticks_msec() < _next_eat_msec:
		return
	if eat(food.id):
		_next_eat_msec = Time.get_ticks_msec() + int(EAT_COOLDOWN * 1000.0)
		play_consume()
		_play_sfx(&"eat", eat_sound)

func eat(id: StringName) -> bool:
	var food := Items.get_item(id) as FoodData
	if food == null or stats.current_health <= 0.0:
		return false
	if stats.current_health >= stats.get_stat(StatNames.MAX_HEALTH):
		eat_refused.emit("Health is full")
		return false
	if not Inventory.remove(id, 1):
		return false
	stats.heal(food.heal)
	return true

func _on_equipment_changed(slot: StringName, item: EquipmentData) -> void:
	equipped_changed.emit(slot, item.id if item != null else &"")
	_apply_weapon_profile()

## List everything equipped, position, facing, health, stamina for Save
func save_state() -> Dictionary:
	var ids: Array[String] = []
	for item in equipment.equipped_items():
		ids.append(String(item.id))
	var spot := global_position
	var health := stats.current_health
	var stamina := stats.current_stamina
	if health <= 0.0:
		spot = respawn_position()
		health = stats.get_stat(StatNames.MAX_HEALTH)
		stamina = stats.get_stat(StatNames.MAX_STAMINA)
	var checkpoint: Variant = null
	if _has_checkpoint:
		checkpoint = [_checkpoint.x, _checkpoint.y, _checkpoint.z]
	return {
		"equipped": ids,
		"position": [spot.x, spot.y, spot.z],
		"facing": [armature.rotation.y, spring_arm_pivot.rotation.y, spring_arm.rotation.x],
		"health": health,
		"stamina": stamina,
		"checkpoint": checkpoint,
		"shrines": _prayed.map(func(id: StringName) -> String: return String(id)),
	}

## Re-equip saved items still in bag, then restore position, facing, and bars
func load_state(data: Dictionary) -> void:
	equipment.unequip_all()
	var checkpoint = data.get("checkpoint")
	_has_checkpoint = checkpoint is Array and checkpoint.size() == 3 and checkpoint.all(_is_number)
	_checkpoint = _saved_vector(data, "checkpoint", Vector3.ZERO) if _has_checkpoint else Vector3.ZERO
	_prayed.clear()
	var shrines: Variant = data.get("shrines", [])
	if shrines is Array:
		for shrine_id in shrines:
			_prayed.append(StringName(str(shrine_id)))
	for saved in data.get("equipped", []):
		var id := StringName(str(saved))
		# Inventory registers first, so inventory is loaded by now
		if not Items.exists(id) or Inventory.count(id) == 0:
			push_error("Player: saved item %s is not in the bag, left unequipped" % id)
			continue
		equipment.equip(Items.get_item(id) as EquipmentData)
	velocity = Vector3.ZERO
	global_position = _saved_vector(data, "position", _spawn_position)
	var facing := _saved_vector(data, "facing", _spawn_facing)
	armature.rotation.y = facing.x
	spring_arm_pivot.rotation.y = facing.y
	spring_arm.rotation.x = clampf(facing.z, -PITCH_LIMIT, PITCH_LIMIT)
	# After equip, so an item's max health bonus raises the cap
	var max_health := stats.get_stat(StatNames.MAX_HEALTH)
	var health := _saved_number(data, "health", max_health)
	# At 0 the player would never die or respawn
	if health <= 0.0:
		health = max_health
	stats.set_current(health, _saved_number(data, "stamina", stats.get_stat(StatNames.MAX_STAMINA)))

## Read three saved numbers. Fallback if missing or bad
func _saved_vector(data: Dictionary, key: String, fallback: Vector3) -> Vector3:
	if not data.has(key):
		return fallback
	var saved = data[key]
	if not (saved is Array and saved.size() == 3 and saved.all(_is_number)):
		push_error("Player: saved %s is not three numbers, using default" % key)
		return fallback
	return Vector3(saved[0], saved[1], saved[2])

## Read one saved number. Fallback if missing or bad
func _saved_number(data: Dictionary, key: String, fallback: float) -> float:
	if not data.has(key):
		return fallback
	if not _is_number(data[key]):
		push_error("Player: saved %s is not a number, using default" % key)
		return fallback
	return float(data[key])

func _is_number(value: Variant) -> bool:
	return value is float or value is int

func is_holding() -> bool:
	return held_item != null and is_instance_valid(held_item)

func pick_up(item: CarryItem) -> bool:
	if is_holding() or item == null or item.is_held:
		return false
	free_hands()
	held_item = item
	item.pick_up(self, _hold_point)
	held_item_changed.emit(held_item)
	_play_sfx(&"grab", grab_sound)
	Missions.picked_up(item.item_id)
	return true

func drop_held_item() -> void:
	if not is_holding():
		held_item = null
		return
	var item := held_item
	held_item = null
	item.drop(get_parent(), Vector3(velocity.x, 0.0, velocity.z))
	held_item_changed.emit(null)

func give_held_item_to(npc: NPC) -> bool:
	if not is_holding() or not npc.can_receive_item(held_item):
		return false
	var item := held_item
	held_item = null
	held_item_changed.emit(null)
	npc.receive_item(self, item)
	return true

func get_move_direction() -> Vector3:
	var input_dir := Input.get_vector("left", "right", "forward", "back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	return direction.rotated(Vector3.UP, spring_arm_pivot.rotation.y)

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

func walk_speed() -> float:
	return stats.get_stat(StatNames.MOVE_SPEED)

func run_speed() -> float:
	return walk_speed() * run_multiplier

func block_speed() -> float:
	return walk_speed() * block_multiplier

func jump_velocity() -> float:
	return stats.get_stat(StatNames.JUMP_VELOCITY)

func wants_run() -> bool:
	return Input.is_action_pressed(&"run") if Settings.get_hold_run() else run_toggled

func stop_running() -> void:
	run_toggled = false
	
func apply_movement(direction: Vector3, move_speed: float) -> void:
	if direction:
		velocity.x = lerp(velocity.x, direction.x * move_speed, LERP_VAL)
		velocity.z = lerp(velocity.z, direction.z * move_speed, LERP_VAL)
	else:
		velocity.x = lerp(velocity.x, 0.0, LERP_VAL)
		velocity.z = lerp(velocity.z, 0.0, LERP_VAL)
	if lock_on.is_locked():
		armature.rotation.y = lerp_angle(armature.rotation.y, yaw_toward(lock_on.get_aim_point()), LERP_VAL)
	elif direction:
		armature.rotation.y = lerp_angle(armature.rotation.y, yaw_toward(global_position + velocity), LERP_VAL)

func yaw_toward(point: Vector3) -> float:
	var local := global_transform.affine_inverse() * point
	return atan2(-local.x, -local.z)

func update_run_blend() -> void:
	anim_tree.set("parameters/BlendSpace1D/blend_position", velocity.length() / run_speed())

func play_attack() -> void:
	_set_clip(&"AttackClip", _attack_anim)
	anim_tree.set("parameters/Attack/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func play_consume() -> void:
	anim_tree.set("parameters/Consume/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func draw_time() -> float:
	return _draw_time

func _apply_weapon_profile() -> void:
	var weapon: EquipmentData = equipment.get_equipped(&"both_hands")
	if weapon == null:
		weapon = equipment.get_equipped(&"right_hand")
	if weapon != null and weapon.attack_anim != &"":
		_attack_anim = weapon.attack_anim
		attack_duration = weapon.attack_duration if weapon.attack_duration > 0.0 else _base_attack[0]
		attack_hit_start = weapon.attack_hit_start if weapon.attack_hit_start > 0.0 else _base_attack[1]
		attack_hit_end = weapon.attack_hit_end if weapon.attack_hit_end > 0.0 else _base_attack[2]
		_draw_time = weapon.draw_time
		slash_effect.roll = weapon.slash_roll
	else:
		_attack_anim = &"attack"
		attack_duration = _base_attack[0]
		attack_hit_start = _base_attack[1]
		attack_hit_end = _base_attack[2]
		_draw_time = 0.0
		slash_effect.roll = 0.0
	slash_effect.weapon_swing_sound = weapon.swing_sound if weapon != null else null
	slash_effect.weapon_hit_sound = weapon.hit_sound if weapon != null else null
	var hold: StringName = weapon.hold_anim if weapon != null else &""
	if hold != &"":
		_set_clip(&"HoldClip", hold)
	if _hold_tween != null:
		_hold_tween.kill()
	_hold_tween = create_tween()
	_hold_tween.tween_property(anim_tree, "parameters/Hold/blend_amount", 1.0 if hold != &"" else 0.0, block_blend_time)

func _set_clip(node_name: StringName, clip: StringName) -> void:
	var tree := anim_tree.tree_root as AnimationNodeBlendTree
	var node := tree.get_node(node_name) as AnimationNodeAnimation
	if node != null and node.animation != clip:
		node.animation = clip

func can_block() -> bool:
	return not is_holding() and stats.current_stamina >= block_min_stamina

func set_blocking(on: bool)-> void:
	is_blocking = on
	if on:
		_block_started_msec = Time.get_ticks_msec()
	hurtbox.parry_active = is_parry_open()
	hurtbox.damage_multiplier = guard_damage_share() if on else 1.0
	if _block_tween != null:
		_block_tween.kill()
	_block_tween = create_tween()
	_block_tween.tween_property(anim_tree, "parameters/Block/blend_amount", 1.0 if on else 0.0, block_blend_time)

## Share of a hit that gets through the guard: the shield's own, two_hand_block_damage_multiplier
## with a two-handed weapon, or block_damage_multiplier otherwise
func guard_damage_share() -> float:
	var item: EquipmentData = equipment.get_equipped(&"left_hand")
	if item != null and item.block_damage_multiplier >= 0.0:
		return item.block_damage_multiplier
	if equipment.get_equipped(&"both_hands") != null:
		return two_hand_block_damage_multiplier
	return block_damage_multiplier

func parry_window() -> float:
	var item: EquipmentData = equipment.get_equipped(&"left_hand")
	return item.parry_window if item != null else 0.0
	
func is_parry_open() -> bool:
	if not is_blocking:
		return false
	var held: float = (Time.get_ticks_msec() - _block_started_msec) / 1000.0
	return held < parry_window()
	
func _on_parried(_source_position: Vector3) -> void:
	play_block_sound()

func play_hurt() -> void:
	anim_tree.set("parameters/Hurt/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func respawn() -> void:
	velocity = Vector3.ZERO
	global_position = respawn_position()
	stats.heal(stats.get_stat(StatNames.MAX_HEALTH))
	stats.restore_stamina(stats.get_stat(StatNames.MAX_STAMINA))
	respawned.emit()

## Respawn here after dying, like a shrine the player prayed at
func set_checkpoint(spot: Vector3) -> void:
	_checkpoint = spot
	_has_checkpoint = true

func pray_at(shrine_id: StringName, spot: Vector3) -> void:
	set_checkpoint(spot)
	if not has_prayed_at(shrine_id):
		_prayed.append(shrine_id)

func has_prayed_at(shrine_id: StringName) -> bool:
	return shrine_id in _prayed

func has_checkpoint() -> bool:
	return _has_checkpoint

## Where the player comes back: the last shrine prayed at, or the start of the game if none
func respawn_position() -> Vector3:
	if _has_checkpoint:
		return _checkpoint
	return respawn_point.global_position if respawn_point != null else _spawn_position

func _on_hit_received(damage: float) -> void:
	var alive := stats.current_health > 0.0
	if alive and not is_talking and is_blocking and not _guard_breaks(damage):
		if not play_block_sound():
			play_hurt_sound()
		return
	if alive:
		play_hurt_sound()
	if not alive or is_talking:
		return
	play_hurt()
	if state_machine.current_state.name == &"Hurt":
		state_machine.current_state.enter(null)
	else:
		state_machine.change_state(&"Hurt")

## A blocked hit costs stamina. Heavy unblockable hits, or running out of stamina, break the guard
func _guard_breaks(damage: float) -> bool:
	if hurtbox.last_hit_unblockable:
		return true
	return not stats.try_spend_stamina(damage * block_stamina_per_damage)

func _on_hit_landed(direction: Vector3, killed: bool) -> void:
	velocity.x -= direction.x * attack_recoil
	velocity.z -= direction.z * attack_recoil
	if is_armed():
		slash_effect.play_hit(killed)
	else:
		slash_effect.play_punch_hit(killed)

## Stamina one swing costs: the weapon's own cost when it has one, else attack_stamina_cost
func swing_stamina_cost() -> float:
	for item in equipment.equipped_items():
		if item != null and item.category == ItemData.Category.WEAPON and item.attack_stamina_cost >= 0.0:
			return item.attack_stamina_cost
	return attack_stamina_cost

func is_armed() -> bool:
	for item in equipment.equipped_items():
		if item.category == ItemData.Category.WEAPON:
			return true
	return false

func _on_died() -> void:
	last_coin_loss = floori(Money.balance * DEATH_COIN_LOSS)
	Money.spend(last_coin_loss)
	drop_held_item()
	play_death_sound()
	state_machine.change_state(&"Dead")

func play_death_sound() -> void:
	if death_sound == null:
		return
	if _death_audio == null:
		_death_audio = AudioStreamPlayer.new()
		_death_audio.bus = &"SFX"
		add_child(_death_audio)
	_death_audio.stream = death_sound
	_death_audio.volume_db = death_sound_volume_db
	_death_audio.play()

## Plays the held shield's block_sound, or two_hand_block_sound with a two-handed weapon.
## False when there is neither
func play_block_sound() -> bool:
	var item: EquipmentData = equipment.get_equipped(&"left_hand")
	var sound: AudioStream = item.block_sound if item != null else null
	if item == null and equipment.get_equipped(&"both_hands") != null:
		sound = two_hand_block_sound
	if sound == null:
		return false
	if _block_audio == null:
		_block_audio = AudioStreamPlayer.new()
		_block_audio.bus = &"SFX"
		add_child(_block_audio)
	_block_audio.stream = sound
	_block_audio.play()
	return true

func play_hurt_sound() -> void:
	if hurt_sound == null:
		return
	if _hurt_audio == null:
		_hurt_audio = AudioStreamPlayer.new()
		_hurt_audio.bus = &"SFX"
		add_child(_hurt_audio)
	_hurt_audio.stream = hurt_sound
	_hurt_audio.volume_db = hurt_sound_volume_db
	_hurt_audio.play()

func play_jump_sound() -> void:
	_play_sfx(&"jump", jump_sound)

func _play_sfx(slot: StringName, sound: AudioStream, volume_db: float = 0.0, pitch_jitter: float = 0.0) -> void:
	if sound == null:
		return
	if not _sfx.has(slot):
		var added := AudioStreamPlayer.new()
		added.bus = &"SFX"
		added.process_mode = Node.PROCESS_MODE_ALWAYS
		added.max_polyphony = 2
		add_child(added)
		_sfx[slot] = added
	var audio := _sfx[slot]
	if audio.stream != sound:
		audio.stream = sound
	audio.volume_db = volume_db
	audio.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	audio.play()

func _track_feet(delta: float) -> void:
	var moved := global_position.distance_to(_last_spot)
	_last_spot = global_position
	if moved > TELEPORT_DISTANCE:
		_air_time = -INF
		return
	if not is_on_floor():
		_air_time += delta
		return
	if _air_time >= land_min_air_time and is_alive():
		_play_sfx(&"land", land_sound)
		_walked = 0.0
	_air_time = 0.0
	var state := state_machine.current_state.name
	var stride := run_step_distance if state == &"Run" else walk_step_distance
	if state not in STEP_STATES:
		_walked = stride * 0.5
		return
	_walked += moved
	if _walked >= stride:
		_walked = fmod(_walked, stride)
		_play_step()

func _play_step() -> void:
	if step_dirt_sound == null and step_stone_sound == null:
		return
	_play_sfx(&"step", step_stone_sound if _is_on_stone() else step_dirt_sound, step_volume_db, step_pitch_jitter)

func _is_on_stone() -> bool:
	var ground := move_and_collide(Vector3.DOWN * FLOOR_REACH, true)
	if ground == null:
		return false
	var floor_body := ground.get_collider()
	if not floor_body.is_class("Terrain3D"):
		return true
	return _is_stone_texture(floor_body.get(&"data").get_texture_id(global_position))

func _is_stone_texture(ids: Vector3) -> bool:
	return not is_nan(ids.x) and int(ids.y if ids.z > 0.5 else ids.x) in STONE_TEXTURE_IDS

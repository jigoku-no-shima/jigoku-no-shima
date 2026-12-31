class_name Player
extends CharacterBody3D

signal held_item_changed(item: CarryItem)
signal equipped_changed(hand: StringName, item_id: StringName)
signal eat_refused(reason: String)
signal tonic_waits
signal tonic_refused
signal respawned
signal offerings_loaded

const LAND_CHECK_TICKS := 3
const BURIED_FROM := 0.1
const BURIED_REACH := 200.0
const DEATH_COIN_LOSS := 0.25
const OFFERING_HEALTH := 2.0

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
@onready var moves: PlayerMoves = $Moves
@onready var guard: PlayerGuard = $Guard
@onready var bump: PlayerBump = $Armature/Skeleton3D/Bump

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
@export var chain_grace: float = 0.35
@export var attack_recoil: float = 2.5
@export var block_multiplier: float = 0.5
## Share of a hit that gets through while blocking with no shield or two-handed weapon. A shield sets its own
@export var block_damage_multiplier: float = 0.6
@export var two_hand_block_damage_multiplier: float = 0.75
## Stamina each blocked hit costs, per point of damage that gets through.
## Running out breaks the guard and staggers the player
@export var block_stamina_per_damage: float = 0.5
@export var block_stamina_per_second: float = 1.0
@export var block_min_stamina: float = 10.0
@export var block_blend_time: float = 0.12

@export var smooth_camera: bool = true:
	set = set_smooth_camera

@export_group("Quick Combat")
@export var quick_combat: bool = true
@export var early_press_time: float = 0.25
@export var block_tap_time: float = 0.2
@export var dodge_distance: float = 1.9
@export var dodge_time: float = 0.26
@export var dodge_stamina_cost: float = 12.0

@export_group("Knockback")
@export var hurt_duration: float = 0.3
@export var knockback_force: float = 2.0
@export var knockback_friction: float = 10.0
@export var knockback_lift: float = 0.5

@export_group("Death")
@export var death_pop_delay: float = 1.2
@export var death_sound: AudioStream = preload("res://assets/sfx/player/death.wav")
@export var death_sound_volume_db: float = 0.0

@export_group("Hurt")
@export var hurt_sound: AudioStream = preload("res://assets/sfx/player/hurt.wav")
@export var hurt_sound_volume_db: float = 0.0

@export_group("Action Sounds")
@export var equip_sound: AudioStream
@export var eat_sound: AudioStream
@export var drink_sound: AudioStream
@export var grab_sound: AudioStream
@export var jump_sound: AudioStream
@export var dodge_sound: AudioStream
@export var fall_sound: AudioStream
@export var land_min_air_time: float = 0.25

@export_group("Landings")
@export var land_dirt_sound: AudioStream
@export var land_stone_sound: AudioStream
@export var land_wood_sound: AudioStream
@export var land_grass_sound: AudioStream
@export var land_sand_sound: AudioStream
@export var land_forest_sound: AudioStream
@export var land_dry_grass_sound: AudioStream
@export var land_heavy_sound: AudioStream

@export_group("Footsteps")
@export var step_dirt_sound: AudioStream
@export var step_stone_sound: AudioStream
@export var step_wood_sound: AudioStream
@export var step_water_sound: AudioStream
@export var step_grass_sound: AudioStream
@export var step_sand_sound: AudioStream
@export var step_forest_sound: AudioStream
@export var step_dry_grass_sound: AudioStream
@export var step_ash_sound: AudioStream
@export var land_ash_sound: AudioStream
@export var step_volume_db: float = -6.0
@export var step_pitch_jitter: float = 0.07
@export var walk_step_distance: float = 0.8
@export var run_step_distance: float = 1.75

const LERP_VAL := 0.15
const EARLY_ACTIONS: Array[StringName] = [&"attack", &"dodge", &"block"]
const MOUSE_SENSITIVITY := 0.005
const PITCH_LIMIT := PI/4
const LOOK_UP_LIMIT := deg_to_rad(60.0)
const CAMERA_RIG := preload("res://characters/player/camera_rig.gd")
const CAMERA_RADIUS := 0.2
const CAMERA_EASE := 6.0
const CAMERA_IGNORE := &"camera_ignore"
const STICK_LOOK_SPEED := 3.0
const STICK_DEADZONE := 0.2
const EAT_COOLDOWN := 3.0
const WOOD_FLOOR := &"wood_floor"
const DIRT_FLOOR := &"dirt_floor"
const ASH_FLOOR := &"ash_floor"
const TILE_FLOOR := &"tile_floor"
const TEXTURE_GROUNDS: Array[StringName] = [&"grass", &"stone", &"dirt", &"forest", &"stone", &"dry_grass", &"stone", &"sand"]
const TEXTURE_SHARPNESS := 34.0
const TEXTURE_HEIGHT := 0.47
const CAVE_BUS := &"Cave"
const TELEPORT_DISTANCE := 1.0
const FLOOR_REACH := 0.3
## Falling speeds of the softest and the hardest landing, and where the body starts to thump
const LAND_SPEEDS := Vector2(2.5, 11.0)
const LAND_VOLUMES := Vector2(-8.0, 2.0)
const LAND_PITCHES := Vector2(1.08, 0.88)
const HEAVY_FROM := 6.5
const FISTS := preload("res://characters/player/fists.tres")
const ATTACK_BLEND_IN := 0.06
const ATTACK_BLEND_OUT := 0.14
const CHAIN_BLEND := 0.08
const CHEST_HEIGHT := 0.55
const HeldThing := preload("res://characters/player/held_thing.gd")
const CarryPose := preload("res://characters/player/carry_pose.gd")
const CarryAct := preload("res://characters/player/carry_act.gd")
const WornSeal := preload("res://characters/player/worn_seal.gd")
const SLAM_REACH := 0.35
const SLAM_SIZE := 0.95
const SLAM_DUST := 0.65
const BrokenGround := preload("res://systems/combat/broken_ground.gd")
const ARM_TRACKS: Array[NodePath] = [^"Armature/Skeleton3D:upperarm.l", ^"Armature/Skeleton3D:lowerarm.l", ^"Armature/Skeleton3D:upperarm.r", ^"Armature/Skeleton3D:lowerarm.r"]
const WEAPON_GRIPS: Array[NodePath] = [^"Armature/Skeleton3D/lowerarm_r/WeaponGrip", ^"Armature/Skeleton3D/lowerarm_l/WeaponGripL"]
const GUARD_ARMS: Array[NodePath] = [^"Armature/Skeleton3D:upperarm.r", ^"Armature/Skeleton3D:lowerarm.r", ^"Armature/Skeleton3D/lowerarm_r/WeaponGrip", ^"Armature/Skeleton3D/lowerarm_l/WeaponGripL"]

var _spawn_position: Vector3
var _spawn_facing: Vector3
# Last shrine prayed at. Respawns go here once set
var _checkpoint: Vector3
var _has_checkpoint: bool = false
var _prayed: Array[StringName] = []
var _offerings: Dictionary[StringName, StatModifier] = {}
var is_talking: bool = false
var free_look: bool = false
var held_item: CarryItem = null
var carry_pose: CarryPose
var _hold_point: Node3D
var is_blocking: bool = false
var _block_tween: Tween
var _death_audio: AudioStreamPlayer
var _hurt_audio: AudioStreamPlayer
var _block_started_msec: int = 0
var _arm_length: float = 0.0
var _shoulder: float = 0.0
var _camera_query: PhysicsShapeQueryParameters3D
var _camera_rig: CAMERA_RIG
var _look_stick: Vector2 = Vector2.ZERO
var _next_eat_msec: int = 0
var attack_step: AttackStep
var bounce_push := Vector3.ZERO
var bounce_from := 0.0
var hides_slash := false
var _combo: Array[AttackStep] = []
var _step_index: int = 0
var _profile_waits := false
var _attack_side: StringName = &"A"
var _attack_tween: Tween
var _stop_tween: Tween
var _kick_tween: Tween
var _camera_rest: Basis
var _base_attack: Array[float] = []
var _hold_tween: Tween
var _offered: StringName = &""
var run_toggled: bool = false
var last_coin_loss: int = 0
var _early: StringName = &""
var _early_until: int = 0
var _pulled: Dictionary[StringName, bool] = {}
var _sfx: Dictionary[StringName, AudioStreamPlayer] = {}
var _last_spot: Vector3
var _air_time: float = -INF
var _fall_speed: float = 0.0
var _land_check := 0

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_spawn_position = global_position
	_last_spot = global_position
	_spawn_facing = Vector3(armature.rotation.y, spring_arm_pivot.rotation.y, spring_arm.rotation.x)
	_base_attack = [attack_duration, attack_hit_start, attack_hit_end]
	_arm_length = spring_arm.spring_length
	_shoulder = camera.h_offset
	_camera_rest = camera.basis
	camera.fov = Settings.get_fov()
	Settings.fov_changed.connect(camera.set_fov)
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_RADIUS
	_camera_query = PhysicsShapeQueryParameters3D.new()
	_camera_query.shape = ball
	_camera_query.collision_mask = spring_arm.collision_mask
	_camera_rig = CAMERA_RIG.new(self)
	if smooth_camera:
		_camera_rig.start()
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
	$Armature/Skeleton3D.add_child(WornSeal.new())
	equipment.equipment_changed.connect(_on_equipment_changed)
	held_item_changed.connect(_raise_shield.unbind(1))
	_order_reset_tracks()
	_apply_weapon_profile()
	# Never rename: id is key in every save file
	Save.register("player", self)
	
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		for action in EARLY_ACTIONS:
			if event.is_action(action):
				_pulled[action] = event.is_action_pressed(action)
		_read_look_stick(event as InputEventJoypadMotion)

	if is_talking and not (free_look and event is InputEventMouseMotion):
		return

	if event.is_action_pressed("run") and not Settings.get_hold_run():
		run_toggled = not run_toggled

	if event is InputEventMouseMotion and not lock_on.is_locked():
		var speed := MOUSE_SENSITIVITY * Settings.get_look_speed("mouse")
		_turn_camera(-event.screen_relative.x * speed, -event.screen_relative.y * speed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_look_stick = Vector2.ZERO
		_pulled.clear()
		if _camera_rig != null:
			_camera_rig.show_body()

func _process(delta: float) -> void:
	_look_with_stick(delta)
	if smooth_camera:
		_camera_rig.follow(delta)

func _look_with_stick(delta: float) -> void:
	if (is_talking and not free_look) or lock_on.is_locked():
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
	spring_arm.rotation.x = clampf(spring_arm.rotation.x, -PITCH_LIMIT, look_up_limit())

func look_up_limit() -> float:
	return LOOK_UP_LIMIT if smooth_camera else PITCH_LIMIT

func set_smooth_camera(on: bool) -> void:
	if on == smooth_camera:
		return
	smooth_camera = on
	if _camera_rig == null:
		return
	if on:
		_camera_rig.start()
	else:
		_camera_rig.stop()
		_turn_camera(0.0, 0.0)

func smooth_camera_now() -> void:
	if smooth_camera:
		_camera_rig.smooth_now()

func settle_camera() -> void:
	if smooth_camera:
		_camera_rig.settle()

func _physics_process(delta: float) -> void:
	if _land_check > 0:
		_land_check -= 1
		if _land_check == 0:
			_rise_from_ground()
	if smooth_camera:
		_camera_rig.tick(delta)
	else:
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
	if _offered != &"":
		_hold_out(_offered)

## Holds this item out as soon as the talk begins
func offer(item_id: StringName) -> void:
	_offered = item_id

func _hold_out(item_id: StringName) -> void:
	_offered = &""
	var act := HandAct.quick(self, &"give", global_position, 0.0, true)
	act.hold(HeldThing.make(item_id), Vector3.INF, true)
	act.at(&"give", func() -> void: act.let_go_of_thing().queue_free())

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
		unequip_item(id)
	elif not Inventory.is_gear(item) or Inventory.wear(id):
		equipment.equip(item)
		_play_sfx(&"equip", equip_sound)
		_raise_shield()

func _raise_shield() -> void:
	var shield := Inventory.gear(&"left_hand")
	if shield != &"" and not is_holding() and equipment.get_equipped(&"both_hands") == null and equipment.get_equipped(&"left_hand") == null:
		equipment.equip(Items.get_item(shield) as EquipmentData)

## Put away whatever the hands hold, leaving worn gear like hats and armor on
func free_hands() -> void:
	for slot: StringName in [&"right_hand", &"left_hand", &"both_hands"]:
		equipment.unequip(slot)

## Take everything off his body. Worn gear keeps its places in Inventory
func unequip() -> void:
	equipment.unequip_all()

## Take one item out of its hand, or worn gear back into the bag. Stays on if the bag is full
func unequip_item(id: StringName) -> void:
	var item := Items.get_item(id) as EquipmentData
	if item == null or Inventory.is_worn(id) and not Inventory.take_off(item.slot):
		return
	if equipment.is_equipped(item):
		equipment.unequip(item.slot)
	_raise_shield()

func holds_food() -> bool:
	return equipment.get_equipped(&"right_hand") is FoodData

func eat_held() -> void:
	var food := equipment.get_equipped(&"right_hand") as FoodData
	if food is TonicData:
		(state_machine.get_node(^"Drink") as DrinkState).try_drink(food)
		return
	if food == null or Time.get_ticks_msec() < _next_eat_msec:
		return
	if eat(food.id):
		_next_eat_msec = Time.get_ticks_msec() + int(EAT_COOLDOWN * 1000.0)
		play_consume()
		_play_sfx(&"eat", eat_sound)

func tonic_wait(id: StringName) -> Vector2:
	var potion := Items.get_item(id) as TonicData
	if potion == null:
		return Vector2.ZERO
	var drink := state_machine.get_node(^"Drink") as DrinkState
	return Vector2(drink.time_left(potion), drink.part_left(potion))

func eat(id: StringName) -> bool:
	var food := Items.get_item(id) as FoodData
	if food == null or stats.current_health <= 0.0:
		return false
	if stats.current_health >= stats.get_stat(StatNames.MAX_HEALTH):
		if food.stamina <= 0.0:
			eat_refused.emit("Health is full")
			return false
		if stats.current_stamina >= stats.get_stat(StatNames.MAX_STAMINA):
			eat_refused.emit("Health and stamina are full")
			return false
	if not Inventory.remove(id, 1):
		return false
	stats.heal(food.heal)
	if food.stamina > 0.0:
		stats.restore_stamina(food.stamina)
	return true

func _on_equipment_changed(slot: StringName, item: EquipmentData) -> void:
	equipped_changed.emit(slot, item.id if item != null else &"")
	if state_machine.current_state != null and state_machine.current_state.name == &"Attack":
		_profile_waits = true
		equipment.set_drawn(true)
	else:
		_apply_weapon_profile()

func settle_weapon() -> void:
	if _profile_waits:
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
		"offerings": _offerings.keys().map(func(id: StringName) -> String: return String(id)),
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
	_load_offerings(data.get("offerings", []))
	var worn: Variant = data.get("equipped", [])
	for saved in worn if worn is Array else []:
		var id := StringName(str(saved))
		# Inventory registers first, so inventory is loaded by now
		if not Items.exists(id) or Inventory.count(id) == 0:
			push_error("Player: saved item %s is not in the bag, left unequipped" % id)
			continue
		var item := Items.get_item(id) as EquipmentData
		if not Inventory.is_gear(item) or Inventory.wear(id):
			equipment.equip(item)
	for place in Inventory.GEAR_PLACES:
		var gear := Items.get_item(Inventory.gear(place)) as EquipmentData if Inventory.gear(place) != &"" else null
		if gear != null and place != &"left_hand" and not equipment.is_equipped(gear):
			equipment.equip(gear)
	_raise_shield()
	velocity = Vector3.ZERO
	global_position = _saved_vector(data, "position", _spawn_position)
	_land_check = LAND_CHECK_TICKS if data.has("position") else 0
	var facing := _saved_vector(data, "facing", _spawn_facing)
	armature.rotation.y = facing.x
	spring_arm_pivot.rotation.y = facing.y
	spring_arm.rotation.x = clampf(facing.z, -PITCH_LIMIT, look_up_limit())
	# After equip, so an item's max health bonus raises the cap
	var max_health := stats.get_stat(StatNames.MAX_HEALTH)
	var health := _saved_number(data, "health", max_health)
	# At 0 the player would never die or respawn
	if health <= 0.0:
		health = max_health
	stats.set_current(health, _saved_number(data, "stamina", stats.get_stat(StatNames.MAX_STAMINA)))

## Lifts the player onto the land when a save puts him under it with no floor below
func _rise_from_ground() -> void:
	var terrain := get_tree().root.find_child("Terrain3D", true, false)
	if terrain == null:
		return
	var land: float = terrain.get(&"data").get_height(global_position)
	if is_nan(land) or land < global_position.y + BURIED_FROM:
		return
	var feet := global_position + Vector3.UP * BURIED_FROM
	var floor_ray := PhysicsRayQueryParameters3D.create(feet, feet + Vector3.DOWN * BURIED_REACH, collision_mask, [get_rid()])
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(floor_ray).is_empty():
		return
	var spot := Vector3(global_position.x, land, global_position.z)
	var top := PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot, collision_mask, [get_rid()])
	var hit := space.intersect_ray(top)
	global_position = hit["position"] if not hit.is_empty() else spot
	velocity = Vector3.ZERO
	settle_camera()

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

## Straight into his arms. fetch is the way the player does it
func pick_up(item: CarryItem) -> bool:
	if is_holding() or item == null or item.is_held:
		return false
	take_in_arms(item, CarryPose.on(self, item))
	return true

func fetch(item: CarryItem) -> void:
	if not is_holding() and item != null and not item.is_held:
		CarryAct.fetch(self, item)

func take_in_arms(item: CarryItem, pose: CarryPose) -> void:
	free_hands()
	carry_pose = pose
	held_item = item
	if pose.led:
		pose.start_lift()
	item.pick_up(self, _hold_point, pose.led)
	_apply_weapon_profile()
	held_item_changed.emit(held_item)
	_play_sfx(&"grab", grab_sound)
	Missions.picked_up(item.item_id)

## Down on the ground before him, or dropped where that cannot be done
func put_down_held_item() -> void:
	if not is_holding():
		return
	if state_machine.current_state.name not in [&"Idle", &"Walk", &"Run"] or CarryAct.put_down(self) == null:
		drop_held_item()

func let_go_of_item() -> void:
	var item := held_item
	held_item = null
	_apply_weapon_profile()
	item.drop(get_parent(), Vector3.ZERO, 0.0)
	held_item_changed.emit(null)

func drop_held_item() -> void:
	if not is_holding():
		held_item = null
		return
	var item := held_item
	held_item = null
	_apply_weapon_profile()
	item.drop(get_parent(), Vector3(velocity.x, 0.0, velocity.z))
	held_item_changed.emit(null)

## Sets it down before him, then the talk begins. Straight into his hands where there is no room for that
func hand_to(npc: NPC) -> void:
	if not is_holding() or not npc.can_receive_item(held_item):
		return
	if not is_on_floor() or CarryAct.put_before(self, npc) == null:
		give_held_item_to(npc)

func give_lying_item(item: CarryItem, npc: NPC) -> void:
	item.stays = npc.can_receive_item(item)
	npc.receive_item(self, item)

func give_held_item_to(npc: NPC) -> bool:
	if not is_holding() or not npc.can_receive_item(held_item):
		return false
	var item := held_item
	held_item = null
	_apply_weapon_profile()
	held_item_changed.emit(null)
	carry_pose.keep_for_talk()
	offer(item.item_id)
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
	turn_body(velocity if direction else Vector3.ZERO)

func turn_body(way: Vector3) -> void:
	if lock_on.is_locked():
		armature.rotation.y = lerp_angle(armature.rotation.y, yaw_toward(lock_on.get_aim_point()), LERP_VAL)
	elif way:
		armature.rotation.y = lerp_angle(armature.rotation.y, yaw_toward(global_position + way), LERP_VAL)

func yaw_toward(point: Vector3) -> float:
	var local := global_transform.affine_inverse() * point
	return atan2(-local.x, -local.z)

func is_new_press(event: InputEvent, action: StringName) -> bool:
	return event.is_action_pressed(action) and not (event is InputEventJoypadMotion and _pulled.get(action, false))

func remember(event: InputEvent) -> StringName:
	if not quick_combat:
		return &""
	for action in EARLY_ACTIONS:
		if not is_new_press(event, action):
			continue
		if action == &"attack" and holds_food():
			continue
		_early = action
		_early_until = Engine.get_physics_frames() + int(early_press_time * Engine.physics_ticks_per_second)
		return action
	return &""

func forget() -> void:
	_early = &""

func act_early() -> bool:
	if _early == &"" or Engine.get_physics_frames() > _early_until:
		return false
	var next := &""
	match _early:
		&"attack":
			if not holds_food() and not is_holding() and stats.try_spend_stamina(swing_stamina_cost()):
				next = &"Attack"
		&"dodge":
			if stats.try_spend_stamina(dodge_stamina_cost):
				next = &"Dodge"
		&"block":
			if can_block():
				next = &"Block"
	if next == &"":
		return false
	forget()
	state_machine.change_state(next)
	return true

func cancel_swing() -> bool:
	if act_early():
		return true
	if not quick_combat or not Input.is_action_pressed(&"block") or not can_block():
		return false
	state_machine.change_state(&"Block")
	return true

func dodge_speed(done: float) -> float:
	var peak := (dodge_distance - walk_speed() * dodge_time / 3.0) * 1.5 / dodge_time
	return lerpf(peak, walk_speed(), done * done)

func anim_player() -> AnimationPlayer:
	return anim_tree.get_node(anim_tree.anim_player)

func _order_reset_tracks() -> void:
	var reset := anim_player().get_animation(&"RESET")
	for grip in WEAPON_GRIPS:
		var track := reset.find_track(grip, Animation.TYPE_ROTATION_3D)
		if track > 0:
			reset.track_move_to(track, 0)

func play_attack(chained: bool) -> void:
	_load_step((_step_index + 1) % _combo.size() if chained else 0)
	var fades: bool = chained and (_step_index == 0 or anim_tree.get("parameters/Attack/blend_amount") < 1.0)
	show_strike(_strike_clip(attack_step.anim), fades)

func show_strike(clip: StringName, fades: bool) -> void:
	_attack_side = &"B" if _attack_side == &"A" else &"A"
	_set_clip("Attack" + _attack_side, clip)
	var tree := anim_tree.tree_root as AnimationNodeBlendTree
	(tree.get_node(&"AttackSwap") as AnimationNodeTransition).xfade_time = CHAIN_BLEND if fades else 0.0
	anim_tree.set("parameters/AttackSwap/transition_request", _attack_side)
	_blend_attack(1.0, ATTACK_BLEND_IN)

## A blow on something hard: weapon and hero are thrown back and stop for half a second.
## touched is how far into the swing the weapon meets it
func bounce_off(push: Vector3, touched := -1.0) -> void:
	if state_machine.current_state.name != &"Attack":
		return
	bounce_push = push
	bounce_from = touched if touched >= 0.0 else lerpf(attack_step.hit_start, attack_step.hit_end, attack_step.contact)
	state_machine.change_state(&"Bounce")
	slash_effect.trail.hide()
	slash_effect.left_trail.hide()

func _strike_clip(clip: StringName) -> StringName:
	var heavier := StringName("attacks/%s" % clip)
	return heavier if anim_player().has_animation(heavier) else clip

func stop_attack() -> void:
	_blend_attack(0.0, ATTACK_BLEND_OUT)

func _blend_attack(amount: float, seconds: float) -> void:
	if _attack_tween != null:
		_attack_tween.kill()
	_attack_tween = create_tween()
	_attack_tween.tween_property(anim_tree, "parameters/Attack/blend_amount", amount, seconds)

func _load_step(index: int) -> void:
	_step_index = index
	attack_step = _combo[index]
	attack_duration = attack_step.duration
	attack_hit_start = attack_step.hit_start
	attack_hit_end = attack_step.hit_end

func _weapon() -> EquipmentData:
	for slot: StringName in [&"both_hands", &"right_hand"]:
		var item := equipment.get_equipped(slot)
		if item != null:
			return item
	return FISTS

func start_trail() -> void:
	if hides_slash:
		return
	if attack_step.hand != "left":
		_start_trail(slash_effect.trail, equipment.weapon_model(), equipment.right_hand)
	if attack_step.hand != "right":
		_start_trail(slash_effect.left_trail, equipment.weapon_model(true), equipment.left_hand)

func _start_trail(trail: SlashTrail, model: Node3D, fist: Node3D) -> void:
	if model != null and model.has_node(^"Tip"):
		trail.begin(_slash_style(), model.get_node(^"Base") as Node3D, model.get_node(^"Tip") as Node3D, attack_step.thrust)
	else:
		trail.begin(_slash_style(), fist, fist, true)

func _striking_trail() -> SlashTrail:
	return slash_effect.left_trail if attack_step.hand == "left" else slash_effect.trail

func pierce_air() -> void:
	if hides_slash:
		return
	var left := attack_step.hand == "left"
	var model := equipment.weapon_model(left)
	var tip := model.get_node(^"Tip") as Node3D if model != null and model.has_node(^"Tip") else (equipment.left_hand if left else equipment.right_hand)
	ImpactEffect.pierce(get_parent(), tip.global_position, -armature.global_basis.z, _slash_style(), attack_step.weight)

func chain_time() -> float:
	return attack_step.chain_at if attack_step.chain_at > 0.0 else attack_duration - combo_window

func keeps_chain() -> bool:
	return _combo[0].draw_time <= 0.0

func swing_sound_start() -> float:
	return (attack_hit_start + attack_hit_end) * 0.5 - _weapon().swing_sound_peak

func _slash_style() -> SlashStyle:
	var style := _weapon().slash
	return style if style != null else FISTS.slash

func is_hit_stopped() -> bool:
	return _stop_tween != null and _stop_tween.is_running()

func _hit_stop(seconds: float, victim: Enemy) -> void:
	if is_hit_stopped():
		return
	var frozen: Array[Node] = [anim_tree, slash_effect.trail, slash_effect.left_trail]
	if victim != null and not victim is Boss:
		frozen.append(victim.state_machine)
		if victim.anim_player != null:
			frozen.append(victim.anim_player)
	for node in frozen:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_stop_tween = create_tween()
	_stop_tween.tween_callback(_thaw.bind(frozen)).set_delay(seconds)

func _thaw(frozen: Array) -> void:
	for node in frozen:
		if is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_INHERIT

func _kick_camera(along: Vector3, degrees: float) -> void:
	var push := camera.global_basis.inverse() * along * deg_to_rad(degrees)
	if _kick_tween != null:
		_kick_tween.kill()
	_kick_tween = create_tween()
	_kick_tween.tween_method(_set_kick.bind(push), 0.0, 1.0, 0.035)
	_kick_tween.tween_method(_set_kick.bind(push), 1.0, 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _set_kick(amount: float, push: Vector3) -> void:
	camera.basis = _camera_rest * Basis.from_euler(Vector3(push.y, -push.x, 0.0) * amount)

func slam_ground() -> void:
	var model := equipment.weapon_model()
	if model == null or not model.has_node(^"Tip"):
		return
	var style := _slash_style()
	var tip := (model.get_node(^"Tip") as Node3D).global_position
	var spot := Vector3(tip.x, global_position.y, tip.z)
	var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN, collision_mask, [get_rid()]))
	if ground.is_empty():
		return
	GroundBurst.spawn(get_parent(), ground.position, SLAM_REACH, 0.0, 0.6 * attack_step.weight).thin_out(SLAM_DUST)
	BrokenGround.spawn(get_parent(), ground.position, ground.normal, SLAM_SIZE * attack_step.weight, _ground(), [get_rid()], [global_position])
	_kick_camera(Vector3.DOWN, style.kick * attack_step.weight)

func _contact_point(target: HurtboxComponent) -> Vector3:
	var chest := global_position + Vector3.UP * CHEST_HEIGHT
	var center := Vector3(target.global_position.x, chest.y, target.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(chest, center, hitbox.collision_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else chest.lerp(center, 0.5)

func play_drink_sound() -> void:
	_play_sfx(&"drink", drink_sound)

func stop_drink_sound() -> void:
	if _sfx.has(&"drink"):
		_sfx[&"drink"].stop()

func play_tonic_sound(sound: AudioStream) -> void:
	_play_sfx(&"tonic", sound)

func play_consume() -> void:
	anim_tree.set("parameters/Consume/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _apply_weapon_profile() -> void:
	_profile_waits = false
	var weapon := _weapon()
	_combo = weapon.combo
	if _combo.is_empty():
		var step := AttackStep.new()
		if weapon.attack_anim != &"":
			step.anim = weapon.attack_anim
		step.duration = weapon.attack_duration if weapon.attack_duration > 0.0 else _base_attack[0]
		step.hit_start = weapon.attack_hit_start if weapon.attack_hit_start > 0.0 else _base_attack[1]
		step.hit_end = weapon.attack_hit_end if weapon.attack_hit_end > 0.0 else _base_attack[2]
		step.draw_time = weapon.draw_time
		_combo = [step]
	var shield := equipment.get_equipped(&"left_hand")
	if shield != null:
		_combo = _combo.filter(func(step: AttackStep) -> bool: return step.hand != "left")
	_load_step(0)
	_step_index = -1
	slash_effect.weapon_swing_sound = weapon.swing_sound
	slash_effect.weapon_hit_sound = weapon.hit_sound
	var hold := &"moves/hold_item" if is_holding() else weapon.hold_anim
	if hold != &"":
		_set_clip(&"HoldClip", hold)
	if _hold_tween != null:
		_hold_tween.kill()
	_hold_tween = create_tween().set_parallel()
	_hold_tween.tween_property(anim_tree, "parameters/Hold/blend_amount", 1.0 if hold != &"" else 0.0, block_blend_time)
	_hold_tween.tween_property(anim_tree, "parameters/HoldShield/blend_amount", 1.0 if shield != null else 0.0, block_blend_time)
	var guard_clip := weapon.block_anim if shield == null else &"moves/block_shield" if weapon != FISTS and weapon.category == ItemData.Category.WEAPON else &""
	_set_clip(&"BlockClip", guard_clip if guard_clip != &"" else &"block")
	var guard := (anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Block") as AnimationNodeBlend2
	for track in GUARD_ARMS:
		guard.set_filter_path(track, guard_clip != &"")
	if is_blocking:
		equipment.set_drawn(true)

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
	if on:
		equipment.set_drawn(true)
	else:
		_block_tween.tween_callback(_sheathe)

func _sheathe() -> void:
	if state_machine.current_state.name not in [&"Attack", &"Bounce"]:
		equipment.set_drawn(false)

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
	guard.perfect()

func play_hurt() -> void:
	var from_behind := armature.global_basis.z.dot(hurtbox.last_hit_from - global_position) > 0.0
	_set_clip(&"HurtClip", &"attacks/hurt_back" if from_behind else &"attacks/hurt_front")
	var hurt := (anim_tree.tree_root as AnimationNodeBlendTree).get_node(&"Hurt") as AnimationNodeOneShot
	var arms_free: bool = anim_tree.get("parameters/Hold/blend_amount") < 0.5
	for arm in ARM_TRACKS:
		hurt.set_filter_path(arm, arms_free)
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

func leave_offering(statue_id: StringName) -> void:
	if has_offered_at(statue_id):
		return
	var gift := StatModifier.new()
	gift.stat_name = String(StatNames.MAX_HEALTH)
	gift.value = OFFERING_HEALTH
	_offerings[statue_id] = gift
	stats.add_modifier(gift)
	stats.heal(OFFERING_HEALTH)

func has_offered_at(statue_id: StringName) -> bool:
	return _offerings.has(statue_id)

func _load_offerings(saved: Variant) -> void:
	for gift: StatModifier in _offerings.values():
		stats.remove_modifier(gift)
	_offerings.clear()
	if saved is Array:
		for statue_id in saved:
			leave_offering(StringName(str(statue_id)))
	offerings_loaded.emit()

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
		guard.block()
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
	slash_effect.play_hit(killed)
	if hitbox.last_hit == null:
		return
	var style := _slash_style()
	var along := _striking_trail().direction()
	if along == Vector3.ZERO:
		along = direction
	ImpactEffect.spawn(get_parent(), _contact_point(hitbox.last_hit), along, style, attack_step.weight)
	_kick_camera(along, style.kick * attack_step.weight)
	_hit_stop(style.hit_stop * attack_step.weight, hitbox.last_hit.owner as Enemy)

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

func play_dodge_sound() -> void:
	_play_sfx(&"dodge", dodge_sound)

func play_plant_sound() -> void:
	_play_sfx(&"plant", _floor_sound(), step_volume_db, step_pitch_jitter, _floor_bus())

func play_fall_sound() -> void:
	_play_sfx(&"fall", fall_sound)

func play_jump_sound() -> void:
	_play_sfx(&"jump", jump_sound)

func _play_sfx(slot: StringName, sound: AudioStream, volume_db: float = 0.0, pitch_jitter: float = 0.0, bus: StringName = &"SFX") -> void:
	if sound == null:
		return
	if not _sfx.has(slot):
		var added := AudioStreamPlayer.new()
		added.process_mode = Node.PROCESS_MODE_ALWAYS
		added.max_polyphony = 2
		add_child(added)
		_sfx[slot] = added
	var audio := _sfx[slot]
	if audio.stream != sound:
		audio.stream = sound
	audio.bus = bus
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
		_fall_speed = -velocity.y
		return
	if _air_time >= land_min_air_time and is_alive() and not _is_wading():
		_play_landing(_fall_speed)
	_air_time = 0.0

func _play_landing(speed: float) -> void:
	var hard := clampf(inverse_lerp(LAND_SPEEDS.x, LAND_SPEEDS.y, speed), 0.0, 1.0)
	_play_sfx(&"land", get("land_%s_sound" % _ground()), lerpf(LAND_VOLUMES.x, LAND_VOLUMES.y, hard), 0.0, _floor_bus())
	if _sfx.has(&"land"):
		_sfx[&"land"].pitch_scale = lerpf(LAND_PITCHES.x, LAND_PITCHES.y, hard)
	if speed > HEAVY_FROM:
		_play_sfx(&"land_heavy", land_heavy_sound, lerpf(-12.0, 0.0, hard), 0.0, _floor_bus())

func _play_step() -> void:
	if step_dirt_sound == null and step_stone_sound == null:
		return
	_play_sfx(&"step", _floor_sound(), step_volume_db, step_pitch_jitter, _floor_bus())
	if _ground() == &"ash":
		(get_node(^"FootDust") as FootDust).puff_ash()

func _floor_sound() -> AudioStream:
	if _is_wading():
		return step_water_sound
	return get("step_%s_sound" % _ground())

func _floor_bus() -> StringName:
	var cave := get_node_or_null(^"../Cave/Darkness")
	return CAVE_BUS if cave != null and cave.is_dark() else &"SFX"

func _is_wading() -> bool:
	var sea := get_node_or_null(^"../Sea/Near")
	if sea != null and sea.is_wet(global_position):
		return true
	var fresh := get_tree().get_first_node_in_group(&"fresh_water")
	return fresh != null and fresh.is_wet(global_position)

func _ground() -> StringName:
	var ground := move_and_collide(Vector3.DOWN * FLOOR_REACH, true)
	if ground == null:
		return &"dirt"
	var floor_body := ground.get_collider() as Node
	if floor_body.is_in_group(WOOD_FLOOR):
		return &"wood"
	if floor_body.is_in_group(DIRT_FLOOR):
		return &"dirt"
	if floor_body.is_in_group(ASH_FLOOR):
		return &"ash"
	if not floor_body.is_class("Terrain3D") or _is_on_tiles():
		return &"stone"
	return _terrain_ground(floor_body.get(&"data"), global_position)

func _is_on_tiles() -> bool:
	for tiles: VisualInstance3D in get_tree().get_nodes_in_group(TILE_FLOOR):
		var off := tiles.to_local(global_position)
		if Vector2(off.x, off.z).length() < tiles.get_aabb().size.x * 0.5 and absf(off.y) < 0.5:
			return true
	return false

func _terrain_ground(terrain: Object, at: Vector3) -> StringName:
	var corner := Vector3(floorf(at.x), at.y, floorf(at.z))
	var seen: Dictionary[StringName, float] = {}
	var top := &"dirt"
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3(1, 0, 1)]:
		var ids: Vector3 = terrain.get_texture_id(corner + offset)
		if is_nan(ids.x):
			continue
		var near := (1.0 - absf(at.x - corner.x - offset.x)) * (1.0 - absf(at.z - corner.z - offset.z))
		for layer: Vector2 in [Vector2(ids.x, 1.0 - ids.z), Vector2(ids.y, ids.z)]:
			var ground := TEXTURE_GROUNDS[int(layer.x)]
			if layer.y > 0.0:
				seen[ground] = seen.get(ground, 0.0) + pow(near + layer.y + TEXTURE_HEIGHT, TEXTURE_SHARPNESS) * near
			if seen.get(ground, 0.0) > seen.get(top, 0.0):
				top = ground
	return top

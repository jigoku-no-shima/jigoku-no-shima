class_name DrinkState
extends State

const SpiritFx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const SWALLOW := 0.75
const LENGTH := 0.95
const SLOW := 0.5
const GLOW_HEIGHT := 0.45

var _potion: TonicData
var _time: float = 0.0
var _swallowed: bool = false
var _wait: float = 0.0
var _running: Dictionary[TonicData, float] = {}
var _boosts: Dictionary[TonicData, StatModifier] = {}
var _glows: Dictionary[TonicData, GPUParticles3D] = {}
var _pose: DrinkPose

func _ready() -> void:
	(owner.get_node(^"StatsComponent") as StatsComponent).died.connect(_wear_all_off)

func try_drink(potion: TonicData) -> void:
	if not _can_drink(potion):
		actor.tonic_refused.emit()
		return
	_potion = potion
	state_machine.change_state(&"Drink")

func _can_drink(potion: TonicData) -> bool:
	var stats: StatsComponent = actor.stats
	return time_left(potion) <= 0.0 and (potion.heal_share <= 0.0 or stats.current_health < stats.get_stat(StatNames.MAX_HEALTH))

func time_left(potion: TonicData) -> float:
	return maxf(_wait, _running.get(potion, 0.0))

func part_left(potion: TonicData) -> float:
	var left: float = _running.get(potion, 0.0)
	return left / potion.seconds if left > _wait else _wait / potion.wait

func enter(_previous_state: State) -> void:
	_time = 0.0
	_swallowed = false
	actor.play_drink_sound()
	_pose = DrinkPose.new()
	_pose.player = actor
	_pose.bottle = actor.equipment.weapon_model() as Bottle
	actor.get_node(^"Armature/Skeleton3D").add_child(_pose)

func exit() -> void:
	if not _swallowed:
		_pose.stopped = true
		actor.stop_drink_sound()

func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(actor.get_move_direction(), actor.walk_speed() * SLOW)
	actor.move_and_slide()
	_time += delta
	if not _swallowed and _time >= SWALLOW:
		_swallowed = true
		_swallow()
	if not actor.is_on_floor():
		state_machine.change_state(&"Fall")
	elif _time >= LENGTH:
		state_machine.change_state(&"Idle")

func _swallow() -> void:
	if not actor.equipment.is_equipped(_potion) or not Inventory.has(_potion.id) or not is_instance_valid(_pose.bottle):
		_pose.stopped = true
		actor.stop_drink_sound()
		return
	if Inventory.count(_potion.id) == 1:
		_pose.keep_bottle()
	Inventory.remove(_potion.id, 1)
	actor.play_tonic_sound(_potion.sound)
	_wait = _potion.wait
	var stats: StatsComponent = actor.stats
	if _potion.stamina > 0.0:
		stats.restore_stamina(_potion.stamina)
	_glows[_potion] = _wisps(18, 1.1, 0.055, 0.28)
	if _potion.power > 0.0:
		var boost := StatModifier.new()
		boost.stat_name = String(StatNames.ATTACK_POWER)
		boost.type = StatModifier.ModifierType.PERCENT
		boost.value = _potion.power
		stats.add_modifier(boost)
		_boosts[_potion] = boost
	_running[_potion] = _potion.seconds
	actor.tonic_waits.emit()
	_puff()

func _physics_process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	var stats: StatsComponent = actor.stats
	for potion: TonicData in _running.keys():
		var step := minf(delta, _running[potion])
		if potion.heal_share > 0.0:
			stats.heal(stats.get_stat(StatNames.MAX_HEALTH) * potion.heal_share * step / potion.seconds)
		if potion.stamina_regen > 0.0:
			stats.restore_stamina(potion.stamina_regen * step)
		_running[potion] -= delta
		if _running[potion] <= 0.0:
			_wear_off(potion)

func _wear_all_off() -> void:
	for potion: TonicData in _running.keys():
		_wear_off(potion)
	actor.tonic_waits.emit()

func _wear_off(potion: TonicData) -> void:
	_running.erase(potion)
	if _boosts.has(potion):
		actor.stats.remove_modifier(_boosts[potion])
		_boosts.erase(potion)
	var glow := _glows[potion]
	_glows.erase(potion)
	glow.emitting = false
	glow.create_tween().tween_callback(glow.queue_free).set_delay(glow.lifetime)

func _puff() -> void:
	var puff := _wisps(34, 0.8, 0.09, 0.22)
	puff.one_shot = true
	puff.explosiveness = 0.85
	puff.finished.connect(puff.queue_free)

func _wisps(count: int, life: float, size: float, area: float) -> GPUParticles3D:
	var wisps := SpiritFx.wisps(count, life, size, area)
	var tint := Gradient.new()
	tint.set_color(0, Color(_potion.color.lerp(Color.WHITE, 0.1), 0.95))
	tint.set_color(1, Color(_potion.color, 0.0))
	((wisps.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient = tint
	wisps.position.y = GLOW_HEIGHT
	actor.add_child(wisps)
	return wisps

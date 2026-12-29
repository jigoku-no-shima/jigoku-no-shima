class_name StatsComponent
extends Node

signal stat_changed(stat_name: StringName, new_value: float)
signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal damaged(amount: float)
signal died

@export var base_stats: CharacterStats
@export var stamina_regen_per_second: float = 15.0
@export var stamina_regen_delay: float = 1.0
@export var health_regen_per_second: float = 0.0
@export var health_regen_delay: float = 8.0
@export var health_regen_share: float = 0.5

var stamina_regen_enabled: bool = true
var current_health: float
var current_stamina: float
var _base: Dictionary = {}
var _modifiers: Dictionary = {}
var _regen_wait: float = 0.0
var _unhurt_for: float = 0.0
var _mending: bool = false
var _health_refill_rate: float = 0.0
var _stamina_refill_rate: float = 0.0

func _ready() -> void:
	assert(base_stats != null, "StatsComponent needs a CharacterStats resource.")
	_base = base_stats.to_dictionary()
	current_health = get_stat(StatNames.MAX_HEALTH)
	current_stamina = get_stat(StatNames.MAX_STAMINA)
	
func _process(delta: float) -> void:
	_unhurt_for += delta
	if _can_mend():
		_mending = true
		_gain_health(minf(health_regen_per_second * delta, get_stat(StatNames.MAX_HEALTH) * health_regen_share - current_health))
	elif _mending:
		_mending = false
		health_changed.emit(current_health, get_stat(StatNames.MAX_HEALTH))
	if _health_refill_rate > 0.0:
		_refill_health_step(delta)
	if _stamina_refill_rate > 0.0:
		_refill_stamina_step(delta)
	if _regen_wait > 0.0:
		_regen_wait -= delta
		return
	if stamina_regen_enabled and current_stamina < get_stat(StatNames.MAX_STAMINA):
		restore_stamina(stamina_regen_per_second * delta)
		
func get_stat(stat_name: StringName) -> float:
	var value: float = _base.get(stat_name, 0.0)
	var flat := 0.0
	var percent := 0.0
	for mod in _modifiers.get(stat_name, []):
		match mod.type:
			StatModifier.ModifierType.FLAT:
				flat += mod.value
			StatModifier.ModifierType.PERCENT:
				percent += mod.value
	return (value + flat) * (1.0 + percent)
	
func add_modifier(mod: StatModifier) -> void:
	var key := StringName(mod.stat_name)
	var full := get_stat(StatNames.MAX_HEALTH)
	if not _modifiers.has(key):
		_modifiers[key] = []
	_modifiers[key].append(mod)
	_keep_share(key, full)
	_on_stat_recalculated(key)

func remove_modifier(mod: StatModifier) -> void:
	var key := StringName(mod.stat_name)
	if _modifiers.has(key):
		var full := get_stat(StatNames.MAX_HEALTH)
		_modifiers[key].erase(mod)
		_keep_share(key, full)
		_on_stat_recalculated(key)
		
## A new maximum keeps the share of health, so changing gear never heals or hurts
func _keep_share(stat_name: StringName, old_maximum: float) -> void:
	if stat_name == StatNames.MAX_HEALTH:
		current_health = get_stat(StatNames.MAX_HEALTH) * (current_health / old_maximum)

## True while health comes back by itself after health_regen_delay seconds without a hit
func is_mending() -> bool:
	return _mending

func _can_mend() -> bool:
	return health_regen_per_second > 0.0 and _unhurt_for >= health_regen_delay and current_health > 0.0 and current_health < get_stat(StatNames.MAX_HEALTH) * health_regen_share

## Starts the wait for is_mending again
func delay_mending() -> void:
	_unhurt_for = 0.0

func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_health <= 0.0:
		return
	amount = minf(amount, current_health)
	current_health -= amount
	delay_mending()
	damaged.emit(amount)
	health_changed.emit(current_health, get_stat(StatNames.MAX_HEALTH))
	if current_health == 0.0:
		died.emit()

func heal(amount: float) -> void:
	_mending = false
	_gain_health(amount)

func _gain_health(amount: float) -> void:
	current_health = minf(current_health + amount, get_stat(StatNames.MAX_HEALTH))
	health_changed.emit(current_health, get_stat(StatNames.MAX_HEALTH))

## Fill health up to full over time, per_second at a time, like stamina regen. Stops if they die
func refill_health(per_second: float) -> void:
	if current_health <= 0.0:
		return
	_health_refill_rate = per_second

func _refill_health_step(delta: float) -> void:
	var maximum := get_stat(StatNames.MAX_HEALTH)
	if current_health <= 0.0 or current_health >= maximum:
		_health_refill_rate = 0.0
		return
	heal(_health_refill_rate * delta)

## Fill stamina up to full over time, per_second at a time. Stops if they die
func refill_stamina(per_second: float) -> void:
	_stamina_refill_rate = per_second

func _refill_stamina_step(delta: float) -> void:
	if current_health <= 0.0 or current_stamina >= get_stat(StatNames.MAX_STAMINA):
		_stamina_refill_rate = 0.0
		return
	restore_stamina(_stamina_refill_rate * delta)

func restore_stamina(amount: float) -> void:
	current_stamina = minf(current_stamina + amount, get_stat(StatNames.MAX_STAMINA))
	stamina_changed.emit(current_stamina, get_stat(StatNames.MAX_STAMINA))
	

func try_spend_stamina(amount: float) -> bool:
	if current_stamina < amount:
		return false
	current_stamina -= amount
	_regen_wait = stamina_regen_delay
	stamina_changed.emit(current_stamina, get_stat(StatNames.MAX_STAMINA))
	return true

## Set health and stamina, capped at max. Never fires died
func set_current(health: float, stamina: float) -> void:
	current_health = clampf(health, 0.0, get_stat(StatNames.MAX_HEALTH))
	current_stamina = clampf(stamina, 0.0, get_stat(StatNames.MAX_STAMINA))
	health_changed.emit(current_health, get_stat(StatNames.MAX_HEALTH))
	stamina_changed.emit(current_stamina, get_stat(StatNames.MAX_STAMINA))

func _on_stat_recalculated(stat_name: StringName) -> void:
	stat_changed.emit(stat_name, get_stat(stat_name))
	if stat_name == StatNames.MAX_HEALTH:
		current_health = minf(current_health, get_stat(StatNames.MAX_HEALTH))
		health_changed.emit(current_health, get_stat(StatNames.MAX_HEALTH))
	elif stat_name == StatNames.MAX_STAMINA:
		current_stamina = minf(current_stamina, get_stat(StatNames.MAX_STAMINA))
		stamina_changed.emit(current_stamina, get_stat(StatNames.MAX_STAMINA))

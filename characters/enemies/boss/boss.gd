class_name Boss

extends Enemy

## Name shown above the boss health bar
@export var boss_title: String = "Enma, King of Jigoku"

@export_group("Scratch")
@export var scratch_duration: float = 1.0
@export var scratch_hit_start: float = 0.4
@export var scratch_hit_end: float = 0.6
@export_group("Uppercut")
@export var upper_duration: float = 1.2
@export var upper_hit_start: float = 0.5
@export var upper_hit_end: float = 0.7
@export_group("Charge")
@export var charge_range: float = 6.0
@export var charge_cooldown: float = 5.0
@export var charge_speed: float = 5.0
@export var charge_duration: float = 0.92
@export var charge_hit_start: float = 0.3
@export var charge_hit_end: float = 0.8
@export_group("Retreat")
@export var hits_before_retreat: int = 3
@export var retreat_duration: float = 2.0
@export var retreat_speed: float = 4.0

var _hits_since_retreat: int = 0
var _use_upper_next: bool = false
var _charge_wait: float = 0.0

func choose_melee_attack() -> void:
	if _use_upper_next:
		attack_anim = &"attackUpperpunch"
		attack_duration = upper_duration
		attack_hit_start = upper_hit_start
		attack_hit_end = upper_hit_end
	else:
		attack_anim = &"attackScratch"
		attack_duration = scratch_duration
		attack_hit_start = scratch_hit_start
		attack_hit_end = scratch_hit_end
	_use_upper_next = not _use_upper_next
	
func can_leash() -> bool:
	return false

func can_target_escorts() -> bool:
	return false
	
func _physics_process(delta: float) -> void:
	_charge_wait = maxf(_charge_wait - delta, 0.0)

func can_charge() -> bool:
	return _charge_wait <= 0.0

func start_charge_cooldown() -> void:
	_charge_wait = charge_cooldown
	
func _on_hit_received(damage: float) -> void:
	print("%s took %s damage (%s HP left)" % [name, damage, stats.current_health])
	if not is_alive() or state_machine.current_state.name == &"Stunned":
		return
	_hits_since_retreat += 1
	if _hits_since_retreat >= hits_before_retreat:
		_hits_since_retreat = 0
		state_machine.change_state(&"Retreat")

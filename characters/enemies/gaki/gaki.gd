extends Prowler

const SKITTER := 6.0
const SKITTER_BOOST := 0.7
const CATCH_REACH := 2.0

@export var belly_light: OmniLight3D
@export var grab: EnemyAttack
@export var warning_energy: float = 2.2

@export var hold_sound: AudioStream
@export var gnaw_sound: AudioStream

var _rest_energy := 0.0
var _skitter := 0.0

func _ready() -> void:
	super._ready()
	_rest_energy = belly_light.light_energy
	_skitter = randf() * TAU
	hitbox.hit_landed.connect(_on_hit_landed)

func strafe(point: Vector3, side: float, speed: float, keep: float = prowl_range) -> bool:
	_skitter += SKITTER * get_physics_process_delta_time()
	return super.strafe(point, side, speed * (1.0 + SKITTER_BOOST * maxf(sin(_skitter), 0.0)), keep)

func set_warning(amount: float) -> void:
	super.set_warning(amount)
	belly_light.light_energy = _rest_energy * (1.0 + minf(amount, 0.0)) + warning_energy * maxf(amount, 0.0) * maxf(amount, 0.0)

func can_hold(player: Player) -> bool:
	return player != null and player.is_alive() and not player.is_talking and get_target() == player and horizontal_distance_to(player.global_position) < CATCH_REACH and is_level(player.global_position)

func _on_hit_landed(_direction: Vector3, _killed: bool) -> void:
	var player := get_player() as Player
	if is_alive() and current_attack == grab and can_hold(player) and hitbox.last_hit == player.hurtbox and not player.is_blocking:
		state_machine.change_state(&"Feed")

func _on_died() -> void:
	super._on_died()
	create_tween().tween_method(set_warning, 0.0, -1.0, death_pop_delay * 0.6)

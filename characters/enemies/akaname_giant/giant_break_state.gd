extends State

const LENGTH := 2.8
const LEAKS: Array[float] = [0.25, 0.7, 1.05, 1.35, 1.6]
const STRAIN := 1.8

var _elapsed: float = 0.0
var _burst: bool = false
var _attack: BossAttack
var _leaks: Array[float] = []

func enter(_previous_state: State) -> void:
	_elapsed = 0.0
	_burst = false
	_leaks.assign(LEAKS)
	_attack = actor.break_attack
	actor.use_attack(_attack)
	actor.restart_anim(&"tub_break", _attack.hit_start / STRAIN, 0.1)
	actor.marker.show_area(_attack, STRAIN, STRAIN + _attack.hit_end - _attack.hit_start)
	actor.play_sound(actor.warn_sound)

func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_elapsed += delta
	if not _leaks.is_empty() and _elapsed >= _leaks[0]:
		_leaks.pop_front()
		actor.leak(1.0 if _leaks.size() % 2 == 0 else -1.0)
	actor.set_warning(minf(_elapsed / STRAIN, 1.0) if not _burst else 0.0)
	if not _burst and _elapsed >= STRAIN:
		_burst = true
		actor.play_anim(&"tub_break", 0.0, 1.0)
		actor.burst_tub()
		actor.hitbox.activate()
		actor.on_strike(_attack)
	elif _elapsed >= STRAIN + _attack.hit_end - _attack.hit_start:
		actor.hitbox.deactivate()
	if _elapsed >= STRAIN + LENGTH - _attack.hit_start:
		state_machine.change_state(&"Pounce" if _burst and actor.get_player() != null and not actor.player_gone() and not actor.player_is_down() else &"Chase")

func exit() -> void:
	actor.hitbox.deactivate()
	actor.marker.hide_marker()
	actor.set_warning(0.0)
	if _burst:
		actor.show_tub(false)

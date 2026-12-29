extends "res://characters/enemies/akaname_giant/giant_wall_state.gd"

enum Hop { CROUCH, AIR, DOWN, PANT }

const CROUCHES: Array[float] = [0.8, 0.6]
const CROUCH_CLIP := 0.43
const AIR := 0.5
const HIGH := 1.7
const DOWN_LONG := 0.55
const PANT_LONG := 1.9
const LOCK_LEFT := 0.46
const POUNCE_LEAD := 0.72
const GLIDE := 5.0

var _hop: Hop = Hop.CROUCH
var _count: int = 0
var _opens: bool = false

func enter(_previous_state: State) -> void:
	_count = 0
	_opens = _previous_state != null and _previous_state.name == &"Break"
	_hit_active = false
	actor.start_pounce_cooldown()
	_floor = actor.global_position.y
	_crouch()

func is_opening() -> bool:
	return _opens and _hop != Hop.PANT

func _crouch() -> void:
	_hop = Hop.CROUCH
	_elapsed = 0.0
	_player = actor.get_player() as PhysicsBody3D
	actor.velocity = Vector3.ZERO
	actor.use_attack(actor.pounce_attack)
	_hit_in = CROUCHES[_count] + AIR
	_to = _landing()
	actor.restart_anim(&"wall_jump", CROUCH_CLIP / CROUCHES[_count], 0.12)
	actor.play_sound(actor.warn_sound)
	actor.marker.show_circle(0.0, actor.pounce_attack.radius, _hit_in, _hit_in + 0.16, false, actor.pounce_attack.unblockable)
	actor.marker.global_position = _to

func physics_update(delta: float) -> void:
	_elapsed += delta
	match _hop:
		Hop.CROUCH:
			actor.apply_gravity(delta)
			actor.stop_moving()
			actor.move_and_slide()
			_aim(delta)
			if _elapsed >= CROUCHES[_count]:
				_leap()
		Hop.AIR:
			_aim(delta)
			_fly()
		Hop.DOWN:
			_stay(delta)
			if _opens:
				_face((actor.player_in(0.0) - actor.global_position) * Vector3(1.0, 0.0, 1.0), delta)
			if _elapsed >= DOWN_LONG:
				_count += 1
				if _opens:
					actor.whip_to_end_opening()
					return
				if _count < CROUCHES.size():
					_release()
					_crouch()
				else:
					_hop = Hop.PANT
					_elapsed = 0.0
					actor.play_anim(&"stun", 0.25)
		Hop.PANT:
			_stay(delta)
			if _elapsed >= PANT_LONG:
				state_machine.change_state(&"Chase")

func _aim(delta: float) -> void:
	_hit_in -= delta
	if _hit_in > LOCK_LEFT:
		_to = actor.marker.glide_to(_landing(), delta, GLIDE)
	actor.set_warning(1.0 - clampf(_hit_in, 0.0, 1.0))
	if _hop == Hop.CROUCH:
		_face((_to - actor.global_position) * Vector3(1.0, 0.0, 1.0), delta)

func _landing() -> Vector3:
	var spot: Vector3 = actor.inside_arena(actor.player_in(minf(_hit_in, POUNCE_LEAD)))
	spot.y = _floor
	return spot

func _leap() -> void:
	_hop = Hop.AIR
	_elapsed = 0.0
	_from = actor.global_position
	if _player != null:
		actor.add_collision_exception_with(_player)
	actor.play_sound(actor.fall_sound)
	actor.play_anim(&"wall_jump", 0.0, 0.6)

func _fly() -> void:
	var t := clampf(_elapsed / AIR, 0.0, 1.0)
	actor.global_position = _from.lerp(_to, t) + Vector3.UP * HIGH * 4.0 * t * (1.0 - t)
	if t >= 0.75 and actor.anim_player.current_animation != &"land":
		actor.play_anim(&"land", 0.08, 1.0)
	if t < 1.0:
		return
	_hop = Hop.DOWN
	_elapsed = 0.0
	_hit_active = true
	actor.velocity = Vector3.ZERO
	actor.set_warning(0.0)
	actor.hitbox.activate()
	actor.on_strike(actor.pounce_attack)

func _stay(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.stop_moving()
	actor.move_and_slide()
	_shove(delta)
	if _hit_active and _elapsed >= 0.16:
		_hit_active = false
		actor.hitbox.deactivate()

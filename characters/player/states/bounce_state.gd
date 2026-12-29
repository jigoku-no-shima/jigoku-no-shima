extends State

const BounceClip := preload("res://characters/player/bounce_clip.gd")
const RING := preload("res://assets/sfx/player/shield_block.wav")
const DULL: Array[StringName] = [&"fists", &"torch", &"wooden_mallet"]
const LIBRARY := &"bounce"
const FRICTION := 9.0

var _left := 0.0
var _turn := 0
var _pushed := false

func enter(_previous_state: State) -> void:
	_left = BounceClip.LONG
	_pushed = false
	actor.velocity = Vector3(0.0, actor.velocity.y, 0.0)
	actor.equipment.set_drawn(true)
	actor.show_strike(_clip(), false)
	var weapon: EquipmentData = actor._weapon()
	if weapon.id not in DULL and not actor.holds_food():
		actor._play_sfx(&"bounce", RING, -7.0, 0.04)
		actor._sfx[&"bounce"].pitch_scale *= lerpf(1.5, 0.9, clampf(actor._slash_style().kick / 2.0, 0.0, 1.0))

func handle_input(event: InputEvent) -> void:
	actor.remember(event)

func physics_update(delta: float) -> void:
	if not _pushed and _left <= BounceClip.LONG - BounceClip.STICKS:
		_pushed = true
		actor.velocity.x = actor.bounce_push.x
		actor.velocity.z = actor.bounce_push.z
	var keep := exp(-FRICTION * delta)
	actor.velocity.x *= keep
	actor.velocity.z *= keep
	actor.apply_gravity(delta)
	actor.move_and_slide()
	_left -= delta
	if _left <= 0.0:
		state_machine.change_state(&"Idle")
		if actor.is_on_floor():
			actor.act_early()

func exit() -> void:
	actor.stop_attack()
	actor.equipment.set_drawn(false)

func _clip() -> StringName:
	var mover: AnimationPlayer = actor.anim_player()
	if not mover.has_animation_library(LIBRARY):
		mover.add_animation_library(LIBRARY, AnimationLibrary.new())
	var clips := mover.get_animation_library(LIBRARY)
	_turn = 1 - _turn
	var title: StringName = [&"a", &"b"][_turn]
	if clips.has_animation(title):
		clips.remove_animation(title)
	var swing := mover.get_animation(actor._strike_clip(actor.attack_step.anim))
	clips.add_animation(title, BounceClip.make(swing, actor.bounce_from, actor._slash_style().kick))
	return StringName("%s/%s" % [LIBRARY, title])

## His torch goes out and swings down on the belt, so his arm has room. Put back later, it burns again
extends Node

const Spot := preload("res://systems/audio/spot_sound.gd")
const FIRE_OUT := preload("res://assets/sfx/world/fire_out.wav")
const FIRE_UP := preload("res://assets/sfx/world/fire_small.wav")
const PIVOT := Vector3(-0.08, -0.02, -0.055)
const UPRIGHT := Vector3(-0.26, 0.82, -0.5)
const HANGING := Vector3(-0.58, -0.74, -0.33)
const DIES_FOR := 0.35
const TIPS_FOR := 0.55
const RISES_FOR := 0.5
const LIGHTS_FOR := 0.5
const LOUD := -14.0

var _torch: Node3D
var _flame: Node3D
var _embers: GPUParticles3D
var _light: OmniLight3D
var _rest: Transform3D
var _flame_rest: Transform3D
var _color: Color
var _turn: Quaternion
var _lit := 1.0
var _tipped := 0.0
var _tween: Tween


static func begin(player: Player) -> Node:
	for model in player.equipment.waist_right.get_children():
		if model.has_node(^"Flame") and not model.has_node(^"Aside"):
			var aside := new()
			aside.name = &"Aside"
			aside._torch = model
			model.add_child(aside)
			return aside
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flame = _torch.get_node(^"Flame")
	_embers = _torch.get_node(^"Embers")
	_light = _torch.get_node(^"OmniLight3D")
	_rest = _torch.transform
	_flame_rest = _flame.transform
	_color = _light.light_color
	_turn = Quaternion(UPRIGHT.normalized(), HANGING.normalized())
	_embers.emitting = false
	_say(FIRE_OUT)
	_tween = _start_tween()
	_tween.tween_method(_burn, 1.0, 0.0, DIES_FOR)
	_tween.parallel().tween_method(_tip, 0.0, 1.0, TIPS_FOR).set_delay(DIES_FOR * 0.6)


func put_back() -> void:
	_tween.kill()
	_tween = _start_tween()
	_tween.tween_method(_tip, _tipped, 0.0, RISES_FOR * _tipped)
	_tween.tween_callback(_say.bind(FIRE_UP))
	_tween.tween_method(_burn, _lit, 1.0, LIGHTS_FOR)
	_tween.tween_callback(_embers.set_emitting.bind(true))
	_tween.tween_callback(queue_free)


func _burn(amount: float) -> void:
	_lit = amount
	_flame.visible = amount > 0.0
	_flame.transform = _flame_rest.scaled_local(Vector3.ONE * maxf(amount, 0.01))
	_light.light_color = _color * amount


func _tip(part: float) -> void:
	_tipped = part
	var grip := (_torch.get_parent() as Node3D).transform
	var swung := Transform3D(Basis(Quaternion.IDENTITY.slerp(_turn, smoothstep(0.0, 1.0, part))), Vector3.ZERO).translated(PIVOT).translated_local(-PIVOT)
	_torch.transform = grip.affine_inverse() * swung * grip * _rest


func _start_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _say(sound: AudioStream) -> void:
	Spot.play_at(_torch, sound, _torch.global_position, 20.0, LOUD)

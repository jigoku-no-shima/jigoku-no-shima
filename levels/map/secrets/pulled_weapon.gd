extends "res://levels/map/secrets/found_item.gd"

const Dirt := preload("res://levels/map/secrets/dirt.gd")
const MalletSpot := preload("res://levels/map/mallet_spot.gd")
const Glint := preload("res://levels/map/secrets/glint.gd")
const TO_HAND := 0.22

@export var clip: StringName = &"pull_knife"
@export var stand_off: float = 0.6
@export var two_hands: bool = false
@export var tip_height: float = 0.3
@export var chips: Color = Color(0.6, 0.45, 0.28)
@export var tug_sound: AudioStream
@export var free_sound: AudioStream
@export var show_sound: AudioStream

@onready var _model: Node3D = $Model
@onready var _rest: Transform3D = _model.transform

var _player: Player
var _tugs: Array[float] = []
var _gone := 0.0


func _begin(player: Player) -> Act:
	_player = player
	_gone = 0.0
	var stand := _toward(player, stand_off)
	var face := global_position - stand
	var act: Act = Act.start(self, player, clip, stand, face, 52.0, 1.55, 0.6, Vector3(0.0, 0.58, -0.26))
	if two_hands:
		act.at(&"first", _tug.bind(0.012))
		act.after(&"first", 0.14, _tug.bind(0.02))
	else:
		act.at(&"tug", _tug.bind(0.01))
	act.after(&"free", -0.16, _tug.bind(0.03))
	act.at(&"free", _come_free)
	act.at(&"plant" if two_hands else &"show", _show_off)
	return act


func _tug(give: float) -> void:
	Act.sound(self, tug_sound, global_position)
	Dirt.puff(get_parent(), global_position, 0.04, 0.35, chips, 0.16)
	var tween := create_tween()
	tween.tween_property(_model, ^"position", _rest.origin + Vector3.UP * give, 0.05)
	tween.tween_property(_model, ^"position", _rest.origin + Vector3.UP * give * 0.4, 0.09)
	_act.kick(0.2)


func _come_free() -> void:
	_take()
	if _taken:
		MalletSpot.hold(_player, item_id)
		_act._show_held(false)
	Act.sound(self, free_sound if free_sound != null else find_sound, global_position)
	Dirt.puff(get_parent(), global_position, 0.08, 0.9, chips, 0.22)
	_act.kick(0.55)
	Glint.flash(get_parent(), _model.global_transform * Vector3(0.0, 0.1, 0.0), 0.9, 0.35)
	_model.top_level = true
	_gone = 0.0001


func _show_off() -> void:
	Act.sound(self, show_sound, _model.global_position)
	Glint.flash(get_parent(), _model.global_transform * Vector3(0.0, tip_height, 0.0), 1.1, 0.5)
	if two_hands:
		Dirt.puff(get_parent(), _player.global_position + _act.forward() * 0.2, 0.08, 0.4, chips, 0.2)
		_act.kick(0.3)


func _process(delta: float) -> void:
	if _gone <= 0.0 or _act == null:
		return
	_gone += delta
	var held := _held()
	var from := _model.global_transform
	_model.global_transform = from.interpolate_with(held, clampf(_gone / TO_HAND, 0.0, 1.0))


func _held() -> Transform3D:
	var right: Vector3 = _act.hand()
	if not two_hands:
		return _player.equipment.weapon_grip.global_transform
	var up: Vector3 = (right - _act.hand(true))
	up = up.normalized() if up.length() > 0.02 else Vector3.UP
	var side := up.cross(_act.forward()).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), right)


func _put_back() -> void:
	_gone = 0.0
	_model.top_level = false
	_model.transform = _rest

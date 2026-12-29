extends "res://levels/map/secrets/found_item.gd"

const Glint := preload("res://levels/map/secrets/glint.gd")
const STAND_OFF := 0.4
const IN_HAND := 1.15
const NECK := 0.11
const SHEET := 0.31
const CORK_FLIES := 0.7
const GRAVITY := 9.0

@export var pick_sound: AudioStream
@export var strain_sound: AudioStream
@export var pop_sound: AudioStream
@export var unroll_sound: AudioStream
@export var show_sound: AudioStream

@onready var _model: Node3D = $Model
@onready var _cork: Node3D = $Model/cork
@onready var _roll: Node3D = $Model/roll
@onready var _sheet: MeshInstance3D = $Sheet
@onready var _rest: Transform3D = _model.transform
@onready var _cork_rest: Transform3D = _cork.transform
@onready var _roll_rest: Transform3D = _roll.transform

var _look: ShaderMaterial
var _held := 0.0
var _tilt := 0.0
var _tilt_tween: Tween
var _open := false
var _out := false


func _begin(player: Player) -> Act:
	var stand := _toward(player, STAND_OFF)
	var act: Act = Act.start(self, player, &"uncork", stand, global_position - stand, 46.0, 1.0, 0.55, Vector3(0.0, 0.7, -0.24))
	act.at(&"pick", _pick)
	act.at(&"strain", _strain)
	act.at(&"pop", _pop)
	act.at(&"tip", _tip)
	act.at(&"unroll", _unroll)
	act.at(&"hold", _show_picture)
	return act


func _pick() -> void:
	Act.sound(self, pick_sound, global_position)
	_model.top_level = true
	_held = 0.0001


func _strain() -> void:
	Act.sound(self, strain_sound, _cork.global_position)
	_act.kick(0.12)


func _pop() -> void:
	Act.sound(self, pop_sound if pop_sound != null else find_sound, _cork.global_position)
	_act.kick(0.4)
	Glint.flash(get_parent(), _cork.global_position, 0.6, 0.3)
	_cork.top_level = true
	var side: Vector3 = _act.forward().cross(Vector3.UP)
	var push := side * 0.7 + Vector3.UP * 3.0 + _act.forward() * 1.3
	var from := _cork.global_position
	create_tween().tween_method(_fly.bind(from, push), 0.0, CORK_FLIES, CORK_FLIES)


func _fly(time: float, from: Vector3, push: Vector3) -> void:
	if not _cork.top_level:
		return
	_cork.global_position = from + push * time + Vector3.DOWN * GRAVITY * 0.5 * time * time
	_cork.rotation = Vector3(time * 17.0, time * 9.0, 0.0)
	_cork.visible = time < CORK_FLIES - 0.02


func _tip() -> void:
	_tilt_tween = create_tween()
	_tilt_tween.tween_property(self, ^"_tilt", 2.3, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_callback(func() -> void: _out = true)


func _unroll() -> void:
	Act.sound(self, unroll_sound, _sheet.global_position)
	_look = _sheet.material_override as ShaderMaterial
	_look.set_shader_parameter(&"picture", Items.get_item(item_id).picture)
	_open = true
	_out = false
	_roll.hide()
	_sheet.show()
	_model.hide()


func _show_picture() -> void:
	_take()
	Act.sound(self, show_sound, _sheet.global_position)


func _process(delta: float) -> void:
	if _act == null:
		return
	if _held > 0.0:
		_held += delta
		_hold_bottle()
	if _out:
		var way: Vector3 = _act.hand() - _act.hand(true)
		_roll.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), _act.hand(true).lerp(_act.hand(), 0.75))
	if _open:
		_hold_sheet()


func _hold_bottle() -> void:
	var forward: Vector3 = _act.forward()
	var turn := Basis(forward, -_tilt) * Basis(forward.cross(Vector3.UP), -0.25)
	var goal := Transform3D(turn.scaled(Vector3.ONE * IN_HAND), _act.hand(true) - turn.y * NECK * IN_HAND * cos(_tilt * 0.5))
	_model.global_transform = _model.global_transform.interpolate_with(goal, clampf(_held / 0.18, 0.0, 1.0))


func _hold_sheet() -> void:
	var left: Vector3 = _act.hand(true)
	var right: Vector3 = _act.hand()
	var across := right - left
	var width := maxf(across.length(), 0.02)
	var back := (-_act.forward() * 0.94 + Vector3.UP * 0.34).normalized()
	var x := across.normalized()
	var y := back.cross(x).normalized()
	_sheet.global_transform = Transform3D(Basis(x, y, x.cross(y)), (left + right) * 0.5 + y * 0.02)
	_look.set_shader_parameter(&"open", clampf(width / SHEET, 0.06, 1.0))


func _on_ended(whole: bool) -> void:
	super(whole)
	_sheet.hide()


func _put_back() -> void:
	_held = 0.0
	_tilt = 0.0
	_open = false
	_out = false
	if _tilt_tween != null:
		_tilt_tween.kill()
	_model.top_level = false
	_model.transform = _rest
	_model.show()
	_cork.top_level = false
	_cork.transform = _cork_rest
	_cork.show()
	_roll.transform = _roll_rest
	_roll.show()

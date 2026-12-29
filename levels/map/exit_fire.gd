extends Node3D

const Spot := preload("res://systems/audio/spot_sound.gd")
const RingFire := preload("res://systems/combat/ring_fire.gd")
const OUT_SOUND := preload("res://assets/sfx/world/fire_out.wav")
const BEHIND := AABB(Vector3(-20.0, -6.0, -40.5), Vector3(40.0, 20.0, 40.0))
const SUMMIT := AABB(Vector3(0.0, 50.0, 0.0), Vector3(512.0, 150.0, 148.0))

@export var boss: ArenaBoss
@export var delay: float = 0.4
@export var flare_seconds: float = 0.45
@export var die_seconds: float = 1.5
@export var settle_seconds: float = 0.9
@export var flare_rise: float = 1.35
@export var flare_heat: float = 2.2
@export var shake_strength: float = 0.05

@onready var _shot: Marker3D = $Shot
@onready var _shape: CollisionShape3D = $Wall/Shape
@onready var _fires: Node3D = $Fires
@onready var _lights: Node3D = $Lights
@onready var _glow: Decal = $FloorGlow
@onready var _sparks: GPUParticles3D = $Sparks
@onready var _haze: GPUParticles3D = $Haze
@onready var _embers: GPUParticles3D = $Embers

var _light_energy: Array[float] = []
var _beaten := false
var _rise := 1.0
var _heat := 1.0
var _clock := 0.0

func _ready() -> void:
	if not is_instance_valid(boss):
		queue_free()
		return
	_shape.disabled = false
	for light: OmniLight3D in _lights.get_children():
		_light_energy.append(light.light_energy)
	boss.beaten.connect(func() -> void: _beaten = true)
	boss.tree_exiting.connect(_on_boss_gone)
	_clear_if_player_is_outside.call_deferred()

func _process(delta: float) -> void:
	_clock += delta
	var breath := sin(_clock * 1.7)
	for fire: RingFire in _fires.get_children():
		fire.rise = _rise * (1.0 + 0.06 * breath)
		fire.heat(_heat)
	_glow.emission_energy = _heat * (1.0 + 0.15 * breath)
	for i in _light_energy.size():
		var flicker := 0.85 + 0.15 * sin(_clock * 6.1 + i * 2.0) * sin(_clock * 2.3 + i)
		(_lights.get_child(i) as OmniLight3D).light_energy = _light_energy[i] * _heat * flicker

func player_is_outside() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return false
	return BEHIND.has_point(to_local(player.global_position)) or SUMMIT.has_point(player.global_position)

func _clear_if_player_is_outside() -> void:
	if player_is_outside():
		queue_free()

func _on_boss_gone() -> void:
	if not _beaten:
		queue_free()
		return
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(_start)

func _start() -> void:
	var cutscene := _cutscene()
	if cutscene == null:
		_burn_out()
	else:
		cutscene.play(_shot.global_transform, _burn_out)

func _cutscene() -> Cutscene:
	return get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene

func _burn_out() -> float:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shape.disabled = true
	Spot.play_at(get_parent(), OUT_SOUND, global_position + Vector3.UP * 1.5, 60.0)
	var cutscene := _cutscene()
	if cutscene != null:
		cutscene.shake(shake_strength, flare_seconds + die_seconds * 0.5)
	var tween := create_tween()
	tween.tween_property(self, ^"_rise", flare_rise, flare_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, ^"_heat", flare_heat, flare_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_let_go)
	tween.tween_property(self, ^"_rise", 0.0, die_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, ^"_heat", 0.0, die_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_fires.hide)
	tween.tween_interval(_embers.lifetime)
	tween.tween_callback(queue_free)
	return flare_seconds + die_seconds + settle_seconds

func _let_go() -> void:
	for fire: RingFire in _fires.get_children():
		fire.fed = false
	_sparks.emitting = false
	_haze.emitting = false
	_embers.show()
	_embers.restart()

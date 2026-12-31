class_name CageHook
extends StaticBody3D

const Spot := preload("res://systems/audio/spot_sound.gd")
const FIRE := preload("res://assets/cave/cage_fire.gdshader")
const SPARK := Color(1.0, 0.78, 0.45)
const SPARK_END := Color(0.9, 0.3, 0.1, 0.0)
const HOOK_AT := Vector3(0.0, 0.94, 0.255)
const GROUP := &"mission_spot"
const BECKON := Vector2(0.55, 0.95)
const TUG_EVERY := 2.6

@export var spot_id: StringName = &"last_spirit"
@export var snap_sound: AudioStream
@export var clang_sound: AudioStream

var cage: Node3D

var _fire := ShaderMaterial.new()
var _glows := false
var _tug_in := 1.0
var _ring: Node3D
var _rest := Basis.IDENTITY

@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _stake: Node3D = $Model/cage_hook_stake
@onready var _glow: OmniLight3D = $Glow


func _ready() -> void:
	add_to_group(GROUP)
	_fire.shader = FIRE
	_fire.set_shader_parameter(&"reach", 9.0)
	_hurtbox.hit_received.connect(_on_hit)
	_hurtbox.hit_ignored.connect(_on_idle_hit)
	Missions.changed.connect(show_way)
	_glow.visible = false


func chain_end() -> Vector3:
	return ($End as Node3D).global_position


func pull_towards(ceiling: Vector3) -> void:
	var at := to_global(HOOK_AT)
	var way := at.direction_to(ceiling)
	var side := way.cross(Vector3.UP).normalized()
	_ring = $Model/cage_hook_ring
	_ring.global_transform = Transform3D(Basis(side, way, side.cross(way)), at)
	($End as Node3D).global_position = at + way * 0.24
	_rest = _ring.basis


func is_interactable() -> bool:
	return cage != null and cage.is_interactable()


func show_way() -> void:
	var on := is_interactable()
	_hurtbox.ignores_hits = not on
	if on == _glows:
		return
	_glows = on
	_glow.visible = on
	_fire.set_shader_parameter(&"source", chain_end())
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = _fire if on else null
	cage.glow(_fire if on else null)


func _process(delta: float) -> void:
	if not _glows:
		return
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003)
	_fire.set_shader_parameter(&"power", lerpf(BECKON.x, BECKON.y, beat))
	_glow.light_energy = lerpf(0.5, 1.3, beat)
	_tug_in -= delta
	if _tug_in < 0.0:
		_tug_in = TUG_EVERY
		_shiver(3.0)
		cage.tremble(1.3)


func _shiver(degrees: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(left: float) -> void: _ring.basis = _rest * Basis(Vector3.RIGHT, deg_to_rad(sin(left * 40.0) * degrees * left)), 1.0, 0.0, 0.5)


func _on_hit(_damage: float) -> void:
	var by := get_tree().get_first_node_in_group(&"player") as Player
	cage.break_free(by)


func _on_idle_hit() -> void:
	if clang_sound != null:
		Spot.play_at(self, clang_sound, chain_end())
	_shiver(8.0)
	cage.tremble(3.0)


func snap() -> void:
	Spot.play_at(self, snap_sound, chain_end())
	Sparks.burst(self, chain_end(), 34, 0.6, SPARK, SPARK_END, Vector3.ONE * 0.1, 2.5, 6.0, Vector3(0.0, -9.0, 0.0))
	show_broken()
	create_tween().tween_property(_stake, ^"rotation_degrees:x", -9.0, 0.45).as_relative().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func show_broken() -> void:
	_ring.hide()
	($Chain as CollisionShape3D).set_deferred(&"disabled", true)
	_hurtbox.ignores_hits = true
	_hurtbox.stats.heal.call_deferred(1.0)
	show_way()

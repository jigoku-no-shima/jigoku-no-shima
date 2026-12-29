extends "res://levels/map/spirit_cage.gd"

const LINK_STEP := 0.333
const CAGE_TOP := Vector3(0.0, -2.05, 0.0)
const FREE_POINTS := 14
const ROPE_DRAG := 0.985
const CHAIN_RESTS := 5.0
const SLACK_SECONDS := 0.12
const PULL := 14.0
const DOOR_OPEN := 91.0
const CAP_REST := Vector3(-17.0, 0.0, 6.0)
const CAP_SINKS := Vector3(0.05, -0.06, -0.08)

const WOOD := Color(0.45, 0.33, 0.22)
const LANDING := preload("res://assets/sfx/combat/wooden_mallet_hit.wav")

@export var hook: CageHook
@export var drop: float = 1.4
@export var ring_depth: float = 0.3
@export var sway_sound: AudioStream

var _ring := Vector3.ZERO
var _fallen := 0.0
var _free := PackedVector3Array()
var _before := PackedVector3Array()
var _swing_left := 0.0
var _links: MultiMeshInstance3D
var _length := 0.0

@onready var _model: Node3D = $Model
@onready var _body: StaticBody3D = $Body
@onready var _closed_shape: CollisionShape3D = $Body/Cage
@onready var _open_shape: CollisionShape3D = $Body/OpenBack
@onready var _door: Node3D = $Model/hanging_cage_door
@onready var _cap: Node3D = $Model/hanging_cage_cap


func _ready() -> void:
	super._ready()
	remove_from_group(GROUP)
	_ring.y = -ring_depth
	var link := $Model/hanging_cage_link as MeshInstance3D
	link.hide()
	($Model/hanging_cage_stake as Node3D).hide()
	hook.pull_towards(to_global(_ring))
	_length = _ring.distance_to(CAGE_TOP) + _ring.distance_to(_hook_end())
	_links = MultiMeshInstance3D.new()
	_links.multimesh = MultiMesh.new()
	_links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_links.multimesh.mesh = link.mesh
	_links.multimesh.instance_count = int(_length / LINK_STEP) + 1
	add_child(_links)
	set_physics_process(false)
	_lay_free_end(_hook_end())
	_draw_chain()
	hook.cage = self
	hook.show_way.call_deferred()


func _hook_end() -> Vector3:
	return to_local(hook.chain_end())


func _lay_free_end(to: Vector3) -> void:
	_free.resize(FREE_POINTS)
	for i in FREE_POINTS:
		_free[i] = _ring.lerp(to, i / float(FREE_POINTS - 1))
	_before = _free.duplicate()


func start_dialogue(_player: Player) -> void:
	break_free(_player)


func break_free(by: Player) -> void:
	if not is_interactable():
		return
	_opening = true
	hook.snap()
	_swing_left = CHAIN_RESTS
	for i in range(FREE_POINTS / 2, FREE_POINTS):
		_before[i] = _free[i] - (_ring - _hook_end()).normalized() * 0.16 * i / FREE_POINTS - Vector3.UP * 0.05
	set_physics_process(true)
	Spot.play_at(self, sway_sound, hook.global_position)
	_closed_shape.set_deferred(&"disabled", true)
	var tween := create_tween()
	tween.tween_interval(SLACK_SECONDS)
	tween.tween_method(_fall_to, 0.0, drop, sqrt(2.0 * drop / PULL)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_land.bind(by))
	tween.tween_method(_bounce, 0.0, 1.0, 0.3)


func _fall_to(depth: float) -> void:
	_fallen = depth
	_model.position.y = -depth
	_body.position.y = -depth
	if is_instance_valid(spirit):
		if not spirit.has_meta(&"hung_at"):
			spirit.set_meta(&"hung_at", spirit.global_position)
		spirit.global_position = (spirit.get_meta(&"hung_at") as Vector3) + Vector3.DOWN * depth
	if not is_physics_processing():
		_draw_chain()


func _bounce(part: float) -> void:
	_model.position.y = -drop + sin(part * PI) * 0.07
	_model.rotation_degrees.z = sin(part * TAU) * 2.0 * (1.0 - part)


func _land(by: Player) -> void:
	_hide_lock()
	_audio.stream = door_sound
	_audio.position.y = -2.9 - drop
	_audio.play()
	var ground := to_global(Vector3(0.0, -3.62 - drop, 0.0))
	Spot.play_at(self, LANDING, ground)
	spirit.collision_layer = 0
	var release := Release.new()
	release.cage = self
	release.spirit = spirit
	release.player = by
	release.last = _is_last()
	release.hangs = true
	release.wood = WOOD
	release.position.y = -3.62 - drop
	release.exit_spot = Vector3(0.0, 0.75, 1.0)
	release.lock_spot = Vector3(0.0, 0.7, 0.5)
	release.freed.connect(_on_spirit_gone)
	add_child(release)
	var tween := create_tween().set_parallel()
	tween.tween_property(_door, ^"rotation_degrees:x", DOOR_OPEN, 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_method(_throw_cap, 0.0, 1.0, 0.65)
	_become_solid()


func _throw_cap(part: float) -> void:
	var from := Vector3(0.0, -2.26, 0.0)
	_cap.position = from + CAP_SINKS * part + Vector3.UP * sin(part * PI) * 0.22
	_cap.rotation_degrees = CAP_REST * smoothstep(0.0, 1.0, part) + Vector3(sin(part * TAU) * 7.0 * (1.0 - part), 0.0, 0.0)


func _become_solid() -> void:
	for body in get_tree().get_nodes_in_group(&"player"):
		if to_local((body as Node3D).global_position).slide(Vector3.UP).length() < 1.1:
			create_tween().tween_callback(_become_solid).set_delay(0.3)
			return
	_open_shape.set_deferred(&"disabled", false)


func open_now() -> void:
	is_open = true
	_opening = false
	_closed_shape.disabled = true
	_open_shape.disabled = false
	_fallen = drop
	_model.position.y = -drop
	_body.position.y = -drop
	_door.rotation_degrees.x = DOOR_OPEN
	_throw_cap(1.0)
	_hide_lock()
	spirit.queue_free()
	hook.show_broken()
	_lay_free_end(_ring + Vector3.DOWN * _free_length())
	_draw_chain()


func _free_length() -> float:
	return maxf(_length - _ring.distance_to(CAGE_TOP + Vector3.DOWN * _fallen), 0.4)


func _is_last() -> bool:
	for other in get_parent().get_children():
		if other != self and other.get_script() == get_script() and other.is_interactable():
			return false
	return true


func _physics_process(delta: float) -> void:
	_swing_left -= delta
	var piece := _free_length() / (FREE_POINTS - 1)
	var calm := smoothstep(0.0, 2.0, _swing_left)
	for i in range(1, FREE_POINTS):
		var speed := (_free[i] - _before[i]) * ROPE_DRAG * lerpf(0.9, 1.0, calm)
		_before[i] = _free[i]
		_free[i] += speed + Vector3.DOWN * 9.8 * delta * delta
	for round in 12:
		_free[0] = _ring
		for i in range(1, FREE_POINTS):
			var way := _free[i] - _free[i - 1]
			var off := way.normalized() * (way.length() - piece)
			_free[i] -= off * (1.0 if i == 1 else 0.5)
			if i > 1:
				_free[i - 1] += off * 0.5
	_draw_chain()
	if _swing_left <= 0.0:
		set_physics_process(false)


func _draw_chain() -> void:
	var top := _model.transform * (CAGE_TOP + (_cap.position - Vector3(0.0, -2.26, 0.0)))
	var held := _ring.distance_to(CAGE_TOP + Vector3.DOWN * _fallen)
	var piece := _free_length() / (FREE_POINTS - 1)
	for i in _links.multimesh.instance_count:
		var along := i * LINK_STEP + LINK_STEP * 0.4
		var at := Vector3.ZERO
		var way := Vector3.UP
		if along < held:
			at = top.lerp(_ring, along / held)
			way = (_ring - top).normalized()
		else:
			var spot := (along - held) / piece
			var index := clampi(int(spot), 0, FREE_POINTS - 2)
			at = _free[index].lerp(_free[index + 1], minf(spot - index, 1.0))
			way = (_free[index + 1] - _free[index]).normalized()
		var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.BACK).normalized()
		if i % 2 == 0:
			side = way.cross(side)
		_links.multimesh.set_instance_transform(i, Transform3D(Basis(side, way, side.cross(way)), at))


func glow(look: Material) -> void:
	_links.material_overlay = look


func tremble(strength: float) -> void:
	if _opening or is_open:
		return
	var tween := create_tween()
	tween.tween_method(_rattle.bind(strength), 1.0, 0.0, 0.7)


func _rattle(left: float, strength: float) -> void:
	_model.rotation_degrees = Vector3(sin(left * 38.0), 0.0, sin(left * 31.0)) * strength * left

## Cedar's sapling: only its thin stem is solid, leaves and twigs give way to whoever brushes past.
## Someone who lands on it presses it down and is never held by it
extends StaticBody3D

const GROUP := &"camera_ignore"
const PLAYER_NEAR := 0.62
const CEDAR_FAR := 2.4
const CEDAR_NEAR := 1.0
const HAND_NEAR := 0.36
const GIVES_WAY := deg_to_rad(42.0)
const MOST := deg_to_rad(58.0)
const STEM_SHARE := 0.3
const SPRING := 60.0
const DAMP := 7.0
const ON_TOP := 0.18
const FREE := 0.4
const RUSTLE_AGAIN := 0.5
const RUSTLE_PACE := 0.6
const SOFT := -13.0
const SKIN := preload("res://assets/forest/sapling_skin.tres")
const SIZES: Array[PackedScene] = [preload("res://assets/forest/sapling.glb"), preload("res://assets/forest/sapling_2.glb"), preload("res://assets/forest/sapling_3.glb")]
const LYING: Array[StringName] = [&"stem", &"earth", &"fallen"]
const EARTH := preload("res://assets/village/farm_soil.tres")
const RUSTLE := preload("res://assets/sfx/world/bushes.wav")
const Spot := preload("res://systems/audio/spot_sound.gd")

## Lean of the wind, and the fingers that are close to it
var sway := Vector3.ZERO
var fingers: PackedVector3Array = []

var _cedar: CedarBoss
var _parts: Array[Node3D] = []
var _rests: Array[Transform3D] = []
var _bends: PackedVector3Array = []
var _paces: PackedVector3Array = []
var _touched := false
var _quiet := 0.0

@onready var _model: Node3D = $Model
var _earth: Node3D
@onready var _stem: CollisionShape3D = $Stem


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 1
	_find_parts()


## 1 is how the player first meets it, 3 how it ends
func set_size(size: int) -> void:
	var grown := SIZES[size - 1].instantiate() as Node3D
	if grown.scene_file_path == _model.scene_file_path:
		grown.free()
		return
	add_child(grown)
	_model.queue_free()
	_model = grown
	_find_parts()


func _find_parts() -> void:
	_earth = _model.get_node(^"earth")
	_parts.clear()
	_rests.clear()
	for part: Node3D in _model.find_children("*", "MeshInstance3D"):
		(part as MeshInstance3D).material_override = EARTH if part.name == &"earth" else SKIN
		if part.name not in LYING:
			_parts.append(part)
			_rests.append(part.transform)
	_bends.resize(_parts.size() + 1)
	_paces.resize(_parts.size() + 1)


func belong_to(cedar: CedarBoss) -> void:
	_cedar = cedar
	cedar.add_collision_exception_with(self)


func rustle(volume_db := SOFT) -> void:
	if _quiet <= 0.0:
		_quiet = RUSTLE_AGAIN
		Spot.play_at(self, RUSTLE, global_position, 10.0, volume_db)


func _physics_process(delta: float) -> void:
	_quiet -= delta
	var push := _from_player() + _from_cedar()
	_lean(0, push * STEM_SHARE + sway, delta)
	var axis := _axis(_bends[0])
	_model.basis = Basis() if axis == Vector3.ZERO else Basis(axis.normalized(), axis.length())
	_earth.global_basis = global_basis
	for i in _parts.size():
		var stroke := _from_hand(_model.global_transform * _rests[i].origin)
		_lean(i + 1, push + stroke, delta)
		var tip := _axis(_bends[i + 1])
		_parts[i].transform = _rests[i] if tip == Vector3.ZERO else Transform3D(Basis(tip.normalized(), tip.length()) * _rests[i].basis, _rests[i].origin)


func _lean(i: int, wanted: Vector3, delta: float) -> void:
	_paces[i] += ((wanted - _bends[i]) * SPRING - _paces[i] * DAMP) * delta
	_bends[i] += _paces[i] * delta


func _axis(bend: Vector3) -> Vector3:
	var axis := global_basis.orthonormalized().inverse() * Vector3.UP.cross(bend)
	return axis if axis.length() > 0.0005 else Vector3.ZERO


func _from_player() -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if player == null:
		return Vector3.ZERO
	var gap := global_position - player.global_position
	var up := -gap.y
	gap.y = 0.0
	var away := gap.length()
	var over := up > ON_TOP and up < 2.0
	if away > FREE:
		_stem.disabled = false
	if over and away < PLAYER_NEAR:
		_stem.disabled = true
	var touches := away < PLAYER_NEAR and absf(up) < 0.6
	if touches and not _touched and player.velocity.length() > RUSTLE_PACE:
		rustle(-8.0)
	_touched = touches
	if not touches:
		return Vector3.ZERO
	return (gap.normalized() if away > 0.02 else Vector3.FORWARD) * MOST * (1.0 - smoothstep(0.3, PLAYER_NEAR, away))


func _from_cedar() -> Vector3:
	if not is_instance_valid(_cedar) or not _cedar.is_fighting():
		return Vector3.ZERO
	var out := (global_position - _cedar.global_position) * Vector3(1.0, 0.0, 1.0)
	return out.normalized() * MOST * (1.0 - smoothstep(CEDAR_NEAR, CEDAR_FAR, out.length()))


func _from_hand(part: Vector3) -> Vector3:
	var most := Vector3.ZERO
	for finger in fingers:
		var gap := part - finger
		var push := (gap * Vector3(1.0, 0.0, 1.0)).normalized() * GIVES_WAY * (1.0 - smoothstep(0.12, HAND_NEAR, gap.length()))
		if push.length_squared() > most.length_squared():
			most = push
	return most

extends Path3D

const HANG := Basis(Vector3.RIGHT, PI / 2.0)
const LAST_PART := 0.2
const TALLEST := 9.0

@export var model: PackedScene
@export var count: int = 7
@export var roost: Vector2 = Vector2(1.3, 0.8)
@export var fright: float = 5.5
@export var speed: float = 6.5
@export var away: float = 30.0

@onready var _bats: MultiMeshInstance3D = $Bats

var _homes: Array[Vector3] = []
var _seeds: Array[float] = []
var _flying := false
var _gone := false
var _clock := 0.0


func _ready() -> void:
	var made := model.instantiate()
	var flock := MultiMesh.new()
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_custom_data = true
	flock.mesh = (made.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	made.free()
	flock.instance_count = count
	_bats.multimesh = flock
	for i in count:
		_seeds.append(randf())
		_homes.append(Vector3(randf_range(-roost.x, roost.x), 0.0, randf_range(-roost.y, roost.y)))
	_settle()


func _process(delta: float) -> void:
	_clock += delta
	if _flying:
		_fly()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var off := global_position - player.global_position
	var distance := Vector2(off.x, off.z).length() if absf(off.y) < TALLEST else INF
	if _gone and distance > away:
		_settle()
	elif not _gone and distance < fright:
		_flying = true
		_clock = 0.0
		for i in count:
			_bats.multimesh.set_instance_custom_data(i, Color(1.0, _seeds[i], 0.0))


func is_gone() -> bool:
	return _gone


func _settle() -> void:
	_gone = false
	_bats.show()
	for i in count:
		_bats.multimesh.set_instance_transform(i, Transform3D(HANG.rotated(Vector3.UP, _seeds[i] * TAU), _homes[i] + Vector3.DOWN * 0.12))
		_bats.multimesh.set_instance_custom_data(i, Color(0.0, _seeds[i], 0.0))


func _fly() -> void:
	var length := curve.get_baked_length()
	var left := false
	for i in count:
		var gone_by := (_clock - _seeds[i] * 0.7) * speed * (0.85 + 0.3 * _seeds[i])
		if gone_by <= 0.0:
			left = true
			continue
		var share := gone_by / length
		if share >= 1.0:
			_bats.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.ZERO))
			continue
		left = true
		var here := _spot(i, gone_by)
		var ahead := _spot(i, gone_by + 0.3) - here
		var size := minf((1.0 - share) / LAST_PART, 1.0)
		_bats.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(ahead, Vector3.UP, true).scaled(Vector3.ONE * size), here))
	if not left:
		_flying = false
		_gone = true
		_bats.hide()


func _spot(i: int, along: float) -> Vector3:
	var free := clampf(along / 2.0, 0.0, 1.0)
	var turn := _seeds[i] * TAU + along * (0.7 + 0.5 * _seeds[i])
	var stray := Vector3(cos(turn) * 0.9, sin(turn * 1.7) * 0.45, sin(turn) * 0.9)
	return curve.sample_baked(along) + _homes[i] * (1.0 - free) + stray * free

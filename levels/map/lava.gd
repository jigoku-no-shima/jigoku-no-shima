extends Node3D

@export_range(0.0, 1.0) var damage_share: float = 0.25
@export var touch_height: float = 0.3
@export var safe_height: float = 0.6
@export var safe_margin: float = 2.0
@export var burn_gap: float = 1.0

var _pools: Array[Dictionary] = []
var _player: Player
var _last_safe := Vector3.INF
var _wait := 0.0


func _ready() -> void:
	for child in get_children():
		if child is MeshInstance3D and child.mesh is PlaneMesh:
			var size: Vector2 = child.mesh.size
			_pools.append({
				"rect": Rect2(Vector2(child.global_position.x, child.global_position.z) - size / 2.0, size),
				"y": child.global_position.y,
			})


func _physics_process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	if not _player.is_alive():
		return
	var at := _player.global_position
	var flat := Vector2(at.x, at.z)
	var pool := _pool_at(flat)
	if not pool.is_empty() and at.y < pool.y + touch_height:
		if is_zero_approx(_wait):
			_burn()
	elif _player.is_on_floor() and _is_safe(at):
		_last_safe = at


func _pool_at(flat: Vector2) -> Dictionary:
	for pool in _pools:
		if pool.rect.has_point(flat):
			return pool
	return {}


func _is_safe(at: Vector3) -> bool:
	for pool in _pools:
		if pool.rect.grow(safe_margin).has_point(Vector2(at.x, at.z)) and at.y < pool.y + safe_height:
			return false
	return true


func _burn() -> void:
	_wait = burn_gap
	var max_health := _player.stats.get_stat(StatNames.MAX_HEALTH)
	_player.hurtbox.take_hit(max_health * damage_share, _player.global_position, true)
	if not _player.is_alive():
		return
	_player.velocity = Vector3.ZERO
	_player.global_position = _last_safe if _last_safe != Vector3.INF else _player.respawn_position()

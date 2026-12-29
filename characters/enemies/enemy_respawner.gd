class_name EnemyRespawner
extends Node3D
## Brings back each child Enemy a while after it is killed, as a fresh copy of
## its scene at the spot and facing it was placed in. Place enemies as children
## of this node in the editor; add or move them freely.

## Seconds after a kill before that enemy comes back
@export var respawn_delay: float = 180.0
## The enemy waits to come back while the player is closer than this, so it
## never pops into view right next to them
@export var min_player_distance: float = 25.0

const RETRY_DELAY := 5.0
const SLEEP_DISTANCE := 70.0
const SLEEP_CHECK := 0.25
const RESTING: Array[StringName] = [&"Idle", &"Patrol"]

var _check_left := 2.0

func _ready() -> void:
	for child in get_children():
		var enemy := child as Enemy
		if enemy != null:
			_track(enemy, enemy.scene_file_path, enemy.transform)

func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = SLEEP_CHECK
	if Dialogue.holds_foes():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	for child in get_children():
		var enemy := child as Enemy
		if enemy != null:
			enemy.process_mode = Node.PROCESS_MODE_DISABLED if _can_sleep(enemy, player) else Node.PROCESS_MODE_INHERIT

func _can_sleep(enemy: Enemy, player: Node3D) -> bool:
	var state := enemy.state_machine.current_state
	return enemy.is_alive() and state != null and state.name in RESTING and enemy.global_position.distance_to(player.global_position) > SLEEP_DISTANCE

func _track(enemy: Enemy, scene_path: String, spot: Transform3D) -> void:
	if scene_path.is_empty():
		push_error("EnemyRespawner: %s is not an instanced scene, so it cannot respawn" % enemy.name)
		return
	enemy.stats.died.connect(_on_died.bind(scene_path, spot, enemy.name), CONNECT_ONE_SHOT)

func _on_died(scene_path: String, spot: Transform3D, enemy_name: StringName) -> void:
	_wait(respawn_delay, scene_path, spot, enemy_name)

func _wait(seconds: float, scene_path: String, spot: Transform3D, enemy_name: StringName) -> void:
	get_tree().create_timer(seconds, false, true).timeout.connect(_respawn.bind(scene_path, spot, enemy_name))

func _respawn(scene_path: String, spot: Transform3D, enemy_name: StringName) -> void:
	if _player_near(spot.origin) or Dialogue.holds_foes():
		_wait(RETRY_DELAY, scene_path, spot, enemy_name)
		return
	var enemy := (load(scene_path) as PackedScene).instantiate() as Enemy
	enemy.transform = spot
	enemy.name = enemy_name
	add_child(enemy)
	_track(enemy, scene_path, spot)

func _player_near(point: Vector3) -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and player.global_position.distance_to(to_global(point)) < min_player_distance

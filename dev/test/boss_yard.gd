extends GutTest

const Fixtures := preload("res://dev/test/fixtures.gd")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const ENMA := preload("res://characters/enemies/enma/enma.tscn")
const MEZU_THRUST := preload("res://characters/enemies/mezu/mezu_thrust.tres")
const PARKED := Vector3(60, 0, 60)

var _root: Node3D
var _balance: int
var _missions: Dictionary


func before_all() -> void:
	_balance = Money.balance
	_missions = Missions.save_state()


func after_all() -> void:
	Money.set_balance(_balance)
	Missions.load_state(_missions)


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_add_box(Vector3(0, -0.5, 0), Vector3(160, 1, 160))


func _add_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	_root.add_child(body)
	return body


func _stub_player(at: Vector3) -> CharacterBody3D:
	return _add_player(CharacterBody3D.new(), at)


func _add_player(player: CharacterBody3D, at: Vector3) -> CharacterBody3D:
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3.UP
	player.add_child(shape)
	player.add_to_group("player")
	player.position = at
	_root.add_child(player)
	return player


func _spawn(scene: PackedScene, at: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	_root.add_child(enemy)
	await wait_physics_frames(5)
	return enemy


func _state(enemy: Enemy) -> StringName:
	return enemy.state_machine.current_state.name if enemy.state_machine.current_state != null else &""

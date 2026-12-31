extends GutTest

const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")


class FakeBoss:
	extends Boss

	func _ready() -> void:
		add_to_group(LockOnComponent.GROUP)

	func _physics_process(_delta: float) -> void:
		pass

	func _exit_tree() -> void:
		pass

	func can_be_locked_on() -> bool:
		return true

	func is_alive() -> bool:
		return false


class QuietStats:
	extends StatsComponent

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass


class QuietStates:
	extends StateMachine

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func _unhandled_input(_event: InputEvent) -> void:
		pass


var _player: Player
var _lock: LockOnComponent


func before_each() -> void:
	_box(Vector3(0.0, -0.5, 0.0), Vector3(120.0, 1.0, 120.0))
	_player = PLAYER_SCENE.instantiate()
	_player.position.y = 0.05
	add_child_autofree(_player)
	_lock = _player.lock_on
	await wait_until(_player.is_on_floor, 2.0)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)
	return body


func _foe(degrees: float, far: float) -> StaticBody3D:
	var body := _box(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-degrees)) * far + Vector3.UP * 0.5, Vector3(0.6, 1.0, 0.6))
	body.add_to_group(LockOnComponent.GROUP)
	return body


func _slide(pixels: float, frames: int) -> void:
	for i in frames:
		var move := InputEventMouseMotion.new()
		move.screen_relative = Vector2(pixels / frames, 0.0)
		_lock._unhandled_input(move)
		_lock._process(1.0 / 60.0)


func test_a_boss_is_reached_from_farther_than_an_enemy() -> void:
	_foe(0.0, 15.0)
	await wait_physics_frames(2)
	_lock.toggle()
	assert_false(_lock.is_locked(), "an enemy at 15 m is too far")
	var boss := FakeBoss.new()
	var parts: Dictionary[String, Node] = {"StatsComponent": QuietStats.new(), "HurtboxComponent": HurtboxComponent.new(), "StateMachine": QuietStates.new(), "HitboxComponent": HitboxComponent.new()}
	for part in parts:
		parts[part].name = part
		boss.add_child(parts[part])
	add_child_autofree(boss)
	boss.global_position = Vector3(0.0, 0.5, -19.0)
	_lock.toggle()
	assert_eq(_lock.target, boss)
	boss.global_position.z = -23.0
	await wait_physics_frames(3)
	assert_eq(_lock.target, boss, "keeps him at 23 m")
	boss.global_position.z = -27.0
	await wait_physics_frames(3)
	assert_false(_lock.is_locked(), "lets go at 27 m")


func test_only_a_clear_flick_changes_the_target() -> void:
	var first := _foe(0.0, 5.0)
	var second := _foe(25.0, 5.0)
	await wait_physics_frames(2)
	_lock.toggle()
	assert_eq(_lock.target, first)
	_slide(140.0, 6)
	assert_eq(_lock.target, first, "an ordinary move keeps it")
	await wait_seconds(0.6)
	_slide(260.0, 8)
	assert_eq(_lock.target, second)


func test_after_a_kill_it_takes_only_a_target_in_front() -> void:
	var first := _foe(0.0, 4.0)
	var behind := _foe(180.0, 3.0)
	var ahead := _foe(40.0, 8.0)
	await wait_physics_frames(2)
	_lock.toggle()
	assert_eq(_lock.target, first)
	first.hide()
	await wait_physics_frames(2)
	assert_eq(_lock.target, ahead, "not the nearer one behind")
	ahead.hide()
	_player.spring_arm_pivot.rotation.y = 0.0
	await wait_physics_frames(2)
	assert_false(_lock.is_locked())
	assert_true(is_instance_valid(behind))


func test_the_camera_holds_over_a_near_target_and_turns_at_a_limit() -> void:
	var foe := _foe(0.0, 5.0)
	await wait_physics_frames(2)
	_lock.toggle()
	var pivot := _player.spring_arm_pivot
	pivot.rotation.y = 0.0
	foe.global_position = Vector3(5.0, 0.5, 0.0)
	_lock.steer(0.1)
	assert_almost_eq(rad_to_deg(pivot.rotation.y), -27.0, 0.1, "270 degrees a second at most")
	foe.global_position = _player.global_position + Vector3(0.5, 0.0, 0.5)
	var held := pivot.rotation.y
	var tilt := _player.spring_arm.rotation.x
	_lock.steer(0.1)
	assert_eq(pivot.rotation.y, held)
	assert_eq(_player.spring_arm.rotation.x, tilt)

extends Node

const Tumble := preload("res://characters/enemies/boss/boss_tumble.gd")
const APART := 0.9
const ASIDE := 13.0
const ALONG := 6.0
const HOP := 1.6
const MERCY := 0.5
const ROOM := 1.2
const PART := 4.0

var _boss: ArenaBoss
var _through: Player

func _init(boss: ArenaBoss) -> void:
	_boss = boss
	process_physics_priority = -1

func _ready() -> void:
	_boss.hitbox.hit_landed.connect(_on_hit_landed)

func _physics_process(delta: float) -> void:
	if _runs():
		_let_through(_boss.get_player() as Player)
	elif _through != null:
		_part(delta)

func _runs() -> bool:
	var charge := _boss.state_machine.current_state
	if charge.name == &"Fog":
		return charge._running
	return charge.name == &"Charge" and charge._elapsed >= charge._brace and charge._elapsed < charge._run_end

func _let_through(player: Player) -> void:
	if player == null or _through != null:
		return
	_through = player
	_boss.add_collision_exception_with(player)
	player.add_collision_exception_with(_boss)

func _part(delta: float) -> void:
	if not is_instance_valid(_through):
		_through = null
		return
	var off := (_through.global_position - _boss.global_position) * Vector3(1.0, 0.0, 1.0)
	var left := APART - off.length()
	if left <= 0.0:
		_boss.remove_collision_exception_with(_through)
		_through.remove_collision_exception_with(_boss)
		_through = null
		return
	var way := off.normalized() if off.length() > 0.05 else _boss.global_basis.x
	var step := way * minf(left + 0.02, PART * delta)
	if _through.move_and_collide(step) != null:
		_boss.move_and_collide(-step)

func _on_hit_landed(_direction: Vector3, _killed: bool) -> void:
	var player := _boss.hitbox.last_hit.owner as Player
	if player == null or not _runs():
		return
	if player.state_machine.current_state.name == &"Hurt":
		_bowl_over(player)
	elif player.is_blocking:
		_boss.state_machine.current_state._end_run()

func _bowl_over(player: Player) -> void:
	var charge := _boss.state_machine.current_state
	var ahead: Vector3 = charge._way if charge.name == &"Fog" else charge._direction
	var side := ahead.cross(Vector3.UP)
	if (player.global_position - _boss.global_position).dot(side) < 0.0:
		side = -side
	if player.test_move(player.global_transform.translated(Vector3.UP * 0.1), side * ROOM) and not player.test_move(player.global_transform.translated(Vector3.UP * 0.1), -side * ROOM):
		side = -side
	player.velocity = side * ASIDE + ahead * ALONG + Vector3.UP * HOP
	player.hurtbox.spare(Tumble.TIME + MERCY)
	player.state_machine.current_state._time_left = Tumble.TIME
	player.anim_tree.set("parameters/Hurt/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	Tumble.on(player)

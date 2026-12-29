extends State

var _time_left: float = 0.0
var _pop_left: float = 0.0
var _popped: bool = false

func enter(_previous_state: State) -> void:
	_time_left = actor.death_linger
	_pop_left = actor.death_pop_delay
	_popped = false
	actor.velocity = Vector3.ZERO
	
func physics_update(delta: float) -> void:
	actor.apply_gravity(delta)
	actor.apply_movement(Vector3.ZERO, actor.walk_speed())
	actor.update_run_blend()
	actor.move_and_slide()
	if not _popped:
		_pop_left -= delta
		if _pop_left <= 0.0:
			_pop()
	_time_left -= delta
	
	if _can_respawn():
		actor.respawn()
		state_machine.change_state(&"Idle")

func exit() -> void:
	actor.armature.visible = true
	actor.armature.scale = Vector3.ONE * 0.01
	var tween := actor.create_tween()
	tween.tween_property(actor.armature, "scale", Vector3.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _pop() -> void:
	_popped = true
	actor.armature.visible = false
	DeathBurst.spawn(actor.get_parent(), actor.global_position + Vector3.UP * 0.5)

func _can_respawn() -> bool:
	var screen := get_tree().get_first_node_in_group(&"death_screen")
	if screen == null:
		return _time_left <= 0.0
	return screen.covered

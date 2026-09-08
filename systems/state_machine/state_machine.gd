class_name StateMachine
extends Node

signal state_changed(previous_state: State, new_state: State)

@export var initial_state: State
@export var print_state_changes: bool = false

var current_state: State
var _states: Dictionary = {}

func _ready() -> void:
	await owner.ready
	
	for child in get_children():
		if child is State:
			_states[child.name] = child
			child.actor = owner
			child.state_machine = self
	if initial_state == null and not _states.is_empty():
		initial_state = _states.values().front()
	assert(initial_state != null, "StateMachine needs at least one State child.")
	
	current_state = initial_state
	current_state.enter(null)
	if print_state_changes:
		print("%s: (start) -> %s" % [owner.name, current_state.name])

func _physics_process(delta: float) -> void:
	current_state.physics_update(delta)
	
func _unhandled_input(event: InputEvent) -> void:
	current_state.handle_input(event)
	
func change_state(state_name: StringName) -> void:
	var new_state: State = _states.get(state_name)
	if new_state == null:
		push_error("StateMachine: no child state named '%s'." % state_name)
		return
	if new_state == current_state:
		return
		
	var previous := current_state
	previous.exit()
	current_state = new_state
	current_state.enter(previous)
	
	state_changed.emit(previous, current_state)
	if print_state_changes:
		print("%s: %s -> %s" % [owner.name, previous.name, current_state.name])

class_name State
extends Node

var actor: CharacterBody3D
var state_machine: StateMachine

func enter(_previous_state: State) -> void:
	pass
	
func exit() -> void:
	pass
	
func physics_update(_delta: float) -> void:
	pass
	
func handle_input(_event: InputEvent) -> void:
	pass

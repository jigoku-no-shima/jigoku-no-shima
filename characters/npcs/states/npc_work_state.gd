## Walks from one piece of work to the next
extends State

var work: Node


func exit() -> void:
	work.stop_walking()


func physics_update(delta: float) -> void:
	work.walk(delta)

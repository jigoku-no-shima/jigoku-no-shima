## The front of the sleeping tree, where the hero can lay his hand on it
extends StaticBody3D

const SleepingTree := preload("res://characters/enemies/cedar/cedar_tree.gd")

@export var interact_prompt := "Press {key} to touch the bark"


func is_interactable() -> bool:
	return (get_parent() as SleepingTree).can_be_touched()


func start_dialogue(player: Player) -> void:
	(get_parent() as SleepingTree).touch(player)

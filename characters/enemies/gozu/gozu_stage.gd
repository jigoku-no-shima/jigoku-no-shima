## The hero is out of the picture while Gozu changes. His scene does not pause the game, so it says itself when it is over
extends "res://characters/enemies/boss/stage_player.gd"

static func take_out(of: Boss, spot: Vector3) -> Node:
	var stage := new()
	stage.boss = of
	stage.player = of.get_player() as Player
	stage.process_mode = Node.PROCESS_MODE_ALWAYS
	stage.player.add_child(stage)
	stage._calm()
	stage.put(spot)
	stage.player.hide()
	return stage

func put(spot: Vector3) -> void:
	player.global_position = spot
	face_boss()

func _process(_delta: float) -> void:
	player.hurtbox.spare(MERCY)
	if _shown:
		queue_free()

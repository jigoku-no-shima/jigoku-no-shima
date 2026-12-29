extends Node

const LOOK_EVERY := 15

@export var player: Player

var _ticks := 0


## Health does not come back by itself in a boss fight, or waiting would win it
func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks % LOOK_EVERY != 0:
		return
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		var boss := node as Boss
		if boss != null and boss.is_fighting() and boss.is_introduced() and boss.holds_player():
			player.stats.delay_mending()
			return

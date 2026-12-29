extends "res://characters/enemies/states/enemy_dead_state.gd"


func physics_update(delta: float) -> void:
	if _time_left <= delta:
		_time_left = INF
		(actor as MezuBoss).fade_away()
	super(delta)

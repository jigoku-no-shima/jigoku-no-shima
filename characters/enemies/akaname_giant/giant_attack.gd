class_name GiantAttack
extends BossAttack

enum Phase { ANY, TUB, BROKEN }

@export var phase: Phase = Phase.ANY
@export var cooldown: float = 0.0
@export var warning: float = 0.0
@export var more_hits: Array[Vector2] = []
@export var angles: PackedFloat32Array = []
@export var uses_tongue: bool = false
@export var strike_sound: AudioStream

func when(clip_time: float, pace: float) -> float:
	if warning <= 0.0:
		return clip_time / pace
	return clip_time * warning / hit_start if clip_time <= hit_start else warning + (clip_time - hit_start) / pace

func windows(pace: float) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for hit: Vector2 in [Vector2(hit_start, hit_end)] + more_hits:
		found.append(Vector2(when(hit.x, pace), when(hit.y, pace)))
	return found

func angle(index: int) -> float:
	return deg_to_rad(angles[index]) if index < angles.size() else 0.0

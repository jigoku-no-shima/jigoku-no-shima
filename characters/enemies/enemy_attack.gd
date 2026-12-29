class_name EnemyAttack
extends BossAttack

@export var weight: float = 1.0
@export var warning: float = 0.0
@export var landed_duration: float = 0.0
@export var dash_side: float = 0.0
@export var uses_tongue: bool = false
@export var unshaken: bool = false

@export_group("Leap")
@export var leap: float = 0.0
@export var leap_start: float = 0.0
@export var leap_end: float = 0.0
@export var leap_stop: float = 1.0
@export var leap_lift: float = 0.0

@export_group("Sound")
@export var warn_sound: AudioStream
@export var strike_sound: AudioStream

func when(clip_time: float) -> float:
	if warning <= 0.0:
		return clip_time / speed
	return clip_time * warning / hit_start if clip_time <= hit_start else warning + (clip_time - hit_start) / speed

func clip_time(elapsed: float) -> float:
	if warning <= 0.0:
		return elapsed * speed
	return elapsed * hit_start / warning if elapsed <= warning else hit_start + (elapsed - warning) * speed

func warning_pace() -> float:
	return speed if warning <= 0.0 else hit_start / warning

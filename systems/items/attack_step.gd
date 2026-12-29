class_name AttackStep
extends Resource

@export var anim: StringName = &"attack"
@export var duration: float = 0.46
@export var hit_start: float = 0.12
@export var hit_end: float = 0.3
@export_range(0.0, 1.0) var contact: float = 0.45
@export var chain_at: float = 0.0
@export var draw_time: float = 0.0
@export var thrust: bool = false
@export_enum("right", "left", "both") var hand: String = "right"
@export var slam: bool = false
@export var weight: float = 1.0

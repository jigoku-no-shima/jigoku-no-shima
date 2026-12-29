class_name SlashStyle
extends Resource

@export_group("Trail")
@export var core_color: Color = Color(1.0, 1.0, 1.0, 0.95)
@export var body_color: Color = Color(0.75, 0.85, 0.95, 0.6)
@export_range(0.0, 1.0) var fill: float = 0.6
@export_range(0.0, 1.0) var torn: float = 0.4
@export var linger: float = 0.12
@export var reach: float = 1.2
@export var width: float = 0.16
@export var ring: float = 0.0
@export var glow: float = 1.0

@export_group("Impact")
@export var spark_color: Color = Color(1.0, 0.85, 0.55)
@export var sparks: int = 12
@export var dust: int = 0
@export var flash_size: float = 0.6
@export var hit_stop: float = 0.05
@export var kick: float = 0.8

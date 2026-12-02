## Lighting and day/night cycle for the map, matching world.tscn.
## Sun, moon, and fireflies follow the player so they stay in view on the big map.
extends Node3D

@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var sun_mesh: MeshInstance3D = $SkyAnchor/Sun
@onready var moon_mesh: MeshInstance3D = $SkyAnchor/Moon
@onready var fireflies: GPUParticles3D = $SkyAnchor/Fireflies
@onready var timer: Timer = $DayNightTimer
@onready var sky_anchor: Node3D = $SkyAnchor
@onready var environment: Environment = $WorldEnvironment.environment

## Sky and ambient brightness at night. Lower is darker
@export_range(0.0, 1.0) var night_sky_energy: float = 0.3
## Sun light brightness at night. Lower is darker
@export_range(0.0, 1.0) var night_light_energy: float = 0.12

var phase := 0

func _ready() -> void:
	timer.timeout.connect(_on_day_night_timer_timeout)
	set_day()

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		sky_anchor.global_position = player.global_position

func _on_day_night_timer_timeout() -> void:
	phase = (phase + 1) % 4
	match phase:
		0:
			set_day()
		1:
			set_sunset()
		2:
			set_night()
		3:
			set_sunrise()

func set_day() -> void:
	_set_sky(1.0)
	sun_light.light_energy = 1.0
	sun_light.light_color = Color(1.0, 0.95, 0.8)
	sun_mesh.visible = true
	moon_mesh.visible = false
	fireflies.emitting = false

func set_sunset() -> void:
	_set_sky(0.6)
	sun_light.light_energy = 0.6
	sun_light.light_color = Color(1.0, 0.45, 0.2)
	sun_mesh.visible = true
	moon_mesh.visible = false
	fireflies.emitting = false

func set_night() -> void:
	_set_sky(night_sky_energy)
	sun_light.light_energy = night_light_energy
	sun_light.light_color = Color(0.25, 0.35, 0.6)
	sun_mesh.visible = false
	moon_mesh.visible = true
	fireflies.emitting = true

func set_sunrise() -> void:
	_set_sky(0.5)
	sun_light.light_energy = 0.5
	sun_light.light_color = Color(1.0, 0.65, 0.35)
	sun_mesh.visible = true
	moon_mesh.visible = true
	fireflies.emitting = false

## Dim the sky and the ambient light it gives off
func _set_sky(energy: float) -> void:
	environment.background_energy_multiplier = energy
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = energy

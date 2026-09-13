extends Node3D

@onready var sun_light = $DirectionalLight3D
@onready var sun_mesh = $MeshInstance3D
@onready var timer = $DayNightTimer

var is_day = true

func _ready():
	timer.timeout.connect(_on_day_night_timer_timeout)


func _on_day_night_timer_timeout():
	if is_day:
		set_night()
	else:
		set_day()

	is_day = !is_day


func set_day():
	sun_light.light_energy = 1.0
	sun_light.light_color = Color(1.0, 0.95, 0.8)

	sun_mesh.visible = true


func set_night():
	sun_light.light_energy = 0.15
	sun_light.light_color = Color(0.25, 0.35, 0.6)

	sun_mesh.visible = false

extends Node

@onready var sun_light = $DirectionalLight3D
@onready var sun_mesh = $Sun
@onready var timer = $DayNightTimer
@onready var moon_mesh = $Moon
@onready var fireflies = $Fireflies
@onready var normal_environment = $WorldEnvironment.environment
@onready var world_music = $WorldMusic
@onready var boss_music = $BossMusic

var phase = 0

func _ready():
	timer.timeout.connect(_on_day_night_timer_timeout)
	set_day()


func _on_day_night_timer_timeout():
	phase += 1

	if phase > 3:
		phase = 0

	if phase == 0:
		set_day()
	elif phase == 1:
		set_sunset()
	elif phase == 2:
		set_night()
	elif phase == 3:
		set_sunrise()


func set_day():
	sun_light.light_energy = 1.0
	sun_light.light_color = Color(1.0, 0.95, 0.8)

	sun_mesh.visible = true
	moon_mesh.visible = false
	fireflies.emitting = false


func set_sunset():
	sun_light.light_energy = 0.6
	sun_light.light_color = Color(1.0, 0.45, 0.2)

	sun_mesh.visible = true
	moon_mesh.visible = false
	fireflies.emitting = false


func set_night():
	sun_light.light_energy = 0.15
	sun_light.light_color = Color(0.25, 0.35, 0.6)

	sun_mesh.visible = false
	moon_mesh.visible = true
	fireflies.emitting = true


func set_sunrise():
	sun_light.light_energy = 0.5
	sun_light.light_color = Color(1.0, 0.65, 0.35)

	sun_mesh.visible = true
	moon_mesh.visible = true
	fireflies.emitting = false


func _on_boss_trigger_room_body_entered(body: Node3D) -> void:
	if body.name == "character1":
		$WorldEnvironment.environment = $BossEnvironment.environment
		$DirectionalLight3D.visible = false
		$BossLight.visible = true
		world_music.stop()
		boss_music.play()


func _on_boss_trigger_room_body_exited(body: Node3D) -> void:
	if body.name == "character1":
		$WorldEnvironment.environment = normal_environment
		$DirectionalLight3D.visible = true
		$BossLight.visible = false
		boss_music.stop()
		world_music.play()


func _on_kill_floor_body_entered(body: Node3D) -> void:
	if body is CarryItem:
		body.return_home.call_deferred()
		return
	var stats := body.get_node_or_null(^"StatsComponent") as StatsComponent
	if stats != null:
		stats.take_damage.call_deferred(stats.current_health)

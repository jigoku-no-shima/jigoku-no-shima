extends CanvasLayer

@onready var health_bar: ProgressBar = $Margin/Bars/HealthBar
@onready var stamina_bar: ProgressBar = $Margin/Bars/StaminaBar
@onready var health_value: Label = $Margin/Bars/HealthBar/Value
@onready var stamina_value: Label = $Margin/Bars/StaminaBar/Value
@onready var mission_tracker: Control = $MissionTracker
@onready var mission_title: Label = $MissionTracker/Lines/Title
@onready var mission_objective: Label = $MissionTracker/Lines/Objective

var _stats: StatsComponent

func _ready() -> void:
	Missions.changed.connect(_on_missions_changed)
	_on_missions_changed()
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		hide()
		return
	_stats = player.stats
	_stats.health_changed.connect(_on_health_changed)
	_stats.stamina_changed.connect(_on_stamina_changed)
	_on_health_changed(_stats.current_health, _stats.get_stat(StatNames.MAX_HEALTH))
	_on_stamina_changed(_stats.current_stamina, _stats.get_stat(StatNames.MAX_STAMINA))
	
func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_value.text = "%d / %d" % [roundi(current), roundi(maximum)]

func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
	stamina_value.text = "%d / %d" % [roundi(current), roundi(maximum)]
	
func _on_missions_changed() -> void:
	var active := Missions.active()
	mission_tracker.visible = not active.is_empty()
	if active.is_empty():
		return
	var mission := Missions.get_mission(active[0])
	mission_title.text = mission.title
	mission_objective.text = "> %s" % mission.objective

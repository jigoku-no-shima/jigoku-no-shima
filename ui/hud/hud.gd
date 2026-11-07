extends CanvasLayer

## Seconds reward line stays before fading
const REWARD_HOLD := 2.0
const REWARD_FADE := 0.5

@onready var health_bar: ProgressBar = $Margin/Bars/HealthBar
@onready var stamina_bar: ProgressBar = $Margin/Bars/StaminaBar
@onready var health_value: Label = $Margin/Bars/HealthBar/Value
@onready var stamina_value: Label = $Margin/Bars/StaminaBar/Value
@onready var mission_tracker: Control = $MissionTracker
@onready var mission_title: Label = $MissionTracker/Lines/Title
@onready var mission_objective: Label = $MissionTracker/Lines/Objective
@onready var coin_value: Label = $Coins/Lines/Balance/Value
@onready var reward_line: Label = $Coins/Lines/Reward

var _stats: StatsComponent
var _reward_tween: Tween

func _ready() -> void:
	add_to_group(&"hud")
	Money.balance_changed.connect(_on_balance_changed)
	_on_balance_changed(Money.balance)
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
	mission_title.text = Missions.get_mission(active[0]).title
	mission_objective.text = "> %s" % Missions.current_step(active[0]).text

func _on_balance_changed(balance: int) -> void:
	coin_value.text = str(balance)

## Show what a kill paid. Empty id means no drop
func show_reward(coins: int, item_id: StringName, kept: bool) -> void:
	var parts := PackedStringArray()
	if coins > 0:
		parts.append("+%d coins" % coins)
	if item_id != &"":
		var item_name := Items.get_item(item_id).display_name
		parts.append("+1 %s" % item_name if kept else "Bag full, lost %s" % item_name)
	if parts.is_empty():
		return
	reward_line.text = "   ".join(parts)
	reward_line.modulate.a = 1.0
	if _reward_tween != null:
		_reward_tween.kill()
	_reward_tween = create_tween()
	_reward_tween.tween_interval(REWARD_HOLD)
	_reward_tween.tween_property(reward_line, "modulate:a", 0.0, REWARD_FADE)

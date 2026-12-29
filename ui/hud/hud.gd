extends CanvasLayer

## Seconds each reward line stays before fading
const REWARD_HOLD := 2.0
const REWARD_FADE := 0.5
const MAX_REWARD_LINES := 4
const BANNER_FADE := 0.4
const BANNER_HOLD := 3.0
const BEATS := 5
const BEAT_SECONDS := 0.95

@export var item_sound: AudioStream
@export var low_sound: AudioStream

@onready var health_bar: StatBar = $Margin/Bars/HealthBar
@onready var stamina_bar: StatBar = $Margin/Bars/StaminaBar
@onready var health_value: Label = $Margin/Bars/HealthBar/Value
@onready var stamina_value: Label = $Margin/Bars/StaminaBar/Value
@onready var _coin_gain: Control = $Coins/Lines/Gain
@onready var _reward_template: Label = $Coins/Lines/Reward
@onready var _banner: Label = $Banner

var _stats: StatsComponent
var _reward_lines: Array[Label] = []
var _banner_tween: Tween
var _item_audio := AudioStreamPlayer.new()
var _low_audio := AudioStreamPlayer.new()
var _beating: Tween
var _last_share := 0.0

func _ready() -> void:
	add_to_group(&"hud")
	_item_audio.bus = &"SFX"
	_item_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_item_audio)
	_low_audio.bus = &"SFX"
	_low_audio.stream = low_sound
	add_child(_low_audio)
	_reward_template.hide()
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		hide()
		return
	_stats = player.stats
	_show_bars.call_deferred()

func _show_bars() -> void:
	_on_health_changed(_stats.current_health, _stats.get_stat(StatNames.MAX_HEALTH))
	_on_stamina_changed(_stats.current_stamina, _stats.get_stat(StatNames.MAX_STAMINA))
	_stats.health_changed.connect(_on_health_changed)
	_stats.stamina_changed.connect(_on_stamina_changed)
	
func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.mending = _stats.is_mending()
	health_bar.set_values(current, maximum)
	health_value.text = "%d / %d" % [roundi(current), roundi(maximum)]
	var low := current > 0.0 and current <= maximum * StatBar.LOW
	var hurt := current / maximum < _last_share - StatBar.SAME
	if _beating != null and (not low or hurt):
		_beating.kill()
	if low and hurt:
		_beating = create_tween().set_loops(BEATS)
		_beating.tween_interval(BEAT_SECONDS)
		_beating.tween_callback(_low_audio.play)
	_last_share = current / maximum

func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.set_values(current, maximum)
	stamina_value.text = "%d / %d" % [roundi(current), roundi(maximum)]
	
## Show what a kill dropped. Empty id means no drop. Its coins show as the coin counter's drop
func show_reward(_coins: int, item_id: StringName, kept: bool) -> void:
	var parts := PackedStringArray()
	if Items.exists(item_id):
		var item_name := Items.get_item(item_id).display_name
		parts.append("+1 %s" % item_name if kept else "Inventory full, lost %s" % item_name)
	if parts.is_empty():
		return
	if kept:
		play_item_sound()
	say("   ".join(parts))

func play_item_sound() -> void:
	if item_sound == null:
		return
	_item_audio.stream = item_sound
	_item_audio.play()

func say_later(text: String, with_sound: bool) -> void:
	await get_tree().process_frame
	while is_inside_tree() and not Missions.is_processing():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if with_sound:
		play_item_sound()
	say(text)

func say(text: String) -> void:
	var line := _reward_template.duplicate() as Label
	line.text = text
	line.show()
	var lines := _reward_template.get_parent()
	lines.add_child(line)
	# Under the coin counter's +N, newest first
	lines.move_child(line, _coin_gain.get_index() + 1)
	_reward_lines.push_front(line)
	while _reward_lines.size() > MAX_REWARD_LINES:
		_reward_lines.pop_back().queue_free()
	var tween := line.create_tween()
	tween.tween_interval(REWARD_HOLD)
	tween.tween_property(line, "modulate:a", 0.0, REWARD_FADE)
	tween.tween_callback(_drop_reward_line.bind(line))

func announce(text: String) -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.text = text
	_banner.modulate.a = 0.0
	_banner.show()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_property(_banner, ^"modulate:a", 1.0, BANNER_FADE)
	_banner_tween.tween_interval(BANNER_HOLD)
	_banner_tween.tween_property(_banner, ^"modulate:a", 0.0, BANNER_FADE)
	_banner_tween.tween_callback(_banner.hide)

func reward_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for line in _reward_lines:
		texts.append(line.text)
	return texts

func _drop_reward_line(line: Label) -> void:
	_reward_lines.erase(line)
	line.queue_free()

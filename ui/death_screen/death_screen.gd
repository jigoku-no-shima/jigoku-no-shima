extends CanvasLayer

const SHRINE_TEXT := "You return to the last shrine you prayed at"
const SHORE_TEXT := "You return to the shore"

const WORDS_FROM := 0.6
## Seconds the brush ring takes to go round
const RING_TIME := 0.9

@export var beat_seconds: float = 1.5
@export var fade_in_seconds: float = 0.7
@export var button_delay: float = 0.6
@export var button_fade_seconds: float = 0.3
@export var fade_out_seconds: float = 0.6

var covered := false

@onready var _screen: Control = $Screen
@onready var _dark: ColorRect = $Screen/Dark
@onready var _column: Control = $Screen/Column
@onready var _coins: Label = $Screen/Column/Coins
@onready var _place: Label = $Screen/Column/Place
@onready var _wake: Button = $Screen/Column/WakeUp

var _player: Player
var _showing := false
var _waiting := false
var _time := 0.0
var _button_at := INF
var _out_at := INF
var _mouse_mode_before: Input.MouseMode

func _ready() -> void:
	_screen.hide()
	_dark.resized.connect(_fit_ink)
	_fit_ink()
	_wake.focus_mode = Control.FOCUS_NONE
	_wake.pressed.connect(_on_wake_pressed)
	_hook.call_deferred()

func _fit_ink() -> void:
	_set_ink(&"size", _dark.size)

func _set_ink(part: StringName, value: Variant) -> void:
	(_dark.material as ShaderMaterial).set_shader_parameter(part, value)

func _hook() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return
	_player.stats.died.connect(_on_died)
	_player.respawned.connect(_on_respawned)

func _on_died() -> void:
	_showing = true
	covered = false
	_time = 0.0
	_button_at = INF
	_out_at = INF
	var lost := _player.last_coin_loss
	_coins.text = "Lost %d coin%s" % [lost, "" if lost == 1 else "s"]
	_coins.visible = lost > 0
	_place.text = SHRINE_TEXT if _player.has_checkpoint() else SHORE_TEXT
	_show_ink(0.0)
	_wake.modulate.a = 0.0
	_screen.show()

## Ink runs in from the edges until nothing shows, with the words on it
func _show_ink(alpha: float) -> void:
	_set_ink(&"cover", alpha)
	_column.modulate.a = smoothstep(WORDS_FROM, 1.0, alpha)

func _on_respawned() -> void:
	if not _showing:
		return
	_button_at = _time + button_delay
	_player.hurtbox.ignores_hits = true
	_player.enter_dialogue.call_deferred()

func _input(event: InputEvent) -> void:
	if _waiting:
		MenuFocus.on_input(event, get_viewport())
	elif _showing and not get_tree().paused and not event.is_action(&"pause"):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if _waiting:
		MenuFocus.on_unhandled_input(event, _screen)

func _process(delta: float) -> void:
	if not _showing or (get_tree().paused and not _waiting):
		return
	_time += delta
	var alpha := clampf((_time - beat_seconds) / fade_in_seconds, 0.0, 1.0)
	if _time >= _out_at:
		alpha = clampf(1.0 - (_time - _out_at) / fade_out_seconds, 0.0, 1.0)
	covered = alpha >= 1.0
	_show_ink(alpha)
	_set_ink(&"ring", smoothstep(0.0, 1.0, (_time - beat_seconds - fade_in_seconds * WORDS_FROM) / RING_TIME))
	_wake.modulate.a = clampf((_time - _button_at) / button_fade_seconds, 0.0, 1.0)
	if _time >= _button_at and not _waiting and is_inf(_out_at):
		_wait()
	elif alpha <= 0.0 and _time >= _out_at:
		_finish()

func _wait() -> void:
	_waiting = true
	_mouse_mode_before = Input.get_mouse_mode()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true
	_wake.focus_mode = Control.FOCUS_ALL
	_wake.grab_focus()

func _on_wake_pressed() -> void:
	if not _waiting:
		return
	_waiting = false
	_out_at = _time
	_wake.focus_mode = Control.FOCUS_NONE
	Input.set_mouse_mode(_mouse_mode_before)
	get_tree().paused = false

func _finish() -> void:
	_showing = false
	_screen.hide()
	_player.hurtbox.ignores_hits = false
	_player.exit_dialogue()

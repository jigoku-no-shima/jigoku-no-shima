## Show Saving, Saved, or Save failed beside a diamond, then fade
class_name SaveStatus
extends PanelContainer

const TURN_TIME := 0.8
const MIN_SAVING_TIME := 0.5
const SETTLE_TIME := 0.3
const BRIGHTEN_TIME := 0.25
const CROSS_FADE_TIME := 0.2
const FADE_TIME := 0.5
const DIAMOND_DIM := 0.7

## Seconds Saved stays before fading
@export var saved_hold_time := 1.5

@onready var _diamond: Control = $Row/Diamond
# In plain parent, since containers reset child rotation
@onready var _icon: TextureRect = $Row/Diamond/Icon
@onready var _saving_text: Label = $Row/Words/Saving
@onready var _result_text: Label = $Row/Words/Result

var _tween: Tween
## Bumped by every new status, so older saves leave it alone
var _run := 0
var _busy := false
var _saving_since := 0

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	_icon.rotation += TAU / TURN_TIME * delta

## True from Saving until Saved fades or another status replaces it
func is_busy() -> bool:
	return _busy

## Show Saving with diamond spinning. Returns its run number
func show_saving() -> int:
	clear()
	_busy = true
	_saving_since = Time.get_ticks_msec()
	# Square looks same every quarter turn, so this never jumps
	_icon.rotation = fmod(_icon.rotation, PI / 2)
	_icon.self_modulate.a = DIAMOND_DIM
	_diamond.show()
	_saving_text.modulate.a = 1.0
	_result_text.text = "Saved"
	modulate.a = 1.0
	set_process(true)
	return _run

## Wait until frame showing status is drawn
func wait_drawn() -> void:
	# Grab tree first, since caller can leave tree between frames
	var tree := get_tree()
	# Frame reads input then draws, so second wait comes after Saving is drawn
	await tree.process_frame
	await tree.process_frame

## Show result once Saving showed long enough. Nothing if run was replaced
func show_result(run: int, ok: bool) -> void:
	if run != _run:
		return
	var left := MIN_SAVING_TIME - (Time.get_ticks_msec() - _saving_since) / 1000.0
	_tween = create_tween()
	_tween.tween_interval(maxf(left, 0.0))
	_tween.tween_callback(_show_saved if ok else show_failed)

## Show Save failed. No diamond, since it means done
func show_failed() -> void:
	clear()
	_diamond.hide()
	_result_text.text = "Save failed"
	_result_text.modulate.a = 1.0
	modulate.a = 1.0

## Hide status and stop whatever it was showing
func clear() -> void:
	_run += 1
	if _tween:
		_tween.kill()
	_busy = false
	set_process(false)
	modulate.a = 0.0
	_saving_text.modulate.a = 0.0
	_result_text.modulate.a = 0.0

## Ease diamond to rest as Saving turns to Saved, hold, fade, then clear
func _show_saved() -> void:
	set_process(false)
	_tween = create_tween().set_parallel()
	_tween.tween_property(_icon, "rotation", _rest_angle(), SETTLE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_icon, "self_modulate:a", 1.0, BRIGHTEN_TIME)
	_tween.tween_property(_saving_text, "modulate:a", 0.0, CROSS_FADE_TIME)
	_tween.tween_property(_result_text, "modulate:a", 1.0, CROSS_FADE_TIME)
	# Hold counts from swap start, so settle and cross-fade run inside it
	_tween.tween_interval(saved_hold_time)
	_tween.chain().tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.chain().tween_callback(clear)

## Find next quarter turn at least 30 degrees on, so diamond never stops dead
func _rest_angle() -> float:
	return ceilf((_icon.rotation + PI / 6) / (PI / 2)) * (PI / 2)

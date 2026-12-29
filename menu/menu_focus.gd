## Highlight only after a key or button press. Mouse movement clears it
class_name MenuFocus
extends RefCounted

## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]

const OPEN_TIME := 0.3
const OPEN_RISE := 14.0

# Pointer's screen spot at last event, since moving windows send motion too
static var _pointer := Vector2.INF

## Mouse moved on screen? Drop highlight. Call from _input, key presses included
static func on_input(event: InputEvent, viewport: Viewport) -> void:
	var motion := event as InputEventMouseMotion
	# Key or button? Note pointer spot, since it may move window
	if motion == null:
		_pointer = Vector2(DisplayServer.mouse_get_position())
		return
	# No movement? Not player input, so keep highlight
	if motion.screen_relative == Vector2.ZERO:
		return
	if motion.button_mask != 0:
		return
	# Same screen spot? Window moved, not pointer, so keep highlight
	var spot := (Vector2(viewport.get_window().position) + viewport.get_screen_transform() * motion.position).round()
	if spot == _pointer:
		return
	_pointer = spot
	if viewport.gui_get_focus_owner() != null:
		viewport.gui_release_focus()

## Highlight panel's first control on first key or button press
static func on_unhandled_input(event: InputEvent, panel: Control) -> void:
	if panel.get_viewport().gui_get_focus_owner() != null or not NAV_ACTIONS.any(event.is_action_pressed):
		return
	var first := panel.find_next_valid_focus()
	if first != null and panel.is_ancestor_of(first): # Nothing focusable in the panel? Leave it
		first.grab_focus()

## Enable or disable button. Drop focus too, or keys still land on it
static func set_enabled(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

static func play_open(running: Tween, screen: Control, body: Control) -> Tween:
	if running:
		running.kill()
	screen.modulate.a = 0.0
	body.offset_transform_enabled = true
	body.offset_transform_position = Vector2(0, OPEN_RISE)
	var tween := screen.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(screen, ^"modulate:a", 1.0, OPEN_TIME * 0.6)
	tween.tween_property(body, ^"offset_transform_position", Vector2.ZERO, OPEN_TIME)
	return tween

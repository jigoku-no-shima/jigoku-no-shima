## Highlight only after a key or button press. Mouse movement clears it
class_name MenuFocus
extends RefCounted

## Keys that mean the player is on keyboard or controller
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]

## Mouse moved? Drop the highlight. Call from _input
static func on_input(event: InputEvent, viewport: Viewport) -> void:
	var motion := event as InputEventMouseMotion
	# No movement? Not player input, so keep highlight
	if motion == null or motion.screen_relative == Vector2.ZERO:
		return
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

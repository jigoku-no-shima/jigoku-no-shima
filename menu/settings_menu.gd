class_name SettingsMenu
extends Control

signal closed

func _ready() -> void:
	$Back.pressed.connect(_on_back_pressed)

func _on_back_pressed() -> void:
	hide()
	closed.emit()

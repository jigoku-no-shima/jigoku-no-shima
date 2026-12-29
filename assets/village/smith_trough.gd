## Stirs the water when a hot blade goes in, seen by the steam it starts
extends Node3D

const CALM := 10.0

@export var water: ShaderMaterial

var _steaming := false

@onready var _steam: GPUParticles3D = $Steam
@onready var _drops: GPUParticles3D = $Drops


func _ready() -> void:
	water.set_shader_parameter(&"dip_age", CALM)
	$Watch.timeout.connect(_look_for_steam)


func _look_for_steam() -> void:
	if _steam.emitting and not _steaming:
		_drops.restart()
		create_tween().tween_property(water, ^"shader_parameter/dip_age", CALM, CALM).from(0.0)
	_steaming = _steam.emitting

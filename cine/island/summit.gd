extends Node3D

signal changed

const PUFFS := 84
const EMBERS := 40
const LIGHT := 8.0

@export_range(0.0, 1.0) var glow := 0.0:
	set(value):
		glow = value
		if is_node_ready():
			_apply()
			changed.emit()

var _time := 0.0

@onready var _smoke: MultiMeshInstance3D = $Smoke
@onready var _embers: MultiMeshInstance3D = $Embers
@onready var _halo: MeshInstance3D = $Halo
@onready var _light: OmniLight3D = $Light
@onready var _lava: Array[MeshInstance3D] = [$Moat, $Fissure]


func _ready() -> void:
	_fill(_smoke.multimesh, PUFFS)
	_fill(_embers.multimesh, EMBERS)
	_apply()


func seek(t: float) -> void:
	_time = t
	_apply()


func power() -> float:
	return glow * (0.92 + 0.05 * sin(_time * 2.1) + 0.04 * sin(_time * 5.7 + 1.0))


func _fill(many: MultiMesh, count: int) -> void:
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)


func _apply() -> void:
	var now := power()
	_halo.visible = glow > 0.0
	_halo.set_instance_shader_parameter(&"strength", now)
	_embers.visible = glow > 0.0
	_embers.set_instance_shader_parameter(&"strength", now)
	_embers.set_instance_shader_parameter(&"clock", _time)
	_light.visible = glow > 0.0
	_light.light_energy = LIGHT * now
	for part: MeshInstance3D in _lava:
		_burn(part.material_override, now)
	_burn(_smoke.material_override, now)


func _burn(material: ShaderMaterial, now: float) -> void:
	material.set_shader_parameter(&"glow", now)
	material.set_shader_parameter(&"clock", _time)

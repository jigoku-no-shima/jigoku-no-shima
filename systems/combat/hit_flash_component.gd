class_name HitFlashComponent
extends Node

@export var hurtbox: HurtboxComponent
@export var flash_duration: float = 0.08
@export var flash_color: Color = Color.WHITE

var _white: StandardMaterial3D
var _flash_count: int = 0

func _ready() -> void:
	_white = StandardMaterial3D.new()
	_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_white.albedo_color = flash_color
	if flash_color.a < 1.0:
		_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hurtbox.hit_received.connect(_on_hit_received)

func _on_hit_received(_damage: float) -> void:
	flash()

func flash() -> void:
	var meshes := owner.find_children("*", "MeshInstance3D", true, false)
	for mesh in meshes:
		mesh.material_overlay = _white
	_flash_count += 1
	var this_flash := _flash_count
	await get_tree().create_timer(flash_duration).timeout
	if this_flash != _flash_count:
		return
	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = null

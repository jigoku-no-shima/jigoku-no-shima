extends "res://levels/map/fade_cover.gd"

const FLAMES := preload("res://ui/travel/spirit_fade.gdshader")


func _init() -> void:
	super()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flames := ShaderMaterial.new()
	flames.shader = FLAMES
	_cover.material = flames

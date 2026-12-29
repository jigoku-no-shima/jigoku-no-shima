## The boss a borrowed move comes from stands behind Enma for a moment as the move starts,
## and makes the same move with him.
extends Node3D

const LOOK := preload("res://characters/enemies/enma/enma_ghost.gdshader")
const BEHIND := Vector3(0.0, 0.0, 2.3)
const COMES := 0.35
const GOES := 0.5
const TALL := 7.6
const BOSSES := {
	&"cage": {"model": preload("res://assets/cave/gozu.glb"), "clip": &"whirl", "pace": 0.85, "size": 3.3, "stays": 1.5, "without": [&"gate_seal", &"kanabo"]},
	&"spear": {"model": preload("res://assets/pass/mezu.glb"), "clip": &"attackScratch", "pace": 0.42, "size": 3.3, "stays": 1.6, "without": []},
	&"roots": {"model": preload("res://assets/forest/cedar_spirit.glb"), "clip": &"plant", "pace": 1.0, "size": 2.6, "stays": 1.5, "without": []},
}

var _ghosts: Dictionary[StringName, Node3D] = {}
var _looks: Dictionary[StringName, ShaderMaterial] = {}
var _shown: StringName = &""
var _tween: Tween


func _ready() -> void:
	for id: StringName in BOSSES:
		var ghost: Node3D = BOSSES[id]["model"].instantiate()
		var look := ShaderMaterial.new()
		look.shader = LOOK
		look.set_shader_parameter(&"tall", TALL)
		for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = look
			mesh.layers = EnmaBoss.BODY_LAYER
			mesh.add_to_group(HitFlashComponent.NO_FLASH)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visible = mesh.name not in BOSSES[id]["without"]
		ghost.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * float(BOSSES[id]["size"])), BEHIND)
		ghost.hide()
		add_child(ghost)
		_ghosts[id] = ghost
		_looks[id] = look


func call_up(id: StringName) -> void:
	_send_away()
	if not _ghosts.has(id):
		return
	_shown = id
	var ghost := _ghosts[id]
	var look := _looks[id]
	look.set_shader_parameter(&"foot", global_position.y)
	_fade(0.0, look)
	ghost.show()
	var clips: AnimationPlayer = ghost.find_child("AnimationPlayer", true, false)
	clips.stop()
	clips.play(BOSSES[id]["clip"], 0.0, BOSSES[id]["pace"])
	_tween = create_tween()
	_tween.tween_method(_fade.bind(look), 0.0, 1.0, COMES)
	_tween.tween_method(_fade.bind(look), 1.0, 0.0, GOES).set_delay(float(BOSSES[id]["stays"]) - COMES - GOES)
	_tween.tween_callback(_send_away)


func let_go() -> void:
	if _shown == &"":
		return
	var look := _looks[_shown]
	_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_fade.bind(look), float(look.get_shader_parameter(&"shown")), 0.0, 0.2)
	_tween.tween_callback(_send_away)


func _fade(amount: float, look: ShaderMaterial) -> void:
	look.set_shader_parameter(&"shown", amount)


func _send_away() -> void:
	if _tween != null:
		_tween.kill()
	if _shown != &"":
		_ghosts[_shown].hide()
	_shown = &""

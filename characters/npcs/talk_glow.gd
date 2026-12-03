## Soft white outline around an NPC while a mission step is to talk to them.
## Fades in when such a step becomes current, and fades away once the player starts talking.
## NPC adds one for itself unless its mission_glow is off.
##
## The outline is a copy of each body mesh, pushed out along smoothed normals and drawn
## back faces only, so a thin rim shows around the silhouette. The models are flat shaded,
## and their own split normals would tear the rim apart at every hard edge.
class_name TalkGlow
extends Node

const GLOW_SHADER := preload("res://characters/npcs/talk_glow.gdshader")
## Outline opacity when fully shown; a little see-through so it reads as a soft glow
const MAX_STRENGTH := 0.85
const FADE_IN := 0.8
const FADE_OUT := 0.6
## Vertices closer than this share one smoothed normal
const WELD := 0.0001
## Where a source mesh keeps its outline copy, so NPCs sharing a model share one
const OUTLINE_META := &"talk_outline"

var npc_id: StringName = &""
var _material: ShaderMaterial
var _tween: Tween
var _strength: float = 0.0
var _faded_for_talk: bool = false

func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = GLOW_SHADER
	_material.set_shader_parameter(&"strength", 0.0)
	for node in get_parent().find_children("*", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		if body.mesh != null and body.is_visible_in_tree():
			_add_outline(body)
	Missions.changed.connect(refresh)
	refresh.call_deferred()

## True while a current mission step is to talk to this NPC
func is_wanted() -> bool:
	if npc_id == &"":
		return false
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step != null and step.kind == MissionStep.Kind.TALK and step.target == npc_id:
			return true
	return false

## Fades the outline away as the player starts talking
func talk_started() -> void:
	_faded_for_talk = true
	_fade_to(0.0, FADE_OUT)

## Called when a conversation ends: shows again only if there is still something to say
func talk_ended() -> void:
	_faded_for_talk = false
	refresh()

func refresh() -> void:
	if _faded_for_talk:
		return
	_fade_to(MAX_STRENGTH if is_wanted() else 0.0, FADE_IN)

func get_strength() -> float:
	return _strength

func _fade_to(target: float, seconds: float) -> void:
	if is_equal_approx(target, _strength) and (_tween == null or not _tween.is_running()):
		return
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	# Conversations pause the game, and the fade should still play while talking
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_method(_set_strength, _strength, target, seconds)

func _set_strength(value: float) -> void:
	_strength = value
	_material.set_shader_parameter(&"strength", value)

## Adds the outline copy next to a body mesh, following the same skeleton
func _add_outline(body: MeshInstance3D) -> void:
	var outline := MeshInstance3D.new()
	outline.name = StringName("%sOutline" % body.name)
	outline.mesh = _outline_mesh(body.mesh)
	outline.skin = body.skin
	outline.material_override = _material
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.transform = body.transform
	body.get_parent().add_child(outline)
	if not body.skeleton.is_empty():
		outline.skeleton = outline.get_path_to(body.get_node(body.skeleton))

static func _outline_mesh(source: Mesh) -> Mesh:
	if source.has_meta(OUTLINE_META):
		return source.get_meta(OUTLINE_META)
	var built := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var sums: Dictionary = {}
		for i in points.size():
			var key := (points[i] / WELD).round()
			sums[key] = sums.get(key, Vector3.ZERO) + normals[i]
		for i in points.size():
			normals[i] = (sums[(points[i] / WELD).round()] as Vector3).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
		# Only position, normal and skinning matter for the outline
		arrays[Mesh.ARRAY_TANGENT] = null
		var flags: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		built.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, flags)
	source.set_meta(OUTLINE_META, built)
	return built

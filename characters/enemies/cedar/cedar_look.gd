extends Node

const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const HEART := preload("res://characters/enemies/cedar/cedar_heart.gdshader")
const HOLLOW := preload("res://characters/enemies/cedar/cedar_hollow.gdshader")
const HEART_MODEL := preload("res://assets/forest/cedar_heart.glb")
const SLOWEST_BEAT := 0.7
const FASTEST_BEAT := 1.7
const RootShape := preload("res://characters/enemies/cedar/root_shape.gd")
const BARK := preload("res://assets/forest/cedar_spirit_cedar_spirit_bark.png")
const BOUGHS := preload("res://assets/forest/cedar_boughs.glb")
const SKIN := preload("res://assets/forest/cedar_spirit_skin.tres")
const GROWN_BY := {"Foot": 0.0, "Hips": 0.05, "Arm": 0.2, "ForeArm": 0.28, "Hand": 0.34, "Spine2": 0.42, "Head": 0.45}
const BODY_LAYER := 2
const OPEN_TURN := deg_to_rad(42.0)
const OPEN_OUT := 0.075
const HeldThing := preload("res://characters/player/held_thing.gd")
const BITTEN := preload("res://assets/3dMesh/tree_sap_bitten.glb")
## Jar as the hero sets it on his open fingers, and as he holds it, seen from his right hand
const SAP_LAID := Transform3D(Vector3(0.2963, -0.1095, 0.5185), Vector3(0.4920, -0.1639, -0.3158), Vector3(0.1969, 0.5743, 0.0087), Vector3(-0.0182, 0.4203, -0.0488))
const SAP_AT := Transform3D(Vector3(0.2963, -0.1095, 0.5185), Vector3(0.4920, -0.1639, -0.3158), Vector3(0.1969, 0.5743, 0.0087), Vector3(0.0580, 0.2895, -0.0275))
const SAP_TIPS := Transform3D(Vector3(-0.1243, 0.9004, 0.0578), Vector3(-0.8028, -0.0838, -0.4219), Vector3(-0.4118, -0.1085, 0.8051), Vector3(-0.0052, 0.3749, -0.1784))
const SAP_FIST := Transform3D(Vector3(-0.1243, 0.9004, 0.0578), Vector3(-0.8028, -0.0838, -0.4219), Vector3(-0.4118, -0.1085, 0.8051), Vector3(-0.0134, 0.2425, -0.1042))
const SQUASHED := Vector3(0.5, 0.75, 0.5)
const HOLLOW_OPEN := 0.6
const SLEEP_LIGHT := 0.75
const DRY := 0.32
const ASLEEP := &"settle"
const SMALL_HEART := 0.62
const SPIKES: Array[Array] = [
	[&"mixamorig_Spine2", Vector3(0.42, 2.38, -0.12), Vector3(0.55, 0.85, -0.35), 0.62, 0.075],
	[&"mixamorig_Spine2", Vector3(-0.49, 2.38, -0.12), Vector3(-0.55, 0.85, -0.35), 0.62, 0.075],
	[&"mixamorig_Spine2", Vector3(0.24, 2.36, -0.3), Vector3(0.25, 0.8, -0.7), 0.6, 0.08],
	[&"mixamorig_Spine2", Vector3(-0.31, 2.36, -0.3), Vector3(-0.25, 0.8, -0.7), 0.6, 0.08],
	[&"mixamorig_Spine2", Vector3(-0.035, 2.2, -0.38), Vector3(0.05, 0.45, -1.0), 0.6, 0.08],
	[&"mixamorig_Spine2", Vector3(0.3, 2.0, -0.38), Vector3(0.3, 0.35, -1.0), 0.5, 0.07],
	[&"mixamorig_Spine2", Vector3(-0.37, 2.0, -0.38), Vector3(-0.3, 0.35, -1.0), 0.5, 0.07],
	[&"mixamorig_LeftArm", Vector3(0.58, 2.2, -0.05), Vector3(1.0, 0.6, 0.0), 0.6, 0.07],
	[&"mixamorig_LeftArm", Vector3(0.64, 1.98, -0.1), Vector3(1.0, 0.25, -0.2), 0.52, 0.06],
	[&"mixamorig_RightArm", Vector3(-0.65, 2.2, -0.05), Vector3(-1.0, 0.6, 0.0), 0.6, 0.07],
	[&"mixamorig_RightArm", Vector3(-0.71, 1.98, -0.1), Vector3(-1.0, 0.25, -0.2), 0.52, 0.06],
	[&"mixamorig_LeftForeArm", Vector3(0.7, 1.66, -0.05), Vector3(1.0, 0.35, -0.4), 0.34, 0.05],
	[&"mixamorig_RightForeArm", Vector3(-0.77, 1.66, -0.05), Vector3(-1.0, 0.35, -0.4), 0.34, 0.05],
]

var open: float = 0.0: set = _set_open
var wither: float = 0.0: set = _set_wither
var beat_rate: float = 0.0
var flare: float = 0.0

var _tween: Tween
var _skeleton: Skeleton3D
var _body: MeshInstance3D
var _spikes: Array[MeshInstance3D] = []
var _boughs: Array[MeshInstance3D] = []
var _heart_gone := false
var _heart: MeshInstance3D
var _heart_light: OmniLight3D
var _ember_light: OmniLight3D
var _hollow: MeshInstance3D
var _sap: Node3D
var _whole: Node3D
var _bitten: Node3D
var _falling: GPUParticles3D
var _clock := 0.0
var _flicker := 0.0

@onready var cedar := get_parent() as Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_skeleton = cedar.get_node(^"Model").find_child("Skeleton3D", true, false)
	_body = _skeleton.find_child("cedar_body", true, false)
	_grow_spikes()
	_make_heart()
	_make_sap()
	_falling = LeafBurst.make(16, 3.4, false, Vector3(1.0, 0.5, 0.8), Vector2(0.1, 0.5), 0.7)
	cedar.add_child.call_deferred(_falling)
	_falling.position = Vector3(0.0, 3.6, 0.0)

func _attach(bone: StringName, at: Transform3D, child: Node3D) -> void:
	var holder := BoneAttachment3D.new()
	_skeleton.add_child(holder)
	holder.bone_name = bone
	holder.add_child(child)
	child.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).affine_inverse() * at

func _grow_spikes() -> void:
	var look := StandardMaterial3D.new()
	look.albedo_texture = BARK
	look.albedo_color = Color(0.85, 0.62, 0.48)
	look.roughness = 1.0
	for spec in SPIKES:
		_spikes.append(_make_root(spec, look, _spikes.size()))

func _make_root(spec: Array, look: Material, index: int) -> MeshInstance3D:
	var root := MeshInstance3D.new()
	root.mesh = RootShape.kind(index % RootShape.KINDS)
	root.material_override = look
	root.layers = BODY_LAYER
	var up: Vector3 = (spec[2] as Vector3).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_attach(spec[0], Transform3D(Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3(spec[4] / 0.14, spec[3], spec[4] / 0.14)), (spec[1] as Vector3) + up * spec[3] * 0.5), root)
	root.set_meta(&"base", (root.transform * Vector3(0.0, -0.5, 0.0)))
	root.set_meta(&"full", root.transform)
	root.hide()
	return root

func _grow_root(root: MeshInstance3D, size: float) -> void:
	root.visible = size > 0.01
	var full: Transform3D = root.get_meta(&"full")
	var base: Vector3 = root.get_meta(&"base")
	root.transform = Transform3D(full.basis * Basis.from_scale(Vector3.ONE * maxf(size, 0.01)), base.lerp(full.origin, size))

func _make_heart() -> void:
	_hollow = MeshInstance3D.new()
	var bowl := SphereMesh.new()
	bowl.radius = 0.5
	bowl.height = 1.0
	_hollow.mesh = bowl
	var dark := ShaderMaterial.new()
	dark.shader = HOLLOW
	_hollow.material_override = dark
	_hollow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(&"heart", Transform3D(Basis.from_scale(Vector3(0.68, 0.96, 0.58)), Vector3(-0.035, 1.84, 0.1)), _hollow)
	var model := HEART_MODEL.instantiate()
	_heart = model.find_children("*", "MeshInstance3D")[0]
	_heart.get_parent().remove_child(_heart)
	_heart.owner = null
	model.queue_free()
	var glow := ShaderMaterial.new()
	glow.shader = HEART
	_heart.material_override = glow
	_heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach(&"heart", Transform3D(Basis(), Vector3(-0.035, 1.87, 0.22)), _heart)
	_heart_light = OmniLight3D.new()
	_heart_light.light_color = Color(1.0, 0.5, 0.15)
	_heart_light.omni_range = 6.0
	_heart_light.light_energy = 0.0
	_attach(&"heart", Transform3D(Basis(), Vector3(-0.035, 1.85, 0.75)), _heart_light)
	_ember_light = OmniLight3D.new()
	_ember_light.light_color = Color(1.0, 0.38, 0.08)
	_ember_light.omni_range = 1.5
	_ember_light.light_energy = 0.0
	_attach(&"heart", Transform3D(Basis(), Vector3(-0.035, 1.87, 0.42)), _ember_light)
	_heart.hide()
	_hollow.hide()

func _make_sap() -> void:
	_sap = Node3D.new()
	_whole = HeldThing.make(&"tree_sap")
	_sap.add_child(_whole)
	_bitten = BITTEN.instantiate()
	_sap.add_child(_bitten)
	var model := _whole.get_child(0) as Node3D
	_bitten.transform = model.transform
	_bitten.hide()
	for mesh: VisualInstance3D in _sap.find_children("*", "VisualInstance3D", true, false):
		mesh.layers = BODY_LAYER
	hang(&"mixamorig_RightHand", _sap)
	_sap.transform = SAP_AT
	_sap.hide()

func _process(delta: float) -> void:
	if beat_rate <= 0.0 and flare <= 0.0:
		return
	_clock += delta * beat_rate
	_flicker += delta
	flare = move_toward(flare, 0.0, delta * 2.4)
	var turn := fposmod(_clock, 1.0)
	var beat := exp(-turn * 7.0) + 0.7 * exp(-fposmod(turn - 0.22, 1.0) * 8.0)
	beat = minf(beat, 1.0) + flare
	var fire := 1.0 + 0.16 * sin(_flicker * 13.0 + sin(_flicker * 7.3) * 2.0) + 0.1 * sin(_flicker * 29.0)
	_show_beat(beat)
	_heart_light.light_energy = open * (0.7 + 1.6 * beat) * fire
	_ember_light.light_energy = open * (0.8 + 1.8 * beat) * fire
	_body.set_instance_shader_parameter(&"heart", 1.0 + open * (0.5 + beat))

func _show_beat(beat: float) -> void:
	_heart.set_instance_shader_parameter(&"beat", beat)
	_hollow.set_instance_shader_parameter(&"beat", beat)

func weaken(left: float) -> void:
	beat_rate = lerpf(FASTEST_BEAT, SLOWEST_BEAT, clampf(left, 0.0, 1.0))

func _set_open(amount: float) -> void:
	open = amount
	_heart.visible = amount > 0.01 and not _heart_gone
	_hollow.visible = amount > 0.01
	for pair: Array in [[&"chest_l", 1.0], [&"chest_r", -1.0]]:
		var bone := _skeleton.find_bone(pair[0])
		var rest := _skeleton.get_bone_rest(bone)
		var global := _skeleton.get_bone_global_rest(bone)
		var swing := global.basis.orthonormalized().inverse() * Vector3.UP
		_skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion() * Quaternion(swing.normalized(), pair[1] * OPEN_TURN * amount))
		var parent := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(bone)).basis.orthonormalized().inverse()
		_skeleton.set_bone_pose_position(bone, rest.origin + parent * Vector3(pair[1] * OPEN_OUT * amount, 0.0, 0.0))

func _set_wither(amount: float) -> void:
	wither = amount
	_body.set_instance_shader_parameter(&"wither", amount)
	for i in _spikes.size():
		_grow_root(_spikes[i], smoothstep(0.35 + 0.02 * i, 0.72 + 0.02 * i, amount))

func hold_sap(on: bool) -> void:
	_sap.visible = on

## From his open fingers into his closing hand, 0 to 1
func take_sap(closed: float) -> void:
	_sap.transform = SAP_LAID.interpolate_with(SAP_AT, closed)
	_sap.show()

## Between two fingertips, then sunk into his fist, 0 to 1
func pinch_sap(sunk: float) -> void:
	_sap.transform = SAP_TIPS.interpolate_with(SAP_FIST, sunk)

func sap() -> Node3D:
	return _sap

func bite_sap(bitten := true) -> void:
	_whole.visible = not bitten
	_bitten.visible = bitten

func squeeze_sap(amount: float) -> void:
	_sap.transform = SAP_FIST * Transform3D(Basis.from_scale(Vector3.ONE.lerp(SQUASHED, amount)), Vector3.ZERO)

func holds_sap() -> bool:
	return _sap != null and _sap.visible

func sap_place() -> Vector3:
	return _sap.global_position

func heart_place() -> Vector3:
	return _heart.global_position

func bone_place(bone: StringName) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin

## A place on his resting body, where that bone has taken it
func on_bone(bone: StringName, spot: Vector3) -> Vector3:
	var which := _skeleton.find_bone(bone)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(which) * _skeleton.get_bone_global_rest(which).affine_inverse() * spot

## Which way a bone points
func bone_way(bone: StringName) -> Vector3:
	return (_skeleton.global_basis * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).basis.y).normalized()

func rest_place(bone: StringName) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).origin

func rest_way(bone: StringName) -> Vector3:
	return (_skeleton.global_basis * _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).basis.y).normalized()

func hang(bone: StringName, what: Node3D) -> void:
	var holder := BoneAttachment3D.new()
	_skeleton.add_child(holder)
	holder.bone_name = bone
	holder.add_child(what)

func bone_node(bone: StringName) -> Node3D:
	var holder := BoneAttachment3D.new()
	_skeleton.add_child(holder)
	holder.bone_name = bone
	holder.transform = _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
	return holder

func _fresh_tween() -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	return _tween

func lose_leaves(seconds: float) -> void:
	_falling.emitting = true
	_fresh_tween().tween_property(self, ^"wither", 1.0, seconds)

func tear_open(seconds: float) -> void:
	beat_rate = SLOWEST_BEAT
	flare = 1.5
	_fresh_tween().tween_property(self, ^"open", 1.0, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func go_out(seconds: float) -> void:
	_falling.emitting = false
	var tween := _fresh_tween()
	tween.tween_method(_dim, 1.0, 0.0, seconds)

func _dim(left: float) -> void:
	beat_rate = 0.0
	flare = 0.0
	_show_beat(left * 1.18 - 1.18)
	_heart_light.light_energy = open * left
	_ember_light.light_energy = open * left
	_body.set_instance_shader_parameter(&"heart", left)

## One of his last beats, 0 to 1. left is how much light his heart still has, 1 to 0
func last_beat(beat: float, left: float) -> void:
	if _tween != null:
		_tween.kill()
	_falling.emitting = false
	beat_rate = 0.0
	flare = 0.0
	_show_beat(beat * left + left * 1.18 - 1.18)
	var light := maxf(open, 0.5) * left * (0.5 + 1.8 * beat)
	_heart_light.light_energy = light
	_ember_light.light_energy = light
	_body.set_instance_shader_parameter(&"heart", left * (0.7 + 2.2 * beat))

func give_heart() -> void:
	_heart_gone = true
	_heart.hide()

## What stays of his heart, small in the hollow of his chest
func keep_small_heart() -> void:
	_heart_gone = false
	_heart.scale = Vector3.ONE * SMALL_HEART
	open = open

## The finished tree with its eyes shut, however it came to that
func fall_asleep(by: AnimationPlayer) -> void:
	by.play(ASLEEP, 0.0)
	by.seek(by.current_animation_length, true)
	wither = DRY
	open = HOLLOW_OPEN
	keep_small_heart()
	last_beat(0.0, SLEEP_LIGHT)
	grow_tree(1.0)

## Light in the grooves of his bark, up to this height in the world
func light_veins(height: float, strength: float) -> void:
	for mesh: MeshInstance3D in [_body] + _boughs:
		mesh.set_instance_shader_parameter(&"vein_height", height)
		mesh.set_instance_shader_parameter(&"vein", strength)

## Boughs with leaves, a crown, roots, and thin ones over his closed eyes, 0 to 1. They are only made when his last scene asks for them
func grow_tree(amount: float) -> void:
	if _boughs.is_empty():
		_make_boughs()
	for bough in _boughs:
		var from: float = bough.get_meta(&"from")
		var size := smoothstep(from, from + 0.55, amount)
		bough.visible = size > 0.01
		var full: Transform3D = bough.get_meta(&"full")
		bough.transform = Transform3D(full.basis * Basis.from_scale(Vector3.ONE * maxf(size, 0.01)), full.origin)

func _make_boughs() -> void:
	var model := BOUGHS.instantiate()
	for bough: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		var bone := String(bough.name).get_slice("_", 0)
		var at := bough.transform
		bough.get_parent().remove_child(bough)
		bough.owner = null
		bough.material_override = SKIN
		bough.layers = BODY_LAYER
		_attach(StringName("mixamorig_" + bone), at, bough)
		bough.set_meta(&"full", bough.transform)
		bough.set_meta(&"from", GROWN_BY[bone.trim_prefix("Left").trim_prefix("Right")])
		_boughs.append(bough)
	model.queue_free()

func restore() -> void:
	if _tween != null:
		_tween.kill()
	beat_rate = 0.0
	flare = 0.0
	open = 0.0
	wither = 0.0
	_falling.emitting = false
	_heart_light.light_energy = 0.0
	_ember_light.light_energy = 0.0
	_body.set_instance_shader_parameter(&"heart", 1.0)
	hold_sap(false)
	bite_sap(false)

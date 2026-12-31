extends Node

const FIRE := preload("res://assets/cave/torch_fire.tscn")
const Horns := preload("res://characters/enemies/gozu/fire/gozu_horns.gd")
const Spirit := preload("res://characters/enemies/gozu/gozu_spirit.gd")
const HORNS: Array[Array] = [[Vector3(0.18, 2.89, 0.4), 1.5], [Vector3(-0.18, 2.89, 0.4), 1.5], [Vector3(0.27, 2.76, 0.36), 1.15], [Vector3(-0.27, 2.76, 0.36), 1.15], [Vector3(0.35, 2.64, 0.28), 0.9], [Vector3(-0.35, 2.64, 0.28), 0.9]]
const GLOW := Color(1.0, 0.5, 0.18)
const EDGE_FADE := 0.8
const DYING := 3.0
const ASLEEP := 0.12
const SMALL := 0.12
const KINDLED := 0.22
const SHRINK := 0.4
const FLARE := 1.7
const FLICKERS := 3.5
const DIPS := 0.55
const OUT_BY := 0.72
const HIDES := 0.8

var burning := false
var fire_edge := 0.0
var awake := 1.0
var _skins: Array[MeshInstance3D] = []
var _on_show := false
var spirits: Array[Node3D] = []

var _fires: Array[Node3D] = []
var _light: OmniLight3D
var _horns: Horns
var _dark: Array[Node3D] = []
var _flicker := 0.0
var _heat := 0.0
var _tween: Tween

@onready var gozu := get_parent() as GozuBoss

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var skeleton: Skeleton3D = gozu.get_node(^"Model").find_child("Skeleton3D", true, false)
	_skins.assign(gozu.get_node(^"Model").find_children("*", "MeshInstance3D", true, false))
	var holder := BoneAttachment3D.new()
	skeleton.add_child(holder)
	holder.bone_name = &"mixamorig_Head"
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(&"mixamorig_Head")).affine_inverse()
	for spec in HORNS:
		var fire: Node3D = FIRE.instantiate()
		holder.add_child(fire)
		fire.transform = rest * Transform3D(Basis.from_scale(Vector3.ONE * float(spec[1])), spec[0])
		fire.set_meta(&"full", fire.scale)
		(fire.get_node(^"Flame") as MultiMeshInstance3D).set_instance_shader_parameter(&"own_seed", _fires.size() * 5.3)
		fire.hide()
		fire.get_node(^"Crackle").set(&"on", false)
		_fires.append(fire)
	if Horns.Sim.can_run():
		var points: Array[Vector3] = []
		for i in [4, 2, 0, 5, 3, 1]:
			points.append(rest * (HORNS[i][0] as Vector3))
			(_fires[i].get_node(^"Flame") as Node3D).hide()
		_horns = Horns.on(self, holder, points)
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 7.0
	_light.light_energy = 0.0
	holder.add_child(_light)
	_light.transform = rest * Transform3D(Basis(), Vector3(0.0, 3.0, 0.9))
	_light.hide()

func _light_edge(delta: float) -> void:
	var up := is_instance_valid(gozu.barrier) and gozu.barrier.is_up() and gozu.is_introduced() and gozu.is_alive()
	var wanted := move_toward(fire_edge, 1.0 if up else 0.0, delta / EDGE_FADE)
	if wanted == fire_edge:
		return
	fire_edge = wanted
	for skin in _skins:
		skin.set_instance_shader_parameter(&"fire_edge", fire_edge)

func _fade_with_him(delta: float) -> void:
	var wanted := 1.0 if gozu.is_alive() else move_toward(awake, ASLEEP, delta / DYING)
	if wanted == awake:
		return
	awake = wanted
	for skin in _skins:
		skin.set_instance_shader_parameter(&"awake", awake)

func _process(delta: float) -> void:
	_light_edge(delta)
	_fade_with_him(delta)
	_clear_view()
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	var on_show := cutscene != null and cutscene.is_playing()
	if gozu.waits_for_scene() and (on_show or not get_tree().paused):
		gozu.rounds.linger(delta)
	if on_show != _on_show:
		_on_show = on_show
		gozu.anim_player.process_mode = Node.PROCESS_MODE_ALWAYS if on_show else Node.PROCESS_MODE_INHERIT
		for cage in gozu.cages:
			cage.process_mode = Node.PROCESS_MODE_ALWAYS if on_show else Node.PROCESS_MODE_INHERIT
	if burning:
		_flicker += delta
		_light.light_energy = _heat * (0.9 + 0.2 * sin(_flicker * 11.0) * sin(_flicker * 6.3))

func _clear_view() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or (gozu.is_alive() and not gozu.is_blown()):
		return
	for pillar: GozuBoss.Pillar in gozu.pillars:
		if not pillar.broken and gozu.sight.off_way(camera.global_position, gozu.global_position, pillar.global_position) < HIDES:
			pillar.clear_view()

func kindle(seconds: float) -> void:
	burning = true
	_light.show()
	_tween = create_tween().set_parallel()
	_tween.tween_method(func(amount: float) -> void: _heat = amount, 0.0, 0.9, seconds)
	if _horns != null:
		_horns.strength = 0.0
		_horns.light()
		_tween.tween_property(_horns, ^"strength", KINDLED, seconds)
	for fire in _fires:
		fire.show()
		fire.get_node(^"Crackle").set(&"on", true)
		var full: Vector3 = fire.get_meta(&"full")
		fire.scale = full * 0.02
		_tween.tween_property(fire, ^"scale", full * KINDLED, seconds)

func set_horns_alight() -> void:
	burning = true
	_light.show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_method(func(amount: float) -> void: _heat = amount, 4.2, 1.0, 1.1)
	if _horns != null:
		_horns.light()
		_horns.strength = FLARE
		_tween.tween_property(_horns, ^"strength", 1.0, 1.1)
	for fire in _fires:
		fire.show()
		fire.get_node(^"Crackle").set(&"on", true)
		var full: Vector3 = fire.get_meta(&"full")
		fire.scale = full * KINDLED
		_tween.tween_property(fire, ^"scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func horns() -> Array[Node3D]:
	return [_fires[0], _fires[1]]

func put_out(seconds: float) -> void:
	if not burning:
		return
	if _tween != null:
		_tween.kill()
	if seconds <= 0.0:
		_end_fire()
		return
	_tween = create_tween()
	_tween.tween_method(_burn_low.bind(_heat, _horns.strength if _horns != null else 0.0, _fires[0].scale.x / (_fires[0].get_meta(&"full") as Vector3).x), 0.0, 1.0, seconds)
	_tween.tween_callback(_end_fire)

func _burn_low(gone: float, heat: float, strength: float, size: float) -> void:
	var left := (1.0 - smoothstep(0.0, OUT_BY, gone)) * (1.0 - DIPS * pow(sin(gone * PI * FLICKERS), 2.0))
	_heat = heat * left
	if _horns != null:
		_horns.strength = strength * left
	for fire in _fires:
		fire.scale = (fire.get_meta(&"full") as Vector3) * maxf(size * left, 0.02)

func _end_fire() -> void:
	burning = false
	_light.hide()
	if _horns != null:
		_horns.put_away()
	for fire in _fires:
		fire.hide()
		fire.get_node(^"Crackle").set(&"on", false)

func call_spirits() -> void:
	for cage in gozu.cages:
		if spirit_in(cage) == null:
			spirits.append(Spirit.put_in(cage))

func spirit_in(cage: Node3D) -> Node3D:
	for spirit in spirits:
		if is_instance_valid(spirit) and spirit.cage == cage and not spirit.is_leaving():
			return spirit
	return null

func hide_spirit(cage: Node3D, hides: bool) -> void:
	var spirit := spirit_in(cage)
	if spirit != null:
		spirit.hiding = hides

func free_spirit(cage: Node3D) -> void:
	var spirit := spirit_in(cage)
	if spirit != null:
		spirit.leave()
		spirits.erase(spirit)

func free_spirits() -> void:
	for cage in gozu.cages:
		free_spirit(cage)

func forget_spirits() -> void:
	for spirit in spirits:
		if is_instance_valid(spirit):
			spirit.queue_free()
	spirits.clear()

func darken(onibi: Node3D) -> void:
	if onibi in _dark:
		return
	_dark.append(onibi)
	var fading := onibi.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fading.tween_property(onibi.get_node(^"Model").get_child(0), ^"scale", Vector3.ONE * SMALL, SHRINK)
	fading.tween_callback(onibi.get_node(^"Light").hide)

func relight() -> void:
	for onibi in _dark:
		if is_instance_valid(onibi) and onibi.is_inside_tree():
			onibi.get_node(^"Light").show()
			onibi.create_tween().tween_property(onibi.get_node(^"Model").get_child(0), ^"scale", Vector3.ONE, SHRINK)
	_dark.clear()

extends "res://dev/test/boss_yard.gd"

const Warmup := preload("res://systems/combat/fight_warmup.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const BOSSES: Array[PackedScene] = [
	preload("res://characters/enemies/akaname_giant/akaname_giant.tscn"),
	preload("res://characters/enemies/cedar/cedar.tscn"),
	preload("res://characters/enemies/mezu/mezu.tscn"),
	preload("res://characters/enemies/gozu/gozu.tscn"),
	preload("res://characters/enemies/enma/enma.tscn"),
]


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	get_tree().paused = false


func _add_all() -> Node3D:
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.position = Vector3(0, 0.05, 30)
	_root.add_child(player)
	for i in BOSSES.size():
		var boss: Node3D = BOSSES[i].instantiate()
		boss.position = Vector3(i * 12.0, 0, 0)
		_root.add_child(boss)
	var warmup: Node3D = Warmup.new()
	_root.add_child(warmup)
	return warmup


func test_leaves_nothing_behind() -> void:
	var warmup := _add_all()
	await wait_process_frames(1)
	assert_gt(warmup.get_child_count(), 10, "every effect is made once")
	assert_gt(warmup._twins.size(), 10, "what the bosses hide is drawn once")
	await wait_process_frames(8)
	assert_eq(warmup.get_child_count(), 0, "effects gone")
	assert_eq(warmup._twins.size(), 0, "copies gone")


func test_can_be_freed_at_once() -> void:
	_add_all()
	await wait_process_frames(1)
	_root.free()
	await wait_process_frames(5)
	assert_false(is_instance_valid(_root), "scene gone with the effects still in it")


func test_runs_while_paused() -> void:
	var warmup := _add_all()
	get_tree().paused = true
	for i in 10:
		await get_tree().process_frame
	assert_eq(warmup.get_child_count(), 0, "gone although the opening pauses the game")


func _shader_of(look: BaseMaterial3D) -> Array:
	return [look.transparency, look.blend_mode, look.shading_mode, look.billboard_mode, look.vertex_color_use_as_albedo, look.proximity_fade_enabled, look.distance_fade_mode, look.disable_receive_shadows, look.albedo_texture != null]


func test_effects_find_their_shader_ready() -> void:
	var warmup := _add_all()
	await wait_process_frames(8)
	var kept: Array = warmup._kept.filter(func(look: Material) -> bool: return look is BaseMaterial3D).map(_shader_of)
	for made: Node3D in [GroundBurst.spawn(_root, Vector3.ZERO), ImpactEffect.spawn(_root, Vector3.ZERO, Vector3.FORWARD, SlashStyle.new(), 1.0)]:
		for part: GPUParticles3D in made.find_children("*", "GPUParticles3D", true, false):
			if part.material_override is ShaderMaterial:
				assert_eq((part.material_override as ShaderMaterial).shader, GroundBurst.Debris.LOOK, "debris shares one shader")
				continue
			var look: BaseMaterial3D = part.draw_pass_1.surface_get_material(0)
			assert_true(_shader_of(look) in kept, "%s keeps its shader" % made.get_script().resource_path.get_file())


func test_mezu_can_fade_without_a_new_shader() -> void:
	var warmup := _add_all()
	await wait_process_frames(8)
	var kept: Array = warmup._kept.filter(func(look: Material) -> bool: return look is BaseMaterial3D).map(_shader_of)
	for kind in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
		assert_true(warmup._kept.any(func(look: Material) -> bool: return look is StandardMaterial3D and look.albedo_texture == MezuBoss.Ending.BARE_PAINT["L"] and look.transparency == kind), "bare wrist")
	var mezu: MezuBoss = _root.find_children("*", "MezuBoss", true, false)[0]
	var before := mezu.get_node(^"Model").find_children("*", "MeshInstance3D", true, false).size()
	mezu.fade_away()
	var meshes := mezu.get_node(^"Model").find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), before, "shadows of their own")
	for mesh: MeshInstance3D in meshes:
		if mesh.material_override != null:
			assert_true(_shader_of(mesh.material_override) in kept, "%s keeps its shader" % mesh.name)


func test_marks_share_one_picture() -> void:
	var first := DangerMarker.new()
	var second := DangerMarker.new()
	for marker: DangerMarker in [first, second]:
		_root.add_child(marker)
		marker.show_circle(0.0, 2.0, 1.0, 1.2)
	assert_same(first._base.texture_albedo, second._base.texture_albedo, "disc painted once")
	first.show_strip(1.0, 0.0, 4.0, 1.0, 1.2)
	assert_not_same(first._base.texture_albedo, second._base.texture_albedo, "strip has its own")
	assert_same(RingMarker.ring_texture(0.5), RingMarker.ring_texture(0.5), "ring painted once")
	assert_not_same(RingMarker.ring_texture(0.5), RingMarker.ring_texture(0.6), "another width, another picture")


func test_roots_and_bodies_are_drawn_half_faded_too() -> void:
	var warmup := _add_all()
	await wait_process_frames(1)
	var enma: EnmaBoss = _root.find_children("*", "EnmaBoss", true, false)[0]
	var faded: Array = warmup._twins.keys().filter(func(key: Array) -> bool: return key[3] > 0.0)
	assert_true(faded.any(func(key: Array) -> bool: return key[1] == enma.look.ember), "Enma's roots fade near the camera")
	assert_true(faded.any(func(key: Array) -> bool: return key[1] is StandardMaterial3D and key[1].albedo_texture == RootBurst.BARK), "Cedar's roots")

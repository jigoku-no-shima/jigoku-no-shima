extends GutTest

const TORCH := preload("res://systems/items/models/torch.tscn")
const GOZU := preload("res://characters/enemies/gozu/gozu.tscn")
const Warmup := preload("res://systems/combat/fight_warmup.gd")
const LIVE := preload("res://assets/vfx/live_fire/live_fire.gd")
const SCENES: Array[String] = ["res://assets/cave/torch_live_fire.tscn", "res://assets/summit/brazier.tscn", "res://assets/village/forge.tscn", "res://assets/village/house_smith.tscn", "res://systems/items/models/torch.tscn"]


func test_every_fire_on_the_map_can_burn_live() -> void:
	for path in SCENES:
		var fire: Node = autofree((load(path) as PackedScene).instantiate())
		assert_eq(fire.get_node(^"Flame").get_script(), LIVE, path)


func test_a_carried_flame_keeps_its_pattern_while_it_moves() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var gozu: GozuBoss = GOZU.instantiate()
	root.add_child(gozu)
	var seeds: Array = gozu.look._fires.map(func(fire: Node3D) -> float: return fire.get_node(^"Flame").get_instance_shader_parameter(&"own_seed"))
	assert_eq(seeds.size(), 6)
	for i in seeds.size():
		assert_gte(seeds[i], 0.0)
		assert_eq(seeds.find(seeds[i]), i, "each horn flame differs")


func test_without_a_graphics_card_the_recording_burns_and_all_is_given_back() -> void:
	var before := LIVE._fires
	var torch: Node = TORCH.instantiate()
	add_child(torch)
	await wait_process_frames(5)
	var flame := torch.get_node(^"Flame") as MultiMeshInstance3D
	assert_eq(LIVE._fires, before + 1)
	assert_false(flame.is_live() and RenderingServer.get_rendering_device() == null)
	assert_not_null((flame.multimesh.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"recorded"))
	torch.free()
	assert_eq(LIVE._fires, before)
	assert_eq(LIVE.live_count(), 0)


func test_the_flame_is_drawn_before_the_fight() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var gozu: GozuBoss = GOZU.instantiate()
	root.add_child(gozu)
	var warmup: Node3D = Warmup.new()
	root.add_child(warmup)
	await wait_process_frames(1)
	var base := (gozu.look._fires[0].get_node(^"Flame") as MultiMeshInstance3D).get_base()
	assert_true(warmup._twins.keys().any(func(key: Array) -> bool: return key[0] == base))
	await wait_process_frames(8)


func test_the_title_flame_burns_simple_without_a_graphics_card() -> void:
	var flame: Node3D = add_child_autofree((load("res://cine/kit/blue_flame.tscn") as PackedScene).instantiate())
	var eye: Camera3D = add_child_autofree(Camera3D.new())
	eye.position = Vector3(0.0, 0.0, 5.0)
	eye.make_current()
	flame.seek(1.0)
	assert_eq(flame._sim == null, RenderingServer.get_rendering_device() == null)
	assert_gt((flame._body.mesh as ImmediateMesh).get_surface_count(), 0)
	assert_not_null((flame._body.material_override as ShaderMaterial).shader)


func test_a_title_flame_freed_halfway_gives_everything_back() -> void:
	var before := [LIVE._fires, LIVE.others]
	for scene: String in ["res://intro/intro.tscn", "res://cine/opening/film.tscn"]:
		var film: Node = (load(scene) as PackedScene).instantiate()
		add_child(film)
		film.seek(27.5 if film is SubViewport else 6.0)
		await wait_process_frames(2)
		film.free()
		assert_eq([LIVE._fires, LIVE.others], before, scene)

extends GutTest

const TORCH := preload("res://systems/items/models/torch.tscn")
const FORGE := preload("res://assets/village/forge.tscn")
const STALL := preload("res://assets/village/yohei_stall.tscn")
const DAY_NIGHT := preload("res://levels/map/day_night.tscn")
const WINDOW_LIGHTS := preload("res://levels/map/window_lights.gd")
const WINDOW := preload("res://assets/village/window.tres")
const HOUSES: Array[PackedScene] = [
	preload("res://assets/village/house_fisherman.tscn"), preload("res://assets/village/house_farmer.tscn"),
	preload("res://assets/village/house_yohei.tscn"), preload("res://assets/village/house_smith.tscn"),
	preload("res://assets/village/house_long.tscn"), preload("res://assets/village/house_long_b.tscn"),
	preload("res://assets/village/house_l.tscn"), preload("res://assets/village/house_l_b.tscn"),
	preload("res://assets/village/chief_house.tscn"), preload("res://assets/village/storehouse.tscn"),
]


func _swing(scene: Node, path: NodePath, property: NodePath) -> float:
	var player := scene.get_node(^"AnimationPlayer") as AnimationPlayer
	assert_true(player.is_playing(), "starts by itself")
	assert_eq(player.get_animation(player.current_animation).loop_mode, Animation.LOOP_LINEAR)
	var low := INF
	var high := -INF
	for i in 80:
		player.advance(0.1)
		var value := float(scene.get_node(path).get_indexed(property))
		low = minf(low, value)
		high = maxf(high, value)
	return high - low


func _surface(scene: Node, path: NodePath, index: int) -> ShaderMaterial:
	return (scene.get_node(path) as MeshInstance3D).get_active_material(index) as ShaderMaterial


func test_torch_keeps_its_reach_and_flickers_gently() -> void:
	var torch: Node3D = add_child_autofree(TORCH.instantiate())
	var light := torch.get_node(^"OmniLight3D") as OmniLight3D
	assert_eq(torch.find_children("*", "Light3D", true, false).size(), 1)
	assert_eq(light.omni_range, 10.0)
	assert_false(light.shadow_enabled)
	assert_between(_swing(torch, ^"OmniLight3D", ^"light_energy"), 0.1, 0.5)
	assert_almost_eq(light.light_energy, 2.2, 0.3)


func test_hit_flash_skips_the_torch_flame() -> void:
	var torch: Node3D = autofree(TORCH.instantiate())
	for mesh in torch.find_children("*", "MeshInstance3D", true, false):
		assert_true(torch.get_node(^"torch_item").is_ancestor_of(mesh), String(mesh.name))
	assert_true(torch.get_node(^"Flame") is MultiMeshInstance3D)


func test_forge_burns() -> void:
	var forge: Node3D = add_child_autofree(FORGE.instantiate())
	assert_not_null(_surface(forge, ^"Model/forge", 7), "back wall glows")
	assert_not_null(_surface(forge, ^"Model/forge_coals", 0), "coals glow")
	assert_true(forge.get_node(^"Flame").has_method(&"is_live"))
	assert_gt(_swing(forge, ^"Light", ^"light_energy"), 0.3)
	var sparks := forge.get_node(^"Sparks") as GPUParticles3D
	assert_true(sparks.one_shot)


func test_forge_throws_sparks_now_and_then() -> void:
	var forge: Node3D = add_child_autofree(FORGE.instantiate())
	var player := forge.get_node(^"AnimationPlayer") as AnimationPlayer
	var sparks := forge.get_node(^"Sparks") as GPUParticles3D
	var bursts := 0
	for i in 90:
		sparks.emitting = false
		player.advance(0.1)
		bursts += int(sparks.emitting)
	assert_eq(bursts, 2)


func test_stall_moves_in_the_wind() -> void:
	var stall: Node3D = add_child_autofree(STALL.instantiate())
	assert_not_null(_surface(stall, ^"Model/stall_noren", 0), "cloth sways")
	assert_not_null(_surface(stall, ^"Model/stall_noren", 1), "its crest sways with it")
	assert_between(_swing(stall, ^"Model/stall_sign", ^"rotation:x"), 0.05, 0.3)
	assert_true((stall.get_node(^"Goods/Stew/Steam") as GPUParticles3D).emitting)


func test_no_script_but_the_live_fire_runs_each_frame() -> void:
	for scene: PackedScene in [TORCH, FORGE, STALL]:
		var root: Node = add_child_autofree(scene.instantiate())
		for node in root.find_children("*", "", true, false):
			if node.has_method(&"is_live"):
				continue
			assert_false(node.get_script() != null and (node.is_processing() or node.is_physics_processing()), String(node.name))


func test_windows_and_porch_lamps_light_up_at_night() -> void:
	var sky: Node3D = add_child_autofree(DAY_NIGHT.instantiate())
	var stall: Node3D = add_child_autofree(STALL.instantiate())
	var lights: Node = WINDOW_LIGHTS.new()
	lights.day_night = sky
	lights.lamps.append(WINDOW)
	lights.fade_time = 0.01
	add_child_autofree(lights)
	var lamp := stall.get_node(^"Lamp") as OmniLight3D
	await wait_process_frames(3)
	assert_eq(WINDOW.get_shader_parameter(&"lit"), 0.0, "dark by day")
	assert_false(lamp.visible)
	sky.set_night()
	await wait_process_frames(5)
	assert_eq(WINDOW.get_shader_parameter(&"lit"), 1.0, "lit at night")
	assert_true(lamp.visible)
	assert_gt(lamp.light_energy, 0.5)
	assert_false(lamp.shadow_enabled, "cheap")
	sky.set_day()
	await wait_process_frames(5)
	assert_eq(WINDOW.get_shader_parameter(&"lit"), 0.0, "dark again in the morning")
	assert_false(lamp.visible)


func test_lamps_follow_the_clock_from_dusk_to_dawn() -> void:
	var sky: Node3D = add_child_autofree(DAY_NIGHT.instantiate())
	if not sky.has_method(&"clock"):
		pass_test("this sky has no clock")
		return
	var lights: Node = WINDOW_LIGHTS.new()
	lights.day_night = sky
	lights.lamps.append(WINDOW)
	lights.fade_time = 0.01
	add_child_autofree(lights)
	var lit: Dictionary[int, float] = {}
	for second: int in [90, 240, 295, 360, 540, 605, 650]:
		[sky.set_day, sky.set_sunset, sky.set_night, sky.set_sunrise][second / 180].call()
		sky.timer.start(180.0 - second % 180)
		sky.timer.wait_time = 180.0
		sky.timer.paused = true
		await wait_process_frames(6)
		lit[second] = WINDOW.get_shader_parameter(&"lit")
	assert_eq(lit[90], 0.0, "noon")
	assert_eq(lit[240], 0.0, "late afternoon")
	assert_between(lit[295], 0.3, 0.8, "coming on as the sun sets")
	assert_eq(lit[360], 1.0, "night")
	assert_eq(lit[540], 1.0, "end of the night")
	assert_between(lit[605], 0.3, 0.8, "going out as the sun rises")
	assert_eq(lit[650], 0.0, "morning")


func test_every_house_has_lit_windows() -> void:
	for scene in HOUSES:
		var house: Node3D = autofree(scene.instantiate())
		var found := false
		for mesh: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				found = found or mesh.get_active_material(surface) == WINDOW
		assert_true(found, String(house.name))

extends GutTest

const RingFire := preload("res://systems/combat/ring_fire.gd")
const RingSim := preload("res://systems/combat/ring_sim.gd")
const LiveFire := preload("res://assets/vfx/live_fire/live_fire.gd")
const Burning := preload("res://characters/enemies/enma/enma_burning.gd")


func test_a_ring_takes_no_place_of_the_other_fires_and_cleans_up() -> void:
	var fires: int = LiveFire._fires
	var others: int = LiveFire.others
	var rings: Array[MeshInstance3D] = []
	for i in 2:
		var ring := RingFire.new()
		ring.radius = 12.0
		add_child(ring)
		rings.append(ring)
	await wait_process_frames(3)
	assert_eq(LiveFire.others, others)
	assert_true(rings[0].visible, "burns, or shows the flat flames without a graphics device")
	rings[0].free()
	rings[1].rise = 0.0
	await wait_process_frames(2)
	assert_false(rings[1].visible)
	assert_true(RingFire._users.is_empty())
	assert_null(RingFire._strip, "the shared strip goes with the last ring")
	rings[1].free()
	assert_eq(LiveFire._fires, fires)


func test_the_edge_wall_burns_only_where_it_hurts() -> void:
	var half := RingSim.HALF / RingSim.STRIP.z * Burning.WALL_THICK
	assert_gte(Burning.WALL_RADIUS - half, Burning.EDGE)
	assert_lte(Burning.WALL_RADIUS + half, Burning.RIM)

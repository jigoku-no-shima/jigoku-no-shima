extends GutTest

const WAYPOINT_SCENE := preload("res://ui/waypoint/waypoint.tscn")
const PLAYER_SCENE := preload("res://characters/player/character_1.tscn")
const NPC_SCENE := preload("res://characters/npcs/npc.tscn")
const CUBE_SCENE := preload("res://systems/items/temp_cube.tscn")
const MEZU := preload("res://characters/enemies/mezu/mezu.tscn")
const SafeZone := preload("res://characters/enemies/safe_zone.gd")
const TALK_JOEN := {"active": ["find_joen"], "steps": {"find_joen": 0}}

var _root: Node3D
var _player: Player
var _waypoint: Node
var _missions: Dictionary


func should_skip_script():
	if not OS.get_user_data_dir().contains("jigoku-check"):
		return "Not running in the check.ps1 temp folder; would touch real settings"
	return false


func before_all() -> void:
	_missions = Missions.save_state()
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func after_all() -> void:
	Missions.load_state(_missions)
	DirAccess.remove_absolute(Settings.PATH)
	Settings._load()


func before_each() -> void:
	Missions.load_state({"active": []})
	_root = Node3D.new()
	add_child_autofree(_root)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_body)


func after_each() -> void:
	Dialogue.active = false
	Settings.set_waypoint(true)


func _add_player() -> void:
	_player = PLAYER_SCENE.instantiate()
	_root.add_child(_player)
	_player.global_position = Vector3(0, 0.05, 0)


func _add_npc(id: StringName, at: Vector3) -> NPC:
	var npc: NPC = NPC_SCENE.instantiate()
	npc.npc_id = id
	npc.track_range = 0.0
	npc.position = at
	_root.add_child(npc)
	return npc


func _add_waypoint() -> void:
	_waypoint = WAYPOINT_SCENE.instantiate()
	_root.add_child(_waypoint)


func _step(kind: MissionStep.Kind, target: StringName, destination := &"") -> MissionStep:
	var step := MissionStep.new()
	step.kind = kind
	step.target = target
	step.destination = destination
	return step


func _track_joen_at(at: Vector3) -> NPC:
	_add_player()
	var npc := _add_npc(&"joen", at)
	_add_waypoint()
	Missions.load_state(TALK_JOEN)
	await wait_physics_frames(5)
	assert_eq(_waypoint.target(), npc, "Joen resolved")
	return npc


func test_each_step_kind_finds_its_target() -> void:
	var npc := _add_npc(&"joen", Vector3(5, 0, 0))
	var area := MissionArea.new()
	area.area_id = &"tetsu_forge"
	_root.add_child(area)
	var zone := Area3D.new()
	zone.set_script(SafeZone)
	_root.add_child(zone)
	var cube: CarryItem = CUBE_SCENE.instantiate()
	cube.position = Vector3(-5, 1, 0)
	_root.add_child(cube)
	var arena := Area3D.new()
	_root.add_child(arena)
	var mezu: Boss = MEZU.instantiate()
	mezu.arena = arena
	mezu.position = Vector3(0, 0, 20)
	_root.add_child(mezu)
	_add_waypoint()
	await wait_physics_frames(2)
	var find: Callable = _waypoint.find_target
	assert_eq(find.call(_step(MissionStep.Kind.TALK, &"joen")), npc, "talk to an NPC")
	assert_eq(find.call(_step(MissionStep.Kind.GIVE, &"joen")), npc, "give to an NPC")
	assert_eq(find.call(_step(MissionStep.Kind.TALK, &"mezu")), mezu, "talk to a boss by enemy_id")
	assert_eq(find.call(_step(MissionStep.Kind.DEFEAT, &"mezu")), mezu, "defeat a boss")
	assert_eq(find.call(_step(MissionStep.Kind.GO_TO, &"tetsu_forge")), area, "reach an area")
	assert_eq(find.call(_step(MissionStep.Kind.ESCORT, &"joen", &"tetsu_forge")), area, "escort to its area")
	assert_eq(find.call(_step(MissionStep.Kind.ESCORT, &"joen")), zone, "escort home to the safe zone")
	assert_eq(find.call(_step(MissionStep.Kind.PICK_UP, cube.item_id)), cube, "pick up a carry item")
	cube.is_held = true
	assert_null(find.call(_step(MissionStep.Kind.PICK_UP, cube.item_id)), "a held carry item is no target")
	cube.is_held = false
	assert_null(find.call(_step(MissionStep.Kind.TALK, &"nobody")), "unknown NPC")
	assert_null(find.call(_step(MissionStep.Kind.DEFEAT, &"joen")), "an NPC is never a defeat target")
	assert_null(find.call(null))


func test_untracked_shows_nothing() -> void:
	_add_player()
	_add_npc(&"joen", Vector3(0, 0, -15))
	_add_waypoint()
	await wait_physics_frames(5)
	assert_null(_waypoint.target())
	assert_false(_waypoint.shows_marker())
	assert_false(_waypoint.shows_arrow())


func test_target_ahead_shows_diamond_with_distance() -> void:
	await _track_joen_at(Vector3(0, 0, -15))
	assert_true(_waypoint.shows_marker())
	assert_false(_waypoint.shows_arrow())
	var distance: Label = _waypoint.get_node("Distance")
	assert_true(distance.visible)
	assert_eq(distance.text, "15 m")


func test_untracking_hides_it_until_tracked_again() -> void:
	for at: Vector3 in [Vector3(0, 0, -15), Vector3(0, 0, 15)]:
		var npc := await _track_joen_at(at)
		assert_true(_waypoint.shows_marker() or _waypoint.shows_arrow())
		Missions.untrack()
		await wait_process_frames(2)
		assert_null(_waypoint.target())
		assert_false(_waypoint.shows_marker() or _waypoint.shows_arrow())
		assert_false((_waypoint.get_node("Distance") as Label).visible)
		await wait_seconds(1.2)
		assert_null(_waypoint.target(), "the regular recheck finds nothing either")
		Missions.track(&"find_joen")
		await wait_process_frames(2)
		assert_eq(_waypoint.target(), npc)
		assert_true(_waypoint.shows_marker() or _waypoint.shows_arrow())
		for node: Node in [_waypoint, npc, _player]:
			node.free()


func test_target_behind_camera_shows_arrow_with_distance() -> void:
	await _track_joen_at(Vector3(0, 0, 15))
	assert_true(_waypoint.shows_arrow())
	assert_false(_waypoint.shows_marker())
	var distance: Label = _waypoint.get_node("Distance")
	assert_true(distance.visible)
	assert_eq(distance.text, "15 m")
	var screen := Rect2(Vector2.ZERO, (_waypoint.get_node("Marker") as Control).size)
	assert_true(screen.has_point(_waypoint._spot), "arrow kept on screen")


func test_close_target_hides() -> void:
	await _track_joen_at(Vector3(0, 0, -3))
	assert_false(_waypoint.shows_marker())
	assert_false(_waypoint.shows_arrow())


func test_dialogue_hides() -> void:
	await _track_joen_at(Vector3(0, 0, -15))
	assert_true(_waypoint.shows_marker())
	Dialogue.active = true
	await wait_process_frames(2)
	assert_false(_waypoint.shows_marker())


func test_finished_talk_moves_on() -> void:
	await _track_joen_at(Vector3(0, 0, -15))
	Missions.talked_to(&"joen")
	await wait_process_frames(2)
	assert_null(_waypoint.target(), "escort to the forge, which this level lacks")
	assert_false(_waypoint.shows_marker())


func test_toggle_off_hides_and_persists() -> void:
	await _track_joen_at(Vector3(0, 0, -15))
	assert_true(_waypoint.shows_marker())
	Settings.set_waypoint(false)
	await wait_process_frames(2)
	assert_false(_waypoint.shows_marker())
	Settings.save()
	Settings._load()
	assert_false(Settings.get_waypoint())

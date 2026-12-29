extends Node3D

const WAKES := 32.0
const SETTLED := 40.0
const GLIDE_FROM := 34.2
const START_TURN := -2.28
const START_REACH := 2.0
const START_RISE := 0.17
const START_LENS := 40.0
const LIFT := 1.5
const IN_SAND := 0.065
const NEAR := 60.0
const WASH := Vector2(11.0, 9.0)
const WASH_CELL := 0.25
const DAWN_SUN := Vector3(0.62, 0.2, 1.0)
const DAWN_LIGHT := Color(1.0, 0.72, 0.46)
const DAWN_SUN_ENERGY := 1.7
const DAWN_ENERGY := 0.72
const SUN_SPREAD := 9.0
const DAWN_SKY := {
	&"sky_top_color": Color(0.17, 0.26, 0.5),
	&"sky_horizon_color": Color(1.0, 0.68, 0.44),
	&"ground_horizon_color": Color(0.95, 0.66, 0.48),
	&"ground_bottom_color": Color(0.6, 0.48, 0.58),
	&"sky_curve": 0.09,
}

@export var clips: AnimationLibrary
@export var wash: ShaderMaterial

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Sun
@onready var _shore: MeshInstance3D = $Wash

var _player: Player
var _moves: AnimationPlayer
var _day_night: Node3D
var _world: WorldEnvironment
var _rest_air: Environment
var _air: Environment
var _sky: ProceduralSkyMaterial
var _rest_sky: Dictionary = {}
var _rest_spread := 30.0
var _rest_energy := 1.0
var _rest_sun := 1.0
var _modes: Dictionary[Node, ProcessMode] = {}
var _rest_height := 0.0
var _home := Vector3.ZERO
var _goal := Transform3D.IDENTITY
var _goal_shift := 0.0
var _goal_lens := 75.0
var _running := false


func begin(player: Player) -> void:
	_player = player
	_player.move_and_collide(Vector3.DOWN * 4.0)
	_home = _player.global_position
	_player.camera.position = Vector3(0.0, 0.0, _player.spring_arm.spring_length)
	_goal = _player.camera.global_transform
	_goal_shift = _player.camera.h_offset
	_goal_lens = _player.camera.fov


func enter() -> void:
	if _running:
		return
	_running = true
	_player.anim_tree.active = false
	_rest_height = _player.armature.position.y
	_moves = _player.get_node(^"AnimationPlayer")
	_moves.add_animation_library(&"cine", clips)
	_moves.play(&"cine/wake")
	_moves.speed_scale = 0.0
	_camera.far = _player.camera.far
	_camera.current = true
	_wake_scene()
	_take_sky()
	_lay_wash()


func seek(t: float) -> void:
	_moves.seek(clampf(t - WAKES, 0.0, 8.0), true)
	_player.armature.position.y = _rest_height - IN_SAND * (1.0 - smoothstep(34.2, 35.3, t))
	_show_camera(t)
	_show_sky(t)
	_show_wash(t)


func leave() -> void:
	if not _running:
		return
	_running = false
	_moves.stop(true)
	_moves.remove_animation_library(&"cine")
	_moves.speed_scale = 1.0
	_player.armature.position.y = _rest_height
	_player.anim_tree.active = true
	_player.camera.current = true
	for node in _modes:
		if is_instance_valid(node):
			node.process_mode = _modes[node]
	_modes.clear()
	if _world != null:
		_world.environment = _rest_air
		_day_night.sky_anchor.show()
		_day_night.sun_light.light_energy = _rest_sun


func _wake(node: Node) -> void:
	_modes[node] = node.process_mode
	node.process_mode = PROCESS_MODE_ALWAYS


func _wake_scene() -> void:
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc != null and npc.global_position.distance_to(_home) < NEAR:
			for mixer in npc.find_children("*", "AnimationMixer", true, false):
				_wake(mixer)
	var terrain := _player.get_parent().get_node_or_null(^"Terrain3D")
	if terrain != null:
		_wake(terrain)


func _take_sky() -> void:
	_day_night = _player.get_node_or_null(^"../DayNight") as Node3D
	if _day_night == null:
		return
	_day_night.sky_anchor.hide()
	_rest_sun = _day_night.sun_light.light_energy
	_world = _day_night.get_node(^"WorldEnvironment") as WorldEnvironment
	_rest_air = _world.environment
	_air = _rest_air.duplicate()
	_air.sky = _rest_air.sky.duplicate()
	_sky = _rest_air.sky.sky_material.duplicate()
	_air.sky.sky_material = _sky
	_rest_spread = _sky.sun_angle_max
	_rest_energy = _air.background_energy_multiplier
	for property: StringName in DAWN_SKY:
		_rest_sky[property] = _sky.get(property)
	_world.environment = _air
	_sun.light_color = DAWN_LIGHT
	_sun.global_basis = Basis.looking_at(-DAWN_SUN.normalized())


func _show_camera(t: float) -> void:
	var u := clampf((t - GLIDE_FROM) / (SETTLED - GLIDE_FROM), 0.0, 1.0)
	var glide := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var drift := smoothstep(30.0, GLIDE_FROM + 1.0, t)
	var turn := lerpf(START_TURN + drift * 0.1, 0.0, glide)
	var end_reach := Vector2(_goal.origin.x - _home.x, _goal.origin.z - _home.z).length()
	var reach := lerpf(START_REACH - drift * 0.12, end_reach, glide)
	var high := pow(sin(PI * smoothstep(0.1, 1.0, u)), 2.0)
	var rise := lerpf(START_RISE + drift * 0.03, _goal.origin.y - _home.y, glide) + LIFT * high
	var spot := _home + Vector3(sin(turn) * reach, rise, cos(turn) * reach)
	var chest := Vector3(0.0, lerpf(0.2, 0.62, smoothstep(34.0, 38.8, t)), lerpf(-0.12, 0.0, glide)) + Vector3(0.0, remap(_goal_lens, 60.0, 100.0, 0.34, 0.72), -1.2) * high
	var watching := Basis.looking_at(_home + chest - spot)
	var settle := smoothstep(0.55, 1.0, u)
	var turned := Basis(watching.get_rotation_quaternion().slerp(_goal.basis.get_rotation_quaternion(), settle))
	_camera.global_transform = _goal if u >= 1.0 else Transform3D(turned, spot)
	_camera.h_offset = _goal_shift * settle
	_camera.fov = lerpf(START_LENS, _goal_lens, glide)


func _show_sky(t: float) -> void:
	if _world == null:
		return
	var day := smoothstep(33.6, SETTLED - 0.1, t)
	for property: StringName in DAWN_SKY:
		_sky.set(property, lerp(DAWN_SKY[property], _rest_sky[property], day))
	_sky.sun_angle_max = lerpf(SUN_SPREAD, _rest_spread, day)
	var energy := lerpf(DAWN_ENERGY, _rest_energy, day)
	_air.background_energy_multiplier = energy
	_air.ambient_light_energy = energy
	_day_night.sun_light.light_energy = _rest_sun * day
	_sun.light_energy = DAWN_SUN_ENERGY * (1.0 - day)
	_sun.visible = day < 1.0


func _lay_wash() -> void:
	var terrain := _player.get_parent().get_node_or_null(^"Terrain3D")
	_shore.visible = terrain != null
	if terrain == null:
		return
	var data: Object = terrain.get(&"data")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := int(WASH.x / WASH_CELL)
	var along := int(WASH.y / WASH_CELL)
	for z in along + 1:
		for x in across + 1:
			var at := Vector2((x / float(across) - 0.5) * WASH.x, (z / float(along)) * WASH.y - 1.8)
			var ground: float = data.get_height(_home + Vector3(at.x, 0.0, at.y))
			tool.add_vertex(Vector3(at.x, ground - _home.y + 0.02, at.y))
	for z in along:
		for x in across:
			var a := z * (across + 1) + x
			for index: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(index)
	_shore.mesh = tool.commit()
	_shore.global_position = _home


func _show_wash(t: float) -> void:
	var reach := 6.2 - 6.9 * smoothstep(29.4, 31.7, t) + 7.2 * smoothstep(32.3, 36.2, t)
	wash.set_shader_parameter(&"clock", t)
	wash.set_shader_parameter(&"edge", reach)
	wash.set_shader_parameter(&"fade", 1.0 - smoothstep(36.0, 38.6, t))

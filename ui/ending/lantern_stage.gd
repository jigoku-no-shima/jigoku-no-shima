extends Node3D

const Hands := preload("res://characters/npcs/lantern_hands.gd")
const ACTS := preload("res://ui/ending/lantern_kneel.res")
const HandLantern := preload("res://ui/ending/hand_lantern.gd")
const SOUNDS := preload("res://ui/ending/lantern_sounds.tres")
const GLOW := preload("res://ui/ending/lantern_glow.gdshader")
const MUSIC := preload("res://assets/music/start.mp3")
const Spot := preload("res://systems/audio/spot_sound.gd")
const BIOME_MUSIC := &"biome_music"

const CREW: Array[StringName] = [&"genzo", &"mitsu", &"farmer", &"hisako", &"kazuo", &"kairi", &"", &"fisherman", &"tetsu", &"joen", &"yohei"]
const MIDDLE := 212.8
const APART := 0.82
const SHORE_FROM := 473.4
const SHORE_TO := 462.0
const DRY := 0.575
const SEA := 0.543
const CALM_SEA := {&"whitecaps": 0.03, &"wave_height": 0.22, &"breaker_height": 0.12, &"wash_height": 0.04, &"shallow_alpha": 0.9}

const STARTS: Array[float] = [8.3, 8.6, 8.05, 7.5, 7.65, 8.9, 8.0, 8.45, 8.2, 9.1, 7.95]
const HERO := "hero"
const EYES := ^"Armature/Skeleton3D/LeafHair"
const EYES_SHUT := 0.86
const LOOK_BEFORE := 2.2
const OTHERS_QUIETER := 3.0
const FAR_VOLUME := -10.0
const SKIPPED := 1.0
const FRONT_AT := 7.2
const WATER_AT := 16.0
const RISE_AT := 22.5
const RISE_SECONDS := 19.0
const ENDS_AT := 41.0

const TALL := 0.26
const HALF_PAPER := 0.193
const GRIP := 0.24
const PALM_BACK := 0.03
const PALM_ROOM := 0.022
const HERO_ROOM := 0.03
const OPENS := 0.3
const SHORE_REACH := 0.74
const RAFT_FOOT := 0.011
const FILM := 0.035
const NEAR_STEP := 0.12
const FAR_STEP := 0.003
const TURNS := 24
const TURN := 0.03
const DRIFT := 36.0
const SEA_LAYER := 1 << 19
const MORE := 190
const LAMP := 0.6
const FIRST_LIGHT := 24.5
const LAST_LIGHT := 38.0
const EYE := Vector3(217.8, 0.0, 476.0)
const VIEW := 16.0
const SPREAD := 36.0
const MOON_CLOCK := 0.5
const DAWN_CLOCK := 0.835
const WARM := Color(1.0, 0.66, 0.34)
const STREAM := Vector3(0.0, 0.0, 0.35)
const FAN := 0.05
const LANE_STEP := 0.02
const BESIDE := 0.9
const LANE_LONG := 190.0
const TRIES := 40

var _player: Player
var _day_night: Node3D
var _camera: Camera3D
var _sea: MeshInstance3D
var _rest_sea: Material
var _rest_layers := 1
var _woken: Array[Dictionary] = []
var _places: Dictionary[Node3D, Transform3D] = {}
var _player_yaw := 0.0
var _put_away: Array[Node3D] = []
var _markers: Array[Sprite3D] = []
var _people: Array[Dictionary] = []
var _others: Array[Dictionary] = []
var _looks: Array[ShaderMaterial] = []
var _halo_look: ShaderMaterial
var _streak_look: ShaderMaterial
var _center := Vector3.ZERO
var _faces: OmniLight3D
var _far := AudioStreamPlayer.new()
var _shown := 0.0


func begin(player: Player) -> void:
	_player = player
	_make_looks()
	_wake_scene()
	_gather()
	_make_others()
	if _day_night != null:
		_day_night.set_night()
		_set_clock(MOON_CLOCK)
	_camera = Camera3D.new()
	_camera.far = _player.camera.far
	add_child(_camera)
	_camera.current = true
	_faces = OmniLight3D.new()
	_faces.light_color = WARM
	_faces.omni_range = 9.0
	_faces.omni_attenuation = 0.7
	add_child(_faces)
	_faces.global_position = _center + Vector3(0.0, 1.1, 3.4)
	_far.stream = SOUNDS.far_lights
	_far.bus = &"SFX"
	_far.volume_db = FAR_VOLUME
	_far.process_mode = PROCESS_MODE_ALWAYS
	add_child(_far)
	var music := get_tree().get_first_node_in_group(BIOME_MUSIC)
	if music != null:
		music.play_override(MUSIC)


func show_at(time: float) -> void:
	for person in _people:
		_show_person(person, time)
	for lantern in _others:
		_show_other(lantern, time)
	_faces.light_energy = 0.55 * smoothstep(FRONT_AT - 0.1, FRONT_AT, time) * (1.0 - smoothstep(WATER_AT + 2.0, RISE_AT, time) * 0.5) * (1.0 - smoothstep(RISE_AT - 0.1, RISE_AT, time))
	_hear_far_lights(time)
	_show_camera(time)
	for lantern: Dictionary in _people + _others:
		_show_light(lantern)


func finish() -> void:
	for person in _people:
		if is_instance_valid(person["pose"]):
			person["pose"].free()
		if is_instance_valid(person["gestures"]):
			person["gestures"].open_hands(0.0)
	for node in _places:
		if is_instance_valid(node):
			_let_kneel(node, false)
			node.global_transform = _places[node]
			node.reset_physics_interpolation()
	_player.armature.rotation.y = _player_yaw
	_player.get_node(EYES).shut = 0.0
	_player.velocity = Vector3.ZERO
	for thing in _put_away:
		if is_instance_valid(thing):
			thing.show()
	for marker in _markers:
		if is_instance_valid(marker):
			marker.layers = 1
	for woken in _woken:
		if is_instance_valid(woken["node"]):
			woken["node"].process_mode = woken["mode"]
	if _sea != null:
		_sea.material_override = _rest_sea
		_sea.layers = _rest_layers
	if _day_night != null:
		_day_night.set_sunrise()
		_set_clock(DAWN_CLOCK)
	_player.camera.current = true
	var music := get_tree().get_first_node_in_group(BIOME_MUSIC)
	if music != null:
		music.clear_override()


func _set_clock(clock: float) -> void:
	var timer: Timer = _day_night.timer
	var whole := timer.wait_time
	timer.start(maxf(whole * (_day_night.phase + 1.0 - clock * _day_night.DAY_PHASES), 0.1))
	timer.wait_time = whole
	_day_night.snap_light()


func _make_looks() -> void:
	_looks = HandLantern.looks()
	_halo_look = ShaderMaterial.new()
	_halo_look.shader = GLOW
	_halo_look.render_priority = 1
	_halo_look.set_shader_parameter(&"strength", 0.32)
	_streak_look = _halo_look.duplicate()
	_streak_look.set_shader_parameter(&"on_water", true)
	_streak_look.set_shader_parameter(&"strength", 0.8)


func _wake(node: Node) -> void:
	_woken.append({"node": node, "mode": node.process_mode})
	node.process_mode = PROCESS_MODE_ALWAYS


func _wake_scene() -> void:
	_wake(_player.armature)
	var map := _player.get_parent()
	for particles in map.find_children("*", "GPUParticles3D", true, false):
		_wake(particles)
	for path: NodePath in [^"Terrain3D", ^"Village/WindowLights"]:
		var node := map.get_node_or_null(path)
		if node != null:
			_wake(node)
	_day_night = map.get_node_or_null(^"DayNight") as Node3D
	_sea = map.get_node_or_null(^"Sea/Near") as MeshInstance3D
	_hide(map.get_node_or_null(^"Sea/Crown") as Node3D)
	if _sea != null:
		_rest_sea = _sea.material_override
		_rest_layers = _sea.layers
		_sea.layers = SEA_LAYER
		_sea.material_override = _rest_sea.duplicate()
		for part: StringName in CALM_SEA:
			_sea.material_override.set_shader_parameter(part, CALM_SEA[part])


func _gather() -> void:
	var found: Dictionary[StringName, NPC] = {}
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		found[(node as NPC).npc_id] = node
	_player_yaw = _player.armature.rotation.y
	for place in CREW.size():
		var who: Node3D = _player if CREW[place] == &"" else found.get(CREW[place])
		if who == null:
			continue
		_places[who] = who.global_transform
	var shore: Array[Vector3] = []
	for place in CREW.size():
		shore.append(_shore_at(MIDDLE + (place - (CREW.size() - 1) * 0.5) * -APART))
	for place in CREW.size():
		var who: Node3D = _player if CREW[place] == &"" else found.get(CREW[place])
		if who == null:
			continue
		var act := ACTS.get_animation(_act_name(place) + "_kneel")
		var at := _ground(Vector3(shore[place].x, 0.0, shore[place].z + maxf(SHORE_REACH - _reach(act), 0.0)))
		who.global_transform = Transform3D(Basis.IDENTITY, at)
		who.reset_physics_interpolation()
		if who == _player:
			_player.armature.rotation.y = _player.yaw_toward(at + Vector3.BACK)
		_center += at / CREW.size()
		_dress(who, at, place)
	_set_lanes()


func _shore_at(x: float) -> Vector3:
	var z := SHORE_FROM
	while z > SHORE_TO:
		var spot := _ground(Vector3(x, 0.0, z))
		if spot.y > DRY:
			return spot
		z -= 0.2
	return Vector3(x, DRY, 470.0)


func _ground(spot: Vector3) -> Vector3:
	var skip: Array[RID] = []
	for body in _places:
		skip.append((body as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(Vector3(spot.x, 6.0, spot.z), Vector3(spot.x, -2.0, spot.z), 1, skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3(spot.x, 0.0, spot.z)


func _reach(act: Animation) -> float:
	return act.position_track_interpolate(act.find_track(^"Lantern", Animation.TYPE_POSITION_3D), act.length).z


func _set_lanes() -> void:
	var order := _people.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"].x < b["at"].x)
	var least := -INF
	for person: Dictionary in order:
		var at: Vector3 = person["at"]
		var wanted := maxf((at.x - MIDDLE) * FAN, least + LANE_STEP)
		var slope := _free_slope(at + Vector3.BACK * _reach(person["act"]), wanted, least + LANE_STEP)
		person["way"] = Vector3(slope, 0.0, 1.0).normalized()
		least = slope


func _free_slope(from: Vector3, wanted: float, least: float) -> float:
	for step in TURNS:
		for slope: float in [wanted + step * TURN, wanted - step * TURN]:
			if slope >= least and _is_open(from, Vector3(slope, 0.0, 1.0).normalized()):
				return slope
	return wanted


func _is_open(from: Vector3, way: Vector3) -> bool:
	var side := way.cross(Vector3.UP) * 0.35
	var along := 0.0
	while along < DRIFT:
		for off: Vector3 in [Vector3.ZERO, side, -side]:
			if _ground(from + way * along + off).y > SEA - 0.01 + maxf(0.05 - along * 0.1, -0.1):
				return false
		along += 0.4
	return true


func _act_name(place: int) -> String:
	return HERO if CREW[place] == &"" else String(CREW[place])


func _dress(who: Node3D, at: Vector3, place: int) -> void:
	var skeleton: Skeleton3D
	if who is NPC:
		skeleton = who.get_node_or_null(^"Model/Armature/Skeleton3D")
		if who.bubble != null:
			who.bubble.hide_now()
		for marker: Sprite3D in who.find_children("*", "Sprite3D", false, false):
			marker.layers = 0
			_markers.append(marker)
	else:
		skeleton = who.get_node(^"Armature/Skeleton3D")
		var gear := _player.equipment
		for grip: Node3D in [gear.right_hand, gear.left_hand, gear.weapon_grip, gear.left_weapon_grip, gear.waist_left]:
			if grip != null:
				for model in grip.get_children():
					_hide(model as Node3D)
	var pose: Hands = null
	var gestures: NpcGestures = null
	if skeleton != null:
		_wake(skeleton)
		for tool: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", true, false):
			if tool.bone_name.begins_with("tool") or tool.bone_name in ["line", "float"]:
				_hide(tool)
		for cane in skeleton.find_children("cane*", "Node3D", true, false):
			_hide(cane)
		pose = Hands.new()
		pose.clip = ACTS.get_animation(_act_name(place) + "_stand")
		skeleton.add_child(pose)
		if who is NPC and who.gestures != null:
			gestures = who.gestures
			_let_kneel(who, true)
			gestures._rest()
			gestures.open_hands()
			_woken.append({"node": gestures, "mode": gestures.process_mode})
			gestures.process_mode = PROCESS_MODE_DISABLED
			gestures.active = true
			skeleton.process_mode = PROCESS_MODE_ALWAYS
			skeleton.move_child(pose, gestures.get_index())
	var lantern := _make_lantern(true, HandLantern.size_for(CREW[place]))
	var act := ACTS.get_animation(_act_name(place) + "_kneel")
	lantern.merge({"pose": pose, "size": HandLantern.size_for(CREW[place]), "gestures": gestures, "at": at, "who": _act_name(place), "act": act, "track": act.find_track(^"Lantern", Animation.TYPE_POSITION_3D), "starts": STARTS[place], "pace": 0.9 + 0.2 * absf(sin(place * 5.1)), "phase": place * 1.7, "spin": -0.6, "beats": _beats(act)})
	_people.append(lantern)


func _let_kneel(who: Node, on: bool) -> void:
	var skirt := who.get_node_or_null(^"Skirt")
	if skirt != null:
		skirt.kneels = on


func _hide(thing: Node3D) -> void:
	if thing != null and thing.visible:
		thing.hide()
		_put_away.append(thing)


func _make_lantern(near: bool, size: float = HandLantern.SIZE) -> Dictionary:
	var root := HandLantern.make(size, _looks)
	add_child(root)
	var halo := _quad(_halo_look, root)
	halo.position.y = TALL * 0.5
	var streak := _quad(_streak_look, self)
	var light: OmniLight3D = null
	if near:
		light = OmniLight3D.new()
		light.light_color = WARM
		light.omni_range = 2.4
		light.light_energy = LAMP
		light.light_cull_mask &= ~SEA_LAYER
		light.position.y = TALL * 0.6
		root.add_child(light)
	return {"root": root, "halo": halo, "streak": streak, "light": light}


func _quad(look: Material, parent: Node3D) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = look
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 8.0
	parent.add_child(quad)
	return quad


func _make_others() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var taken := _lanes()
	for i in MORE:
		var lantern := _make_lantern(false)
		var far := 0.0
		for attempt in TRIES:
			far = lerpf(24.0, 175.0, pow(dice.randf(), 1.25))
			var angle := deg_to_rad(VIEW + dice.randf_range(-SPREAD, SPREAD))
			lantern["to"] = EYE + Vector3(sin(angle), 0.0, cos(angle)) * far + Vector3.UP * SEA
			if _has_room(taken, lantern["to"]):
				break
		_take_room(taken, lantern["to"])
		lantern["step"] = far * FAR_STEP + 0.08
		lantern["phase"] = dice.randf() * TAU
		lantern["spin"] = lantern["phase"]
		lantern["lights_at"] = lerpf(FIRST_LIGHT, LAST_LIGHT, dice.randf())
		_others.append(lantern)


func _lanes() -> Dictionary[Vector2i, PackedVector2Array]:
	var taken: Dictionary[Vector2i, PackedVector2Array] = {}
	for person in _people:
		var time: float = person["starts"] + person["act"].get_marker_time(&"free")
		var from := _lane(person, time)
		var last := from
		while from.distance_to(last) < LANE_LONG:
			_take_room(taken, last - STREAM * (time - ENDS_AT))
			time += 0.05
			last = _lane(person, time)
	return taken


func _has_room(taken: Dictionary[Vector2i, PackedVector2Array], at: Vector3) -> bool:
	var spot := Vector2(at.x, at.z)
	var cell := Vector2i((spot / BESIDE).floor())
	for x in range(-1, 2):
		for z in range(-1, 2):
			for other in taken.get(cell + Vector2i(x, z), PackedVector2Array()):
				if spot.distance_to(other) < BESIDE:
					return false
	return true


func _take_room(taken: Dictionary[Vector2i, PackedVector2Array], at: Vector3) -> void:
	var spot := Vector2(at.x, at.z)
	var cell := Vector2i((spot / BESIDE).floor())
	var there: PackedVector2Array = taken.get(cell, PackedVector2Array())
	there.append(spot)
	taken[cell] = there


func _lane(person: Dictionary, time: float) -> Vector3:
	var act: Animation = person["act"]
	var starts: float = person["starts"]
	var way: Vector3 = person["way"]
	var spot: Vector3 = person["at"] + act.position_track_interpolate(person["track"], clampf(time - starts, 0.0, act.length))
	return spot + way * 0.1 * pow(maxf(time - starts - act.get_marker_time(&"free"), 0.0), 1.75) * float(person["pace"])


func _show_person(person: Dictionary, time: float) -> void:
	var at: Vector3 = person["at"]
	var act: Animation = person["act"]
	var starts: float = person["starts"]
	var touch := starts + act.get_marker_time(&"touch")
	var let_go := starts + act.get_marker_time(&"free")
	var looks := maxf(RISE_AT - LOOK_BEFORE + sin(float(person["phase"])) * 0.7, starts + act.length)
	_pose_person(person, time, starts, looks)
	var spot := _lane(person, time)
	if time < starts:
		var stand := ACTS.get_animation(String(person["who"]) + "_stand")
		spot = at + stand.position_track_interpolate(stand.find_track(^"Lantern", Animation.TYPE_POSITION_3D), person["pose"].time)
	if time > touch - 0.6:
		var bed := _ground(spot).y
		var water := _water(person, spot, NEAR_STEP)
		var lies := maxf(bed + RAFT_FOOT, water - FILM * (1.0 - smoothstep(0.06, 0.14, water - bed)))
		spot.y = lerpf(spot.y, lies, smoothstep(touch - 0.6, touch, time))
	_float(person, spot, time, smoothstep(touch, let_go + 0.4, time))
	_hold(person, 1.0 - smoothstep(let_go, let_go + OPENS, time))
	var clasp := starts + act.get_marker_time(&"clasp")
	var lids := smoothstep(clasp, clasp + 0.9, time) * (1.0 - smoothstep(looks, looks + 1.2, time))
	if person["gestures"] != null:
		person["gestures"]._set_lids(&"lid_top", lids)
	elif person["who"] == HERO:
		_player.get_node(EYES).shut = lids * EYES_SHUT
	_play_sounds(person, time - starts, spot)


## Palms stay on both sides of the paper until he lets go
func _hold(person: Dictionary, amount: float) -> void:
	var pose: Hands = person["pose"]
	if pose == null:
		return
	var size: float = person["size"]
	var middle: Vector3 = person["root"].global_position + Vector3(0.0, GRIP * size, -PALM_BACK)
	var half := Vector3.RIGHT * (HALF_PAPER * size + (HERO_ROOM if person["who"] == HERO else PALM_ROOM - (HandLantern.THIN_HANDS.get(StringName(person["who"]), 0.0) as float)))
	pose.reach = amount
	pose.goals = [middle + half, middle - half]


func _play_sounds(person: Dictionary, into: float, lantern: Vector3) -> void:
	var beats: Array = person["beats"]
	while not beats.is_empty() and into >= (beats[0][0] as float):
		var beat: Array = beats.pop_front()
		if beat[1] != null and into < (beat[0] as float) + 1.0:
			Spot.play_at(self, beat[1], lantern if beat[2] else person["at"], 30.0, beat[3] - (0.0 if person["who"] == HERO else OTHERS_QUIETER))


func _beats(act: Animation) -> Array:
	return [
		[act.get_marker_time(&"knee1"), SOUNDS.sand, false, -13.0],
		[act.get_marker_time(&"knee2"), SOUNDS.sand_soft, false, -13.0],
		[act.get_marker_time(&"touch"), SOUNDS.touch, true, -4.5],
		[act.get_marker_time(&"free"), SOUNDS.let_go, true, -7.0],
		[act.get_marker_time(&"free") + 1.2, SOUNDS.sit, false, -9.0],
		[act.get_marker_time(&"clasp"), SOUNDS.cloth, false, -7.0],
	]


func _hear_far_lights(time: float) -> void:
	if time - _shown > SKIPPED:
		create_tween().tween_property(_far, ^"volume_db", -60.0, 0.4)
	elif _shown < FIRST_LIGHT and time >= FIRST_LIGHT and _far.stream != null:
		_far.play()
	_shown = time


func _pose_person(person: Dictionary, time: float, starts: float, looks: float) -> void:
	var pose: Hands = person["pose"]
	if pose == null:
		return
	var act: Animation = person["act"]
	var part := "stand"
	var into := time - starts
	if time >= looks:
		part = "look"
		into = time - looks
	elif into >= act.length:
		part = "pray"
		into = fposmod(into - act.length, ACTS.get_animation(String(person["who"]) + "_pray").length)
	elif into >= 0.0:
		part = "kneel"
	var clip := ACTS.get_animation(String(person["who"]) + "_" + part)
	if part == "look" and into > clip.length:
		into -= clip.length
		clip = ACTS.get_animation(String(person["who"]) + "_watch")
		into = fposmod(into, clip.length)
	elif part == "stand":
		into = fposmod(into, clip.length)
	pose.clip = clip
	pose.time = into


func _show_other(lantern: Dictionary, time: float) -> void:
	var lit := smoothstep(0.0, 2.5, time - float(lantern["lights_at"]))
	var to: Vector3 = lantern["to"]
	var spot := to + STREAM * (time - ENDS_AT)
	if lit > 0.0:
		spot.y = _water(lantern, spot, lantern["step"])
	_float(lantern, spot, time, 1.0)
	lantern["root"].visible = lit > 0.0
	lantern["power"] *= lit


func _float(lantern: Dictionary, at: Vector3, time: float, wet: float) -> void:
	var phase: float = lantern["phase"]
	var root: Node3D = lantern["root"]
	at.y += wet * 0.005 * sin(time * 1.3 + phase)
	root.global_transform = Transform3D(Basis.from_euler(Vector3(sin(time * 1.1 + phase) * 0.05, float(lantern["spin"]) + time * 0.05, cos(time * 0.9 + phase) * 0.05) * wet), at)
	lantern["wet"] = wet
	lantern["power"] = 0.92 + 0.08 * sin(time * 7.0 + phase * 3.0) * sin(time * 4.3 + phase)


func _water(lantern: Dictionary, at: Vector3, step: float) -> float:
	if _sea == null:
		return SEA
	var now: float = _sea._clock
	var from: float = lantern.get("from", INF)
	var to: float = lantern.get("until", -INF)
	if now < from or now > to:
		lantern["low"] = lantern["high"] if now >= from and now < to + step else _sea_height(at, now)
		from = now
		to = now + step * randf_range(0.7, 1.3)
		lantern["high"] = _sea_height(at, to)
		lantern["from"] = from
		lantern["until"] = to
	return lerpf(lantern["low"], lantern["high"], (now - from) / (to - from))


func _sea_height(at: Vector3, clock: float) -> float:
	return _sea.global_position.y + _sea._level.height(Vector2(at.x, at.z), _sea.material_override, clock)


func _show_light(lantern: Dictionary) -> void:
	var at: Vector3 = lantern["root"].global_position
	var to_eye := _camera.global_position - at
	var away := to_eye.length()
	var power: float = lantern["power"]
	var halo: MeshInstance3D = lantern["halo"]
	halo.scale = Vector3.ONE * maxf(0.95, away * 0.036)
	halo.set_instance_shader_parameter(&"power", power)
	halo.set_instance_shader_parameter(&"level", at.y)
	var streak: MeshInstance3D = lantern["streak"]
	var flat := Vector3(to_eye.x, 0.0, to_eye.z)
	var wet: float = lantern["wet"]
	streak.visible = wet > 0.0 and power > 0.0 and flat.length() > 0.5
	if streak.visible:
		var wide := maxf(0.75, away * 0.024)
		var long := clampf(away * 0.14, 0.9, 9.0) + wide * 2.0
		var toward := flat.normalized()
		var side := Vector3.UP.cross(toward)
		streak.global_transform = Transform3D(Basis(side * wide * 2.0, -toward * long, Vector3.UP), at + toward * (long * 0.5 - wide))
		streak.set_instance_shader_parameter(&"power", power * wet)
		streak.set_instance_shader_parameter(&"level", at.y)
		streak.set_instance_shader_parameter(&"pool", Vector2(wide, long))
	if lantern["light"] != null:
		lantern["light"].light_energy = LAMP * power


func _show_camera(time: float) -> void:
	if time < FRONT_AT:
		var along := time / FRONT_AT
		_look(_center + Vector3(5.6 - along * 1.0, 1.55, -5.4 + along * 0.6), _center + Vector3(-0.8, 0.62, 1.2), 46.0)
	elif time < WATER_AT:
		var along := (time - FRONT_AT) / (WATER_AT - FRONT_AT)
		_look(_center + Vector3(3.9 - along * 1.5, 0.95 - along * 0.2, 3.3), _center + Vector3(-0.3 - along * 0.4, 0.42 - along * 0.14, 0.0), 40.0)
	elif time < RISE_AT:
		var along := (time - WATER_AT) / (RISE_AT - WATER_AT)
		_look(_center + Vector3(-1.4 + along * 1.0, 0.5 + along * 0.12, 7.2 + along * 1.2), _center + Vector3(0.1, 0.42, 0.0), 42.0)
	else:
		var along := _smoother((time - RISE_AT) / RISE_SECONDS)
		var drift := maxf(time - RISE_AT - RISE_SECONDS, 0.0) * 0.12
		var spot := (_center + Vector3(0.4, 1.7, -6.4)).lerp(_center + Vector3(5.0, 13.0, 6.0), along) + Vector3(0.0, 0.0, drift)
		var turn := Vector3(deg_to_rad(-6.0 - 7.0 * sin(along * PI) - 3.0 * along), PI + deg_to_rad(lerpf(2.0, 16.0, along)), 0.0)
		_camera.fov = lerpf(50.0, 58.0, along)
		_camera.global_transform = Transform3D(Basis.from_euler(turn), spot)


func _look(from: Vector3, at: Vector3, lens: float) -> void:
	_camera.fov = lens
	_camera.look_at_from_position(from, at)


func _smoother(amount: float) -> float:
	var x := clampf(amount, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

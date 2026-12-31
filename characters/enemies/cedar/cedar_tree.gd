## What Cedar becomes: a tree that sleeps where he fell, for good. Hidden until he is beaten.
## His small heart beats in the hollow, a touch sends gold light through his bark and his roots
## into the forest, and his sapling grows with the story,
## one size at a time, after a full day and only while the player is far away
extends StaticBody3D

const Look := preload("res://characters/enemies/cedar/cedar_look.gd")
const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const Sapling := preload("res://characters/enemies/cedar/sapling.gd")
const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const Rooted := preload("res://characters/enemies/cedar/cedar_rooted.gd")
const RootLight := preload("res://characters/enemies/cedar/root_light.gd")
const TouchAct := preload("res://characters/player/touch_act.gd")
const TouchView := preload("res://characters/enemies/cedar/cedar_touch_view.gd")
const TalkPose := preload("res://systems/talk/talk_pose.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const ACORN := preload("res://assets/forest/acorn.glb")
const BEATEN_BY := &"sticky_situation"
const TRUTH := &"the_truth"
const LANTERNS := &"lantern_night"
const SAP := &"tree_sap"
const BODY_LAYER := 2
const ALL_BUT_PLAYER := 1
const REACH_LAYER := 8
const FARTHEST := 8.5
const SAPLING_ROOM := 2.1
const ROOTS := 0.8
const ARM := 0.33
const HEADROOM := 0.12
const SIDES: Array[float] = [0.0, 6.0, -6.0, 12.0, -12.0, 18.0, -18.0, 24.0, -24.0, 32.0, -32.0, 40.0, -40.0, 50.0, -50.0]
const STEPS_BACK: Array[float] = [0.0, 0.06, 0.12, 0.18, 0.24, 0.3]
const HAND_REACHES := 0.6
const EASY_REACH := 0.4
const LEANING := 2.0
const IN_EARTH := 0.4
const FEET := 0.14
const BESIDE := 0.35
const FRONT_GIRTH := 0.48
const SIDE_GIRTH := 0.77
const PERIOD := 3.0
const HEARD_WITHIN := 7.0
const VEIN_SECONDS := 1.9
const VEIN_FROM := 0.5
const VEIN_TOP := 7.5
const FAR := 60.0
const BIGGEST := 3
const ACORN_AGAIN := 3
const ACORN_FALL := 2.0
const ACORN_FALLS := 0.85
const ACORN_LIGHT := 0.46
const ACORN_OFF := Vector3(0.55, 1.45, -0.3)
const ACORN_TURNS := Vector3(5.0, 0.0, 3.0)
const ACORN_SIZE := 2.2
const ACORN_ROUND := 0.035 * ACORN_SIZE
const ACORN_BOX := Vector3(0.07, 0.09, 0.07) * ACORN_SIZE
const ACORN_GLOW := Color(1.0, 0.72, 0.3)
const ACORN_STAYS := 40.0
const ACORN_PITCH := 1.7
const CLOSED := deg_to_rad(84.0)
const OPENS := 3.0
const STAYS := 3.4
const STAYS_SHORT := 1.2
const FACE_OUT := 0.5
const FACE_UP := 2.4
const ASIDE := deg_to_rad(28.0)
const BEHIND := deg_to_rad(95.0)
const AWAY := 0.015
const RISES_AFTER := 0.5
const SPEAKS_AFTER := 0.9
const NODS := deg_to_rad(9.0)
const BREATHES := 0.16
const LIVELY_WITHIN := 22.0
const ROOM_FOR_LEAVES := 0.42
const LINES: Array[Array] = [
	["The bark is warm. Deep inside, something still beats.", "He isn't gone. He is only asleep.", "The whole forest is quiet, as if not to wake him."],
	["Everyone here had something to hide. Not Kairi, and not him.", "\"It just isn't fair,\" he said. He was right.", "His heart beats slowly. Nobody bothers him anymore."],
	["He sleeps well. You can hear it in his heart.", "The blossom smells of rain and sap. He would hate it.", "A tree with a flower on it. It suits him."],
]
const GROWN_LINES: Array[String] = ["", "His sapling has grown a little while he sleeps.", "His sapling is taller again. It has his leaves."]
const BLOSSOM_LINE := "His first new blossom opens."
const ACORN_LINE := "Even asleep, he can smell tree sap."
const THUD := preload("res://assets/sfx/player/body_falls.wav")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const AcornView := preload("res://characters/enemies/cedar/acorn_view.gd")
const SEAT_BACK := 0.3
const LOOKS_ASIDE: Array[float] = [50.0, -50.0, 80.0, -80.0, 0.0]

@export var bark_sound: AudioStream
@export var leaves_sound: AudioStream
@export var blossom_sound: AudioStream
@export var rustle_sound: AudioStream
@export var acorn_sound: AudioStream

var standing := false

var _look: Look
var _leaves: GPUParticles3D
var _petals: GPUParticles3D
var _root_light: RootLight
var _faces: PackedVector3Array = []
var _heaps: Array[MeshInstance3D] = []
var _petal_rests: Dictionary[Node3D, Basis] = {}
var _place: Transform3D
var _size := 1
var _told := 1
var _waited := 0.0
var _age := -1.0
var _bloomed := false
var _opened := 0.0
var _breeze := 0.0
var _flower_rest := Basis()
var _acorn_seen := false
var _touches: Array[int] = [0, 0, 0]
var _clock := 0.0
var _glow := 0.0
var _act: HandAct
var _view: Node
var _pose: SkeletonModifier3D
var _word_tween: Tween
var _unsaid := ""

@onready var _model: Node3D = $Model
@onready var _bark: StaticBody3D = $Bark
@onready var _blossom: Node3D = $Blossom
@onready var _blossom_light: OmniLight3D = $Blossom/Light
@onready var _thump: AudioStreamPlayer3D = $Thump
@onready var _words: Control = $Words/Panel
@onready var _line: Label = $Words/Panel/Column/Line
@onready var _day_night: Node = get_node_or_null(^"../../DayNight")
@onready var _sapling: Sapling = get_node_or_null(^"../Sapling") as Sapling


func _ready() -> void:
	_place = global_transform
	hide()
	_words.modulate.a = 0.0
	_words.hide()
	for petal: Node3D in _blossom.find_children("petal_*", "", true, false) + _blossom.find_children("inner_*", "", true, false):
		_petal_rests[petal] = petal.basis
	_flower_rest = _blossom.basis
	Missions.changed.connect(_show_blossom)
	Save.register("cedar_tree", self)
	_stand_if_beaten.call_deferred()


func _stand_if_beaten() -> void:
	if Missions.is_done(BEATEN_BY) and not standing:
		stand()


func spot() -> Vector3:
	return _place.origin


## Where he will stand: where he falls, but inside his ring, off his sapling and with all his roots on the ground
func take_place(from: Vector3, toward: Node3D, ignored: Array[RID] = []) -> void:
	var middle := _place.origin
	var off := ((from - middle) * Vector3(1.0, 0.0, 1.0)).limit_length(FARTHEST)
	var at := middle + off
	if _sapling != null:
		var gap := (at - _sapling.global_position) * Vector3(1.0, 0.0, 1.0)
		if gap.length() < SAPLING_ROOM:
			var out := gap.normalized() if gap.length() > 0.05 else Vector3.BACK
			at = _sapling.global_position + out * SAPLING_ROOM
	var lowest := INF
	for i in 7:
		var foot := at if i == 6 else at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0) * ROOTS
		lowest = minf(lowest, _ground(Vector3(foot.x, from.y, foot.z), ignored))
	at.y = lowest
	_place.origin = at
	if toward != null:
		var way := toward.global_position - at
		settle_at(atan2(-way.x, -way.z))
	_pose_ahead()


func settle_at(turn: float) -> void:
	_place.basis = Basis(Vector3.UP, turn)


func _ground(at: Vector3, ignored: Array[RID] = []) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 8.0, ALL_BUT_PLAYER, ignored)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else at.y


func stand() -> void:
	standing = true
	global_transform = _place
	reset_physics_interpolation()
	collision_layer = 1
	_bark.collision_layer = REACH_LAYER
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	_pose_ahead()
	_leaves = LeafBurst.make(26, 5.0, true, Vector3(2.0, 0.6, 1.6), Vector2(0.1, 0.5), 0.35)
	_leaves.explosiveness = 0.55
	add_child(_leaves)
	_leaves.position = Vector3.UP * 5.2
	_petals = _make_petals()
	_heap_earth()
	_root_light = RootLight.new()
	add_child(_root_light)
	show()
	_show_blossom()
	if _sapling != null:
		_sapling.set_size(_size)
	_make_room()


func _pose_ahead() -> void:
	if _look != null:
		return
	_look = Look.new()
	add_child(_look)
	var player := _model.get_node(^"AnimationPlayer") as AnimationPlayer
	_look.fall_asleep(player)
	player.active = false


## The earth his roots pushed up when he planted them
func _heap_earth() -> void:
	for i in Rooted.ORDER.size():
		var heap := Rooted.make_heap(i)
		add_child(heap)
		_heaps.append(heap)
		var place := _look.bone_place(Rooted.ORDER[i]) + _look.bone_way(Rooted.ORDER[i]) * Rooted.SITS
		heap.global_position = Vector3(place.x, _ground(place, [get_rid()]), place.z)
		heap.scale = Rooted.heap_size(i)
		var shape := Rooted.solid_heap(heap, heap.scale)
		add_child(shape)
		shape.global_transform = Transform3D(Basis(Vector3.UP, heap.global_rotation.y), heap.global_position)


## The hero may stand in his way in a save from the last moment of the fight
func _make_room() -> void:
	var player := _player()
	if player == null:
		return
	var gap := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	var room := ROOTS + BESIDE
	if gap.length() >= room or absf(player.global_position.y - global_position.y) > VEIN_TOP:
		return
	var out := gap.normalized() if gap.length() > 0.05 else -global_basis.z
	var at := global_position + out * (room + 0.1)
	at.y = _ground(at, [player.get_rid(), get_rid()]) + 0.05
	player.global_position = at
	player.reset_physics_interpolation()


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _stage() -> int:
	if Missions.is_done(LANTERNS):
		return 3
	return 2 if Missions.is_done(TRUTH) else 1


func _process(delta: float) -> void:
	if not standing:
		return
	_beat(delta)
	_stir_blossom(delta)
	_offer_bark()
	_wait_a_day()
	if _unsaid != "" and not Missions.is_moment_showing():
		_show_words(_unsaid)


func _beat(delta: float) -> void:
	var before := _clock
	_clock = fposmod(_clock + delta / PERIOD, 1.0)
	var beat := smoothstep(0.0, 0.05, _clock) * exp(-_clock * 7.0) + 0.6 * smoothstep(0.15, 0.2, _clock) * exp(-(_clock - 0.15) * 8.0)
	_look.last_beat(beat + _glow, Look.SLEEP_LIGHT)
	if _clock < before:
		var player := _player()
		if player != null and player.global_position.distance_to(global_position) < HEARD_WITHIN:
			_thump.play()


func _wait_a_day() -> void:
	if _day_night == null or _sapling == null:
		return
	var age: float = _day_night.call(&"age")
	if _age >= 0.0:
		_waited += maxf(age - _age, 0.0)
	_age = age
	if _size >= _stage() or _waited < 1.0:
		return
	var player := _player()
	if player == null or player.global_position.distance_to(_sapling.global_position) < FAR:
		return
	_size += 1
	_waited = 0.0
	_sapling.set_size(_size)


## The bark can be touched from every side, but the blossom only opens for someone who can see it
func _offer_bark() -> void:
	var player := _player()
	if player == null or is_busy():
		return
	var out := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	if out.length() > ROOTS and out.length() < HEARD_WITHIN:
		_bark.global_rotation.y = atan2(-out.x, -out.z)


func is_busy() -> bool:
	return _act != null


func can_be_touched() -> bool:
	return not is_busy() and _view == null


func touch(player: Player) -> void:
	if is_busy() or not standing:
		return
	var way := (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	var front := -global_basis.z
	var turned := front.signed_angle_to(way, Vector3.UP)
	var opens := _stage() == 3 and not _bloomed and absf(turned) < BEHIND
	var side := 1.0 if opens or turned > 0.0 else -1.0
	if absf(turned) < BEHIND:
		way = front.rotated(Vector3.UP, ASIDE * side)
	else:
		front = way.normalized().rotated(Vector3.UP, -ASIDE * side)
	var place := _place_to_stand(player, way.normalized())
	var face := global_position + front * FACE_OUT + Vector3.UP * FACE_UP
	_pose = TalkPose.on(player, func() -> Vector3: return face)
	_pose.only_looks = true
	var act := TouchAct.begin(player, &"touch", player.global_position + (global_position - place) * Vector3(1.0, 0.0, 1.0))
	_act = act
	act.walk_to(place)
	act.lay_on(_model)
	var drops := not opens and Inventory.count(SAP) > 0 and (not _acorn_seen or randi() % ACORN_AGAIN == 0)
	act.at(&"on", _on_touched.bind(act, opens, STAYS_SHORT if drops else OPENS if opens else STAYS))
	_view = TouchView.begin(self, player, front, -side, opens)
	_view.tree_exited.connect(_on_view_gone.bind(_view, player))
	_renew_prompt(player)
	if not opens:
		act.at(&"on", func() -> void: _speak(act, ACORN_LINE if drops else _next_line()))
	act.ended.connect(_on_act_ended.bind(player, drops))


func _on_act_ended(whole: bool, player: Player, drops: bool) -> void:
	_act = null
	if whole and drops:
		_drop_acorn(player)
		_view.hold()
	else:
		if is_instance_valid(_view):
			_view.leave(not whole)
		if is_instance_valid(_pose):
			_pose.finish()


func _on_view_gone(view: Node, player: Player) -> void:
	if _view != view:
		return
	_view = null
	if is_instance_valid(player) and player.is_inside_tree():
		_renew_prompt(player)


func _renew_prompt(player: Player) -> void:
	(player.get_node(^"InteractionArea") as Node).call(&"_update_prompt")


func _next_line() -> String:
	if _told < _size:
		_told = _size
		return GROWN_LINES[_size - 1]
	var stage := _stage() - 1
	var lines := LINES[stage]
	_touches[stage] += 1
	return lines[(_touches[stage] - 1) % lines.size()]


## Nearest place where the hero stands free of roots and heaps, does not lean far, and lays his hand on bark
func _place_to_stand(player: Player, out: Vector3) -> Vector3:
	if _faces.is_empty():
		_find_faces()
	var best := global_position + out * (_girth(out) + ARM)
	var least := INF
	for turn: float in SIDES:
		var side := out.rotated(Vector3.UP, deg_to_rad(turn))
		for back: float in STEPS_BACK:
			var at := global_position + side * (_girth(side) + ARM + back)
			at.y = player.global_position.y
			if player.test_move(Transform3D(player.global_basis, at + Vector3.UP * HEADROOM), Vector3.ZERO):
				continue
			var reach := _bark_ahead(at, side)
			if reach > HAND_REACHES:
				break
			var cost := (at - player.global_position).length() + absf(turn) * AWAY + maxf(reach - EASY_REACH, 0.0) * LEANING + (IN_EARTH if _in_heap(at) else 0.0)
			if cost < least:
				least = cost
				best = at
	return best


func _in_heap(at: Vector3) -> bool:
	for heap in _heaps:
		if Vector2(at.x - heap.global_position.x, at.z - heap.global_position.z).length() < Rooted.HEAP_WIDE * heap.scale.x + FEET:
			return true
	return false


## From his chest to the bark, INF if his hand would meet nothing
func _bark_ahead(at: Vector3, side: Vector3) -> float:
	var from := at - side.cross(Vector3.UP) * TouchAct.AIM_ASIDE + Vector3.UP * TouchAct.CHEST
	var nearest := INF
	for i in range(0, _faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, -side, _faces[i], _faces[i + 1], _faces[i + 2])
		if hit != null:
			nearest = minf(nearest, from.distance_to(hit))
	return nearest


func _find_faces() -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		var shown := HandAct.shown_faces(mesh)
		for i in range(0, shown.size(), 3):
			var low := minf(shown[i].y, minf(shown[i + 1].y, shown[i + 2].y)) - global_position.y
			var high := maxf(shown[i].y, maxf(shown[i + 1].y, shown[i + 2].y)) - global_position.y
			if low < 1.2 and high > 0.3:
				_faces.append_array(shown.slice(i, i + 3))


## How far his bark stands out on this side, where the hand lies
func _girth(out: Vector3) -> float:
	return lerpf(FRONT_GIRTH, SIDE_GIRTH, pow(out.dot(global_basis.x), 2.0))


func _on_touched(act: HandAct, opens: bool, stays: float) -> void:
	Spot.play_at(self, bark_sound, act.hand(), 14.0, -6.0)
	_clock = 0.0
	_thump.play()
	_leaves.restart()
	Spot.play_at(self, leaves_sound, global_position + Vector3.UP * 4.0, 18.0, -4.0)
	var light := create_tween().set_parallel()
	light.tween_property(self, ^"_glow", 0.0, 1.6).from(1.1)
	light.tween_method(_light_veins, 0.0, 1.0, VEIN_SECONDS)
	act.pace = 0.5 / stays
	act.create_tween().tween_property(act, ^"pace", 1.0, 0.0).set_delay(stays)
	_root_light.shine()
	if opens:
		_open_blossom()


## Quiet first, then the picture follows the light, then the words
func _speak(act: HandAct, line: String) -> void:
	var beats := act.create_tween()
	if line != ACORN_LINE:
		beats.tween_callback(_view.rise).set_delay(RISES_AFTER)
	else:
		beats.tween_callback(_shake_boughs.bind(act.player)).set_delay(RISES_AFTER)
	beats.tween_callback(_say.bind(line)).set_delay(SPEAKS_AFTER)


func _light_veins(part: float) -> void:
	_look.light_veins(global_position.y + lerpf(VEIN_FROM, VEIN_TOP, part), 1.0 - smoothstep(0.45, 1.0, part))


func _show_blossom() -> void:
	if not standing:
		return
	_blossom.visible = _stage() == 3
	_set_open(1.0 if _bloomed else 0.0)
	_petals.emitting = _blossom.visible and _bloomed
	var air := get_node_or_null(^"../Mood/Leaves")
	if air != null and _blossom.visible:
		air.call(&"keep_off", _flower_middle(), ROOM_FOR_LEAVES)


func _flower_middle() -> Vector3:
	return _blossom.global_position + _blossom.global_basis.z.normalized() * 0.18


## The flower nods in the breeze, breathes, and each petal trembles for itself
func _stir_blossom(delta: float) -> void:
	var player := _player()
	if not _blossom.visible or player == null or player.global_position.distance_to(global_position) > LIVELY_WITHIN:
		return
	_breeze += delta
	var gust := 0.55 + 0.45 * sin(_breeze * 0.53) * sin(_breeze * 0.31 + 1.0)
	_blossom.basis = _flower_rest * Basis(Vector3.RIGHT, NODS * gust * sin(_breeze * 1.7)) * Basis(Vector3.BACK, NODS * 0.7 * gust * sin(_breeze * 1.13 + 0.8))
	if _opened > 0.0:
		_fold(_opened * (1.0 - BREATHES * (0.5 + 0.5 * sin(_breeze * 0.9))), gust)


func _set_open(amount: float) -> void:
	_opened = amount
	_fold(amount, 0.0)


func _fold(amount: float, gust: float) -> void:
	var index := 0
	for petal in _petal_rests:
		index += 1
		var late := 0.25 if String(petal.name).begins_with("inner") else 0.0
		var closed := 1.0 - smoothstep(late, 0.75 + late, amount)
		petal.basis = _petal_rests[petal] * Basis(Vector3.BACK, CLOSED * closed + gust * amount * deg_to_rad(8.0) * sin(_breeze * (2.3 + 0.17 * index) + index * 1.9)) * Basis.from_scale(Vector3.ONE * lerpf(1.0, 0.72, closed))
	(_blossom.find_child("stamens", true, false) as Node3D).scale = Vector3.ONE * lerpf(0.3, 1.0, smoothstep(0.2, 0.9, amount))
	_blossom_light.light_energy = 0.1 * amount


func _open_blossom() -> void:
	_bloomed = true
	Spot.play_at(self, blossom_sound, _blossom.global_position, 16.0, -4.0)
	var opening := create_tween()
	opening.tween_method(_set_open, 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	opening.parallel().tween_callback(_say.bind(BLOSSOM_LINE)).set_delay(1.0)
	opening.parallel().tween_callback(_petals.set.bind(&"emitting", true)).set_delay(1.2)
	opening.tween_property(_blossom_light, ^"light_energy", 0.5, 0.35)
	opening.tween_property(_blossom_light, ^"light_energy", 0.1, 1.6)


func _make_petals() -> GPUParticles3D:
	var petal := _blossom.find_child("petal_1", true, false) as MeshInstance3D
	var petals := Fall.make(7, 11.0, false, Vector3(0.16, 0.12, 0.03), Vector2(0.05, 0.22))
	var values := {&"push": -global_basis.z * 0.28, &"pull": 0.62, &"drag": 1.5, &"flutter": 0.3, &"sizes": Vector2(0.45, 0.65), &"spin": 1.6, &"lying": 0.015}
	for key: StringName in values:
		(petals.process_material as ShaderMaterial).set_shader_parameter(key, values[key])
	petals.draw_pass_1 = petal.mesh
	_blossom.add_child(petals)
	petals.position = Vector3(0.0, 0.05, 0.2)
	return petals


func _shake_boughs(player: Player) -> void:
	_leaves.restart()
	Spot.play_at(self, rustle_sound, player.global_position + Vector3.UP * 2.5, 14.0, -4.0)


func _drop_acorn(player: Player) -> void:
	_acorn_seen = true
	var act := TouchAct.begin(player, &"bonk", global_position)
	_act = act
	var acorn := RigidBody3D.new()
	var ball := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = ACORN_BOX
	ball.shape = shape
	acorn.add_child(ball)
	var nut := ACORN.instantiate() as Node3D
	nut.scale = Vector3.ONE * ACORN_SIZE
	acorn.add_child(nut)
	_light_acorn(nut)
	acorn.collision_layer = 0
	acorn.freeze = true
	get_parent().add_child(acorn)
	acorn.hide()
	var crown := _crown(player)
	var view := AcornView.begin(player, global_position, _way_to_fall(player))
	var fall := acorn.create_tween()
	fall.tween_callback(acorn.show).set_delay(maxf(act.mark(&"hit") - ACORN_FALLS, 0.0))
	fall.tween_method(_fall.bind(acorn, player, crown), 0.0, 1.0, ACORN_FALLS)
	fall.tween_callback(_bounce.bind(acorn, view.side * ACORN_OFF.x + view.ahead * ACORN_OFF.z + Vector3.UP * ACORN_OFF.y))
	fall.tween_property(nut, ^"scale", Vector3.ONE * 0.01, 0.4).set_delay(ACORN_STAYS)
	fall.tween_callback(acorn.queue_free)
	act._yaw = view.yaw
	act.at(&"hit", view.follow)
	act.at(&"seat", _land_on_seat.bind(player))
	act.at(&"up", view.leave)
	act.ended.connect(view.end)
	act.ended.connect(_on_act_ended.bind(player, false))


func _light_acorn(nut: Node3D) -> void:
	var light := OmniLight3D.new()
	light.light_color = ACORN_GLOW
	light.light_energy = 0.8
	light.omni_range = 0.5
	nut.add_child(light)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.4, 0.92])
	fade.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.14), Color(1.0, 1.0, 1.0, 0.0)])
	var round_glow := GradientTexture2D.new()
	round_glow.gradient = fade
	round_glow.fill = GradientTexture2D.FILL_RADIAL
	round_glow.fill_from = Vector2(0.5, 0.5)
	round_glow.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.1
	look.albedo_texture = round_glow
	look.albedo_color = ACORN_GLOW
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.24
	quad.material = look
	var shine := MeshInstance3D.new()
	shine.mesh = quad
	shine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nut.add_child(shine)


func _way_to_fall(player: Player) -> float:
	var yaw := player.yaw_toward(global_position)
	for turn in LOOKS_ASIDE:
		var back := Vector3.FORWARD.rotated(Vector3.UP, yaw + deg_to_rad(turn)) * -SEAT_BACK
		if not player.test_move(player.global_transform.translated(Vector3.UP * HEADROOM), back):
			return yaw + deg_to_rad(turn)
	return yaw


func _land_on_seat(player: Player) -> void:
	var seat := player.global_position + player.armature.global_basis.z * SEAT_BACK
	TouchAct.sound(get_parent(), THUD, seat, 1.25)
	WaterFx.dust(get_parent(), seat + Vector3.UP * 0.05, 0.35)
	player._kick_camera(Vector3.DOWN, 1.0)


func _crown(player: Player) -> Vector3:
	var head := _head(player)
	var highest := head.origin.y + ACORN_ROUND
	for mesh: MeshInstance3D in player.armature.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		var shown := HandAct.shown_faces(mesh)
		for i in range(0, shown.size(), 3):
			if maxf(shown[i].y, maxf(shown[i + 1].y, shown[i + 2].y)) < highest:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(head.origin + Vector3.UP, Vector3.DOWN, shown[i], shown[i + 1], shown[i + 2])
			if hit != null:
				highest = maxf(highest, (hit as Vector3).y)
	return head.affine_inverse() * Vector3(head.origin.x, highest + ACORN_ROUND, head.origin.z)


func _head(player: Player) -> Transform3D:
	var bones := player.get_node(^"Armature/Skeleton3D") as Skeleton3D
	return bones.global_transform * bones.get_bone_global_pose(bones.find_bone("head"))


func _fall(part: float, acorn: RigidBody3D, player: Player, crown: Vector3) -> void:
	acorn.global_position = _head(player) * crown + Vector3.UP * ACORN_FALL * (1.0 - part * part)
	acorn.rotation = ACORN_TURNS * part


func _bounce(acorn: RigidBody3D, off: Vector3) -> void:
	TouchAct.sound(get_parent(), acorn_sound, acorn.global_position, ACORN_PITCH)
	acorn.gravity_scale = ACORN_LIGHT
	acorn.freeze = false
	acorn.linear_velocity = off
	acorn.angular_velocity = Vector3(5.0, 2.0, 7.0)


## A mission on screen goes first, it uses the same place
func _say(text: String) -> void:
	_unsaid = text


func _show_words(text: String) -> void:
	_unsaid = ""
	if _word_tween != null:
		_word_tween.kill()
	_line.text = text
	_words.show()
	_word_tween = create_tween()
	_word_tween.tween_property(_words, ^"modulate:a", 1.0, 0.3)
	_word_tween.tween_interval(4.0)
	_word_tween.tween_property(_words, ^"modulate:a", 0.0, 0.5)
	_word_tween.tween_callback(_words.hide)


func save_state() -> Dictionary:
	var at := _place.origin
	return {"spot": [at.x, at.y, at.z], "turn": _place.basis.get_euler().y, "size": _size, "told": _told, "waited": _waited, "bloomed": _bloomed, "acorn": _acorn_seen}


func load_state(data: Dictionary) -> void:
	var at: Variant = data.get("spot")
	if at is Array and at.size() == 3 and at.all(func(part: Variant) -> bool: return part is float or part is int):
		_place = Transform3D(Basis(Vector3.UP, float(data.get("turn", 0.0))), Vector3(at[0], at[1], at[2]))
	_size = clampi(int(data.get("size", 1)), 1, BIGGEST)
	_told = clampi(int(data.get("told", _size)), 1, BIGGEST)
	_waited = maxf(float(data.get("waited", 0.0)), 0.0)
	_bloomed = data.get("bloomed", false) == true
	_acorn_seen = data.get("acorn", false) == true

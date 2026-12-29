## Cedar's last scene, quiet and sad: his heart beats twice more, he plants his feet and drives his roots back into
## the earth, the heart beats a last time, and he turns into a tree with leaves
## coming down all around, and his Heartwood floats into the hero's open hands. A small heart beats on:
## he only sleeps, and the tree stays where he fell
extends BossEnding

const HEARTWOOD := preload("res://assets/forest/heartwood_item.glb")
const LeafBurst := preload("res://characters/enemies/cedar/leaf_burst.gd")
const BEAT := preload("res://assets/sfx/enemies/heart_beat.wav")
const BARK := preload("res://assets/sfx/ambience/creak_5.ogg")
const LEAVES := preload("res://assets/sfx/ambience/leaves_1.ogg")
const SHIMMER := preload("res://assets/sfx/secrets/offering_glow.wav")
const WOOD := preload("res://assets/sfx/secrets/wood_tug_2.wav")
const BEATS: Array[float] = [0.28, 0.98, 4.05]
const LOUD: Array[float] = [1.0, 0.75, 0.45]
const LAST_LIGHT := 4.7
const HELD := 1.0
const WORN := 3.6
const LEAVES_LAST := 5.0
const GROWN := 5.3
const RISES := 4.0
const WISP_FADE := 0.5
const SLEEPS_AT := 5.95
const SLEEP_BEAT := 6.15
const STAMPS: Array[float] = [1.6, 2.32]
const ROOTS_FROM := 2.5
const ROOTS_EVERY := 0.15
const LAST_ROOT := 3.7
const CLODS_LIE := 14.0
const CLOD := Vector3(0.14, 0.11, 0.13)
const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const STAMP := preload("res://assets/sfx/enemies/roots_burst.wav")
const EARTH := preload("res://assets/sfx/secrets/earth.tres")
const STRAIN := preload("res://assets/sfx/ambience/creak_2.ogg")

var _wither := 0.0
var _open := 0.0
var _leaves: GPUParticles3D


func _init() -> void:
	length = 9.2
	stand = 4.6
	rip_at = 5.55
	cut_at = 6.55
	top_at = 6.2
	catch_at = 7.8
	after = HOLD_BODY
	glow = Color(1.0, 0.78, 0.45)


func _prepare() -> void:
	_wither = _look().wither
	_open = _look().open
	boss.collision_layer = 0
	boss.marker.process_mode = Node.PROCESS_MODE_ALWAYS
	boss.play_anim(CedarBoss.Look.ASLEEP, 0.25)
	for i in BEATS.size():
		at(BEATS[i], sound.bind(BEAT, _look().heart_place(), 4.0 - 4.0 * i, 0.95 - 0.07 * i))
	at(0.6, lower_wall)
	at(0.6, _clear_wisps)
	at(3.4, _drop_leaves)
	_plan_roots()
	at(3.9, sound.bind(BARK, _look().heart_place(), 1.0, 0.85))
	at(rip_at, _look().give_heart)
	at(rip_at, sound.bind(SHIMMER, _look().heart_place(), 6.0))
	at(SLEEPS_AT, _look().keep_small_heart)
	at(SLEEP_BEAT, sound.bind(BEAT, _look().heart_place(), -5.0, 0.7))


## Two heavy steps, then root after root goes back into the earth
func _plan_roots() -> void:
	var cedar := boss as CedarBoss
	for i in STAMPS.size():
		at(STAMPS[i], _stamp.bind(CedarBoss.Rooted.FEET[1 - i]))
	at(2.45, sound.bind(STRAIN, boss.global_position + Vector3.UP, 2.0, 0.8))
	for i in CedarBoss.Rooted.ORDER.size():
		at(ROOTS_FROM + ROOTS_EVERY * i if i < CedarBoss.Rooted.ORDER.size() - 1 else LAST_ROOT, _sink_root.bind(cedar, i))


func _stamp(foot: StringName) -> void:
	var place := (boss as CedarBoss).look.bone_place(foot)
	(boss as CedarBoss)._burst_ground(place, 0.7, 0.9)
	sound((boss as CedarBoss).land_sound, place, 0.0, 0.9)
	cutscene.shake(0.08, 0.3)


func _sink_root(cedar: CedarBoss, i: int) -> void:
	var place := cedar.rooted.plant(CedarBoss.Rooted.ORDER[i], i)
	Fall.throw(cedar.get_parent(), place + Vector3.UP * 0.1, Fall.clods(11, CLODS_LIE, CLOD, Vector2(1.6, 3.4), Vector3(0.22, 0.05, 0.22)))
	sound(EARTH, place, 1.0, randf_range(0.85, 1.1))
	if i % 3 == 0:
		sound(STAMP, place, -7.0, 1.2)
		cedar._burst_ground(place, 0.25, 0.4)
	cutscene.shake(0.035, 0.18)


func _look() -> CedarBoss.Look:
	return (boss as CedarBoss).look


func _show(moment: float) -> void:
	var beat := 0.0
	for i in BEATS.size():
		if moment >= BEATS[i]:
			beat = maxf(beat, LOUD[i] * exp(-(moment - BEATS[i]) * 5.0))
	if moment >= SLEEP_BEAT:
		beat = exp(-(moment - SLEEP_BEAT) * 3.0)
	var left := 1.0 - smoothstep(BEATS[0], LAST_LIGHT, moment) * 0.75 - 0.25 * smoothstep(BEATS[2], LAST_LIGHT, moment)
	_look().last_beat(beat, left + CedarBoss.Look.SLEEP_LIGHT * smoothstep(SLEEPS_AT, SLEEP_BEAT, moment))
	_look().wither = lerpf(_wither, CedarBoss.Look.DRY, smoothstep(2.6, 5.0, moment))
	_look().open = lerpf(lerpf(_open, 0.85, smoothstep(3.7, 4.4, moment)), CedarBoss.Look.HOLLOW_OPEN, smoothstep(rip_at + 0.35, cut_at, moment))
	_look().grow_tree(clampf((moment - RISES) / (GROWN - RISES), 0.0, 1.0))
	_light.light_energy = 0.4 * smoothstep(rip_at, rip_at + 0.6, moment)
	_shine.visible = moment >= rip_at
	if moment < catch_at:
		_shine.transparency = lerpf(1.0, 0.72, smoothstep(rip_at, rip_at + 0.8, moment))


func _clear_wisps() -> void:
	if not is_instance_valid(_barrier):
		return
	for wisp: GPUParticles3D in _barrier.find_children("*", "GPUParticles3D", true, false):
		if wisp.trail_enabled:
			wisp.emitting = false
			var tween := wisp.create_tween()
			tween.tween_property(wisp, ^"transparency", 1.0, WISP_FADE)
			tween.tween_callback(wisp.hide)


func _drop_leaves() -> void:
	sound(LEAVES, boss.global_position + Vector3.UP * 3.0, 2.0)
	_leaves = LeafBurst.make(110, 5.0, false, Vector3(4.5, 0.8, 4.5), Vector2(0.1, 0.6), 0.55)
	_leaves.process_mode = Node.PROCESS_MODE_ALWAYS
	boss.get_parent().add_child(_leaves)
	_leaves.global_position = boss.global_position + way * stand * 0.5 + Vector3.UP * 5.0
	_leaves.preprocess = 1.0
	_leaves.emitting = true


func _make_item() -> Node3D:
	var holder := Node3D.new()
	var wood: Node3D = HEARTWOOD.instantiate()
	wood.scale = Vector3.ONE * HELD
	holder.add_child(wood)
	return holder


func _item_start() -> Vector3:
	return _look().heart_place()


func _item_size(moment: float) -> float:
	return lerpf(WORN / HELD, 1.0, smoothstep(rip_at, top_at + 0.8, moment))


func _item_turn(moment: float) -> Basis:
	var left := 1.0 - smoothstep(rip_at, catch_at, moment)
	return Basis(Vector3.UP, 0.7 * left if moment >= cut_at else PI) * Basis(Vector3.BACK, 0.22 * sin((moment - rip_at) * 2.6) * left)


## Drifts down like a leaf and arrives almost still
func item_place(moment: float) -> Vector3:
	var rest := _item_rest()
	if moment >= catch_at:
		return rest
	var part := clampf((moment - rip_at) / (catch_at - rip_at), 0.0, 1.0)
	var from := _item_start()
	var along := smoothstep(0.0, 0.8, part)
	var spot := from.lerp(rest - way * 0.1, along)
	spot.y = lerpf(from.y, rest.y, 1.0 - pow(1.0 - part, 1.6)) + 0.45 * sin(PI * part)
	return spot.lerp(rest, smoothstep(0.75, 1.0, part)) + way.cross(Vector3.UP) * 0.22 * sin(part * TAU) * (1.0 - part)


func _boss_view(moment: float) -> Transform3D:
	var here := boss.global_position
	var out := way.rotated(Vector3.UP, _side * 0.75)
	var back := _pulled_back(moment)
	var low := _at_his_feet(moment)
	var eye := here + out * lerpf(lerpf(4.4, 4.0, low), 8.6, back) + Vector3.UP * lerpf(lerpf(1.9, 0.95, low), 1.5, back)
	return Transform3D(Basis.IDENTITY, eye).looking_at(here + Vector3.UP * lerpf(lerpf(3.2, 0.75, low), 3.0, back))


func _boss_lens(moment: float) -> float:
	return lerpf(48.0, 56.0, _pulled_back(moment))


## The whole tree is in the picture by the time it stands still
func _pulled_back(moment: float) -> float:
	return smoothstep(RISES - 0.3, GROWN + 0.2, moment)


## Down to his feet while he roots himself
func _at_his_feet(moment: float) -> float:
	return smoothstep(0.7, 1.7, moment) * (1.0 - smoothstep(RISES - 0.4, RISES + 0.7, moment))


func _caught() -> void:
	sound(WOOD, _item_rest(), -4.0, 0.7)
	sound(SHIMMER, _item_rest(), 3.0, 1.25)
	var tween := create_tween()
	tween.tween_property(_shine, ^"transparency", 0.45, 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_shine, ^"transparency", 0.72, 0.9).set_trans(Tween.TRANS_SINE)


func _end_pose() -> void:
	_look().fall_asleep(boss.anim_player)
	_clear_wisps()
	(boss as CedarBoss).trees.lean = 0.0
	if not is_instance_valid(_leaves):
		_drop_leaves()
	var tween := _leaves.create_tween()
	tween.tween_callback(_leaves.set.bind(&"emitting", false)).set_delay(1.5)
	tween.tween_callback(_leaves.queue_free).set_delay(LEAVES_LAST)


func _let_go() -> void:
	(boss as CedarBoss).become_tree()


## Room round him before anybody is placed, so what stays blocks nothing
func _place() -> void:
	var tree := (boss as CedarBoss).tree
	if tree != null:
		boss.global_position = tree.spot()
	super()
	if tree != null:
		tree.settle_at(boss.rotation.y)
		boss.global_position = tree.spot()


## Nobody watches: he turns into the tree by himself
func _give_up() -> void:
	super()
	if not _begun:
		(boss as CedarBoss).turn_alone()

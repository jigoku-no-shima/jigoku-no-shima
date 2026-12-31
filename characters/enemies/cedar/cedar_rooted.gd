## Until he fights, Cedar's roots sit in heaped earth, and his roots and arms are solid. His hands push the hero aside and never lift him.
## The heaps rise while he pulls a foot, slump when it comes loose and stay as torn earth for the whole fight.
## When he becomes a tree his roots heap up new earth where they go in
extends Node

const Fall := preload("res://characters/enemies/cedar/loose_fall.gd")
const Sapling := preload("res://characters/enemies/cedar/sapling.gd")
const GROUP := &"camera_ignore"
const FEET: Array[StringName] = [&"mixamorig_LeftFoot", &"mixamorig_RightFoot"]
const ROOTS: Array[Array] = [[&"root_l1", &"root_l2", &"root_l3", &"root_l4", &"root_l5"], [&"root_r1", &"root_r2", &"root_r3", &"root_r4"]]
const ORDER: Array[StringName] = [&"root_r1", &"root_l1", &"root_r2", &"root_l2", &"root_r3", &"root_l3", &"root_r4", &"root_l4", &"root_l5"]
const ARMS: Array[Array] = [
	[&"mixamorig_LeftForeArm", &"mixamorig_LeftHand", 0.2], [&"mixamorig_LeftHand", &"mixamorig_LeftHandMiddle2", 0.17],
	[&"mixamorig_RightForeArm", &"mixamorig_RightHand", 0.2], [&"mixamorig_RightHand", &"mixamorig_RightHandMiddle2", 0.17],
]
const POSTS: Array[StringName] = [&"mixamorig_LeftHandMiddle1", &"mixamorig_RightHandMiddle1"]
const POST := Vector2(0.24, 1.7)
const KNEES: Array[StringName] = [&"mixamorig_LeftLeg", &"mixamorig_RightLeg"]
const KNEE := 0.4
## The room between his hands and his belly is closed, so they never shut round the hero
const BELLY := 0.5
const ROOT_LENGTH := 0.78
const ROOT_THICK := 0.13
const ENTERS := 0.62
## Where the earth of a root of the tree lies, close to the trunk
const SITS := 0.52
const HEAPS := preload("res://assets/forest/earth_heap.glb")
const HEAP := Vector3(1.05, 1.55, 1.05)
const HEAP_WIDE := 0.3
const RISEN := Vector3(1.3, 3.2, 1.3)
const BROKEN := Vector3(1.75, 0.8, 1.75)
const SLUMPS := 1.1
const SINKS := 9.0
const CLOD := Vector3(0.17, 0.14, 0.16)
const LIES := 18.0
const FALLS_OFF := 0.7
const PUSHED := 0.3

var _heaps: Array[Array] = [[], []]
var _solid: Array[CollisionShape3D] = []
var _arms := StaticBody3D.new()
var _roots := StaticBody3D.new()
var _between := CollisionShape3D.new()
var _tweens: Array[Tween] = []

@onready var cedar := get_parent() as CedarBoss


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for body: StaticBody3D in [_arms, _roots]:
		body.top_level = true
		body.collision_mask = 0
		body.add_to_group(GROUP)
		add_child(body)
		cedar.add_collision_exception_with(body)
	for part in ARMS:
		_add_shape(_arms, part[2])
	for post in POSTS + KNEES:
		var shape := CollisionShape3D.new()
		var pillar := CylinderShape3D.new()
		pillar.radius = KNEE if post in KNEES else POST.x
		pillar.height = POST.y
		shape.shape = pillar
		_arms.add_child(shape)
	_between.shape = BoxShape3D.new()
	_arms.add_child(_between)
	for side in ROOTS:
		for root in side:
			_add_shape(_roots, ROOT_THICK)
	_heap_up.call_deferred()


func bodies() -> Array[RID]:
	return [_arms.get_rid(), _roots.get_rid()]


func _add_shape(body: StaticBody3D, thick: float) -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = thick
	shape.shape = capsule
	body.add_child(shape)


func _heap_up() -> void:
	for foot in 2:
		for i in ROOTS[foot].size():
			var heap := make_heap(i + foot * 5)
			add_child(heap)
			_heaps[foot].append(heap)
			var shape := solid_heap(heap, heap_size(i))
			_roots.add_child(shape)
			_solid.append(shape)
	settle()


static func make_heap(index: int) -> MeshInstance3D:
	var kinds := HEAPS.instantiate()
	var heap := MeshInstance3D.new()
	heap.mesh = (kinds.get_child(index % kinds.get_child_count()) as MeshInstance3D).mesh
	kinds.free()
	heap.material_override = Sapling.EARTH
	heap.top_level = true
	heap.rotation.y = 1.9 * index
	return heap


## A heap in this size, so the hero walks over it and not through it
static func solid_heap(heap: MeshInstance3D, size: Vector3) -> CollisionShape3D:
	var points := heap.mesh.get_faces()
	for i in points.size():
		points[i] *= size
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	return shape


static func heap_size(index: int) -> Vector3:
	return HEAP * (0.85 + 0.13 * (index % 3))


## Rooted again, as after a fight he won
func settle() -> void:
	if _heaps[0].is_empty():
		return
	for tween in _tweens:
		tween.kill()
	var rise := create_tween().set_parallel()
	_tweens = [rise]
	for foot in 2:
		for i in ROOTS[foot].size():
			var heap: MeshInstance3D = _heaps[foot][i]
			heap.global_position = cedar.ground_at(cedar.look.rest_place(ROOTS[foot][i]) + cedar.look.rest_way(ROOTS[foot][i]) * ENTERS)
			_solid[i + foot * ROOTS[0].size()].global_transform = Transform3D(Basis(Vector3.UP, heap.rotation.y), heap.global_position)
			heap.show()
			rise.tween_property(heap, ^"scale", heap_size(i), 0.6).from(Vector3(HEAP.x, 0.3, HEAP.z))


func foot_ground(which: int) -> Vector3:
	var rest: Vector3 = cedar.look.rest_place(FEET[which])
	return cedar.ground_at(rest)


func heave(which: int, seconds: float) -> void:
	for heap: MeshInstance3D in _heaps[which]:
		var rise := heap.create_tween()
		rise.tween_property(heap, ^"scale", RISEN, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func break_up(which: int) -> void:
	for heap: MeshInstance3D in _heaps[which]:
		var fall := heap.create_tween().set_parallel()
		_tweens.append(fall)
		fall.tween_property(heap, ^"scale:x", BROKEN.x, SLUMPS * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(heap, ^"scale:z", BROKEN.z, SLUMPS * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(heap, ^"scale:y", BROKEN.y, SLUMPS).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_shed(FEET[which])


## Earth that hangs in the roots and falls off
func _shed(bone: StringName) -> void:
	var clods := Fall.clods(46, LIES, CLOD, Vector2(0.3, 1.4), Vector3(0.5, 0.12, 0.5), 0.0)
	clods.explosiveness = 1.0 - FALLS_OFF / LIES
	clods.process_mode = Node.PROCESS_MODE_ALWAYS
	cedar.look.hang(bone, clods)
	clods.finished.connect(clods.queue_free)
	clods.restart()


## Where a root of the tree goes in, and the earth it pushes up
func plant(root: StringName, index: int) -> Vector3:
	var place := cedar.ground_at(cedar.look.bone_place(root) + cedar.look.bone_way(root) * SITS)
	var heap := make_heap(index)
	add_child(heap)
	heap.global_position = place
	heap.scale = Vector3.ONE * 0.01
	heap.create_tween().tween_property(heap, ^"scale", heap_size(index), PUSHED).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return place


## The earth he tore open outlasts him and slowly closes
func leave_behind() -> void:
	for heap: MeshInstance3D in _heaps[0] + _heaps[1]:
		heap.reparent(cedar.get_parent())
		var close := heap.create_tween()
		close.tween_property(heap, ^"scale:y", 0.05, SINKS)
		close.tween_callback(heap.queue_free)
	_heaps = [[], []]


func _physics_process(_delta: float) -> void:
	if cedar.is_far_asleep():
		return
	var rooted := cedar.is_alive() and not cedar.is_awake()
	_roots.collision_layer = 1 if rooted else 0
	_arms.collision_layer = 1 if rooted and cedar.anim_player.current_animation == &"tend" else 0
	if not rooted:
		return
	for i in ARMS.size():
		_lay(_arms.get_child(i), cedar.look.bone_place(ARMS[i][0]), cedar.look.bone_place(ARMS[i][1]))
	for i in POSTS.size() + KNEES.size():
		var bone := cedar.look.bone_place((POSTS + KNEES)[i])
		(_arms.get_child(ARMS.size() + i) as CollisionShape3D).global_position = Vector3(bone.x, cedar.global_position.y + POST.y * 0.5, bone.z)
	_close_between()
	var k := 0
	for side in ROOTS:
		for root: StringName in side:
			var from := cedar.look.bone_place(root)
			_lay(_roots.get_child(k), from, from + cedar.look.bone_way(root) * ROOT_LENGTH)
			k += 1


func _close_between() -> void:
	var left := cedar.to_local(cedar.look.bone_place(POSTS[0]))
	var right := cedar.to_local(cedar.look.bone_place(POSTS[1]))
	var line := (right - left) * Vector3(1.0, 0.0, 1.0)
	var deep := maxf(-(left.z + right.z) * 0.5 - BELLY, 0.0) + POST.x
	(_between.shape as BoxShape3D).size = Vector3(line.length(), POST.y, deep)
	var turn := Basis(Vector3.UP, -atan2(line.z, line.x))
	var middle := (left + right) * 0.5 + turn.z * (deep * 0.5 - POST.x)
	middle.y = POST.y * 0.5
	_between.global_transform = cedar.global_transform * Transform3D(turn, middle)


func _lay(shape: CollisionShape3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	var up := way.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	(shape.shape as CapsuleShape3D).height = way.length() + (shape.shape as CapsuleShape3D).radius * 2.0
	shape.global_transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)

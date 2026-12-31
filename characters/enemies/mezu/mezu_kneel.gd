extends StaticBody3D

const GROUP := &"camera_ignore"
const LIMBS: Array[Array] = [
	[&"mixamorig_LeftUpLeg", &"mixamorig_LeftLeg", 0.2], [&"mixamorig_LeftLeg", &"mixamorig_LeftFoot", 0.14],
	[&"mixamorig_RightUpLeg", &"mixamorig_RightLeg", 0.2], [&"mixamorig_RightLeg", &"mixamorig_RightFoot", 0.14],
	[&"mixamorig_LeftForeArm", &"mixamorig_LeftHand", 0.12], [&"mixamorig_RightForeArm", &"mixamorig_RightHand", 0.12],
]
const SHAFT := 0.05
const HERO_HIGH := 1.05
const WALL := 1.6
const BELOW := 0.3
const NEAR := 6.0
const CLEAR := 1.7

var _mezu: MezuBoss
var _shapes: Array[CollisionShape3D] = []

static func on(mezu: MezuBoss) -> StaticBody3D:
	var body: StaticBody3D = new()
	body._mezu = mezu
	mezu.add_child(body)
	mezu.add_collision_exception_with(body)
	return body

func _init() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = 0
	add_to_group(GROUP)
	for i in LIMBS.size() + 1:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		add_child(shape)
		_shapes.append(shape)

func _physics_process(_delta: float) -> void:
	var player := _mezu.get_player()
	if not _mezu.is_alive() or not _mezu.has_post() or _mezu.anim_player.current_animation == &"walk":
		collision_layer = 0
		return
	if player == null or _mezu.distance_to_player() > NEAR:
		return
	if collision_layer == 0 and _mezu.distance_to_player() < CLEAR:
		return
	collision_layer = 1
	for i in LIMBS.size():
		_lay(_shapes[i], _mezu.look.hand_place(LIMBS[i][0]), _mezu.look.hand_place(LIMBS[i][1]), LIMBS[i][2])
	var shaft := _mezu.look.shaft()
	_lay(_shapes[-1], shaft[0], shaft[1], SHAFT)

func _lay(shape: CollisionShape3D, from: Vector3, to: Vector3, thick: float) -> void:
	var low := from if from.y < to.y else to
	var high := to if from.y < to.y else from
	var top := _mezu.global_position.y + HERO_HIGH
	shape.disabled = low.y > top
	if shape.disabled:
		return
	if high.y > top:
		high = low.lerp(high, (top - low.y) / (high.y - low.y))
	var along := (high - low) * Vector3(1.0, 0.0, 1.0)
	(shape.shape as BoxShape3D).size = Vector3(thick * 2.0, WALL, along.length() + thick * 2.0)
	var middle := (low + high) * 0.5
	middle.y = _mezu.global_position.y - BELOW + WALL * 0.5
	shape.global_transform = Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)), middle)

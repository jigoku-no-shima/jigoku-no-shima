## Cedar's roots: up as his blow lands, low enough to be jumped over, and down again before a jumper lands.
## They cover the whole piece of ground that hits. Visual only
extends RootBurst

const HEIGHT := 0.6
const UP := 0.07
const STAND := 0.12
const DROP := 0.2
const STUMP := 0.12
const WITHER := 0.75
const GAP := 0.95
const APART := 1.1
const LINE_ROOTS := 5
const DUST_SPOTS := 7

static var _look: StandardMaterial3D

var _sets: Array[Array] = []


static func fill(parent: Node, at: Vector3, inner: float, outer: float, exclude: Array[RID] = []) -> RootBurst:
	var field := _start(parent, at, exclude)
	var rings := maxi(roundi((outer - inner) / GAP), 1)
	for ring in rings:
		var away := outer - (outer - inner) * ring / rings
		var count := maxi(roundi(TAU * away / APART), 3)
		var turn := randf() * TAU
		for i in count:
			var out := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * (i + randf_range(-0.25, 0.25)) / count)
			field._plant(at + out * (away - randf_range(0.0, 0.35)), out, 1.0)
	for i in DUST_SPOTS:
		GroundBurst.spawn(parent, field._ground_at(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / DUST_SPOTS) * outer * 0.8), 0.7, 0.0, 0.8)
	GroundBurst.spawn(parent, at, lerpf(inner, outer, 0.5), inner * 0.8, 1.0)
	field._grow_all()
	Spot.play_at(parent, SOUND, at)
	return field


static func grow_at(parent: Node, spots: Array[Vector3], away_from: Vector3, spread: float, exclude: Array[RID] = []) -> RootBurst:
	var field := _start(parent, spots[0], exclude)
	for i in spots.size():
		var out := ((spots[i] - away_from) * Vector3(1.0, 0.0, 1.0)).normalized()
		if out == Vector3.ZERO:
			out = Vector3.FORWARD
		for k in LINE_ROOTS:
			var turned := out.rotated(Vector3.UP, TAU * k / LINE_ROOTS + randf_range(-0.4, 0.4))
			field._plant(spots[i] + turned * spread * randf_range(0.35, 1.0), turned, 1.15)
		if i % 2 == 0:
			GroundBurst.spawn(parent, field._ground_at(spots[i]), 0.4, 0.0, 0.6)
	field._grow_all()
	return field


static func _start(parent: Node, at: Vector3, exclude: Array[RID]) -> RootBurst:
	var field: RootBurst = new()
	field._exclude = exclude
	parent.add_child(field)
	field.global_position = at
	return field


static func thorn_look() -> StandardMaterial3D:
	if _look == null:
		_look = bark()
		_look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_look.distance_fade_min_distance = 0.7
		_look.distance_fade_max_distance = 2.4
	return _look


func _plant(spot: Vector3, out: Vector3, size: float) -> void:
	if _sets.is_empty():
		_sets.resize(RootShape.KINDS)
	var height := HEIGHT * size * randf_range(0.65, 1.0)
	var thick := height * randf_range(0.15, 0.24)
	var side := out.cross(Vector3.UP).normalized()
	var lean := Basis(side, -deg_to_rad(randf_range(8.0, 34.0))) * Basis(Vector3.UP, randf() * TAU)
	var place := Transform3D(lean * Basis.from_scale(Vector3(thick / WIDTH, height, thick / WIDTH)), _ground_at(spot) - global_position + lean.y * height * 0.42)
	_sets[randi() % _sets.size()].append(place)


func _grow_all() -> void:
	for kind in _sets.size():
		if _sets[kind].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = RootShape.thorny(kind)
		many.instance_count = _sets[kind].size()
		for i in many.instance_count:
			many.set_instance_transform(i, _sets[kind][i])
		var roots := MultiMeshInstance3D.new()
		roots.multimesh = many
		roots.material_override = thorn_look()
		roots.position.y = -HEIGHT * 1.2
		add_child(roots)
		var tween := roots.create_tween()
		tween.tween_property(roots, ^"position:y", 0.0, UP).set_delay(kind * 0.008).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(STAND)
		tween.tween_property(roots, ^"position:y", STUMP - HEIGHT, DROP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(roots, ^"position:y", -HEIGHT * 1.3, WITHER).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_callback(queue_free).set_delay(UP + STAND + DROP + WITHER + 0.1)

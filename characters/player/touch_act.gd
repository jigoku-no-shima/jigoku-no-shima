## The hero walks up to something and lays his hand on it. He stands still until it ends, the camera stays the player's
extends HandAct

const TOUCHES := preload("res://characters/player/clips/touch_acts.res")
const TwoHands := preload("res://characters/player/two_hands.gd")
const INTO_BARK := 0.7
const FLAT_HANDS := &"rest"
const WALK_SPEED := 2.1
const LONGEST_WAY := 1.0
const THERE := 0.04
const SLIP := 9.0
const SLIP_SECONDS := 0.5
const REACHES := 0.4
const LEAVES := 0.3
const CLEAR := 0.07
const CHEST := 0.6
const AIM_ASIDE := 0.05
const STEP := 0.032
const SEEK := Rect2i(-3, 1, 7, 6)
const EASY := Vector2(1.0, 5.0)
const SLANTED := 0.5
const UNEVEN := 4.0
const ASIDE := 0.035
const FINGERS_IN := 0.45
const NEAR := 0.5
const SKIN := 0.002
const TWIST := 0.25
const SLANT := 0.45

var _target := Vector3.INF
var rest := 0.0
var _way_left := 0.0
var _hands: BarkHands
var _bark: PackedVector3Array = []
var _spot := Vector3.INF
var _out := Vector3.ZERO


class BarkHands extends TwoHands:
	func _turned(inner: Vector3, along: Vector3) -> Basis:
		var across := inner.slide(along)
		if absf(inner.dot(along)) > INTO_BARK and across.dot(Vector3.UP.slide(along)) < 0.0:
			return super(-inner, along)
		return super(inner, along)


static func begin(who: Player, clip_name: StringName, look_at: Vector3) -> HandAct:
	for child in who.get_children():
		if child is HandAct:
			(child as HandAct).stop()
	var act := new()
	act.player = who
	act._clip = TOUCHES.get_animation(clip_name)
	act.set(&"clip_name", FLAT_HANDS)
	act._lock = act._clip.length
	act._yaw = who.yaw_toward(look_at)
	who.add_child(act)
	act._set_out()
	return act


func _exit_tree() -> void:
	super()
	if is_instance_valid(_hands):
		_hands.queue_free()


func walk_to(spot: Vector3) -> void:
	_target = spot
	_way_left = LONGEST_WAY


func lay_on(model: Node3D) -> void:
	_hands = BarkHands.new()
	_hands.arms[0] = 0.0
	_hands.deepest = 0.0
	_hands.twist = TWIST
	player.get_node(^"Armature/Skeleton3D").add_child(_hands)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			_bark.append_array(shown_faces(mesh))


func _process(delta: float) -> void:
	if _target != Vector3.INF:
		return
	super(delta)
	if is_instance_valid(_hands) and _part == Part.PLAY:
		_lead_hand()


func _lead_hand() -> void:
	var into := forward()
	if _spot == Vector3.INF:
		_find_bark(into)
	var on := mark(&"on")
	var off := mark(&"off")
	_hands.share = smoothstep(on - REACHES, on - 0.05, time) * (1.0 - smoothstep(off + 0.05, off + LEAVES, time))
	_hands.palms[1] = _spot + _out * CLEAR * (1.0 - smoothstep(on - 0.15, on, time) + smoothstep(off, off + 0.2, time))
	_hands.outs[1] = _out
	_hands.fingers.fill((Vector3.UP - into.cross(Vector3.UP) * FINGERS_IN).slide(_out).normalized())


func _find_bark(into: Vector3) -> void:
	var right := into.cross(Vector3.UP)
	var from := player.global_position + Vector3.UP * CHEST
	var close: PackedVector3Array = []
	for i in range(0, _bark.size(), 3):
		if (_bark[i] - from).length_squared() < NEAR * NEAR * 4.0 and (_bark[i + 2] - _bark[i]).cross(_bark[i + 1] - _bark[i]).dot(into) < 0.0:
			close.append_array(_bark.slice(i, i + 3))
	_bark.clear()
	var deep: Dictionary[Vector2i, float] = {}
	for across in range(SEEK.position.x - 1, SEEK.end.x + 2):
		for up in range(SEEK.position.y - 2, SEEK.end.y + 3):
			var start := from + right * across * STEP + Vector3.UP * up * STEP
			for i in range(0, close.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(start, into, close[i], close[i + 1], close[i + 2])
				if hit != null:
					deep[Vector2i(across, up)] = minf(deep.get(Vector2i(across, up), INF), (hit - start).dot(into))
	var least := INF
	_out = -into
	_spot = from + right * EASY.x * STEP + Vector3.UP * EASY.y * STEP + into * NEAR
	for across in range(SEEK.position.x, SEEK.end.x + 1):
		for up in range(SEEK.position.y, SEEK.end.y + 1):
			var lies := _lies(deep, Vector2i(across, up))
			var cost := lies.z + SLANTED * Vector2(lies.x, lies.y).length() + UNEVEN * lies.w + ASIDE * (Vector2(across, up) - EASY).length()
			if cost < least:
				least = cost
				_out = (-into + right * lies.x + Vector3.UP * lies.y).normalized()
				_spot = from + right * across * STEP + Vector3.UP * up * STEP + into * lies.z + _out * SKIN


func _lies(deep: Dictionary[Vector2i, float], place: Vector2i) -> Vector4:
	var hits: PackedVector3Array = []
	for across in range(-1, 2):
		for up in range(-2, 3):
			var depth: float = deep.get(place + Vector2i(across, up), INF)
			if depth == INF:
				return Vector4(0.0, 0.0, INF, 0.0)
			hits.append(Vector3(across * STEP, up * STEP, depth))
	var middle := Vector3.ZERO
	for hit in hits:
		middle += hit / hits.size()
	var slope := Vector2.ZERO
	var spread := Vector2.ZERO
	for hit in hits:
		var off := hit - middle
		slope += Vector2(off.x, off.y) * off.z
		spread += Vector2(off.x * off.x, off.y * off.y)
	slope = (slope / spread).limit_length(SLANT)
	var flat := INF
	for hit in hits:
		flat = minf(flat, hit.z - slope.dot(Vector2(hit.x, hit.y)))
	return Vector4(slope.x, slope.y, flat, middle.z - flat)


func _physics_process(delta: float) -> void:
	super(delta)
	if _part != Part.PLAY or _target == Vector3.INF:
		return
	var gap := (_target - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_way_left -= delta
	rest -= delta
	if gap.length() > THERE and _way_left > 0.0:
		_push(gap.limit_length(WALK_SPEED * delta) / delta)
		return
	_push(Vector3.ZERO)
	if gap.length() > THERE and _way_left > -SLIP_SECONDS:
		player.global_position += gap * minf(delta * SLIP, 1.0)
		return
	if rest > 0.0:
		return
	_target = Vector3.INF

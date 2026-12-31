extends Node

const BladePath := preload("res://characters/player/blade_path.gd")

const TUB_WIDE := 0.92
const TUB_TALL := 0.84
const CHEST := 0.9
const BODY_WIDE := 0.45
const STEPS := 12
const HEAD_WIDE := 0.5
const TONGUE_WIDE := 0.5
const TONGUE_TALL := 0.9
const SHOWN := 0.35
const WOOD: Array[float] = [0.87, 0.91, 0.9, 0.83, 0.84, 0.845, 0.8, 0.79, 0.74]
const WOOD_STEP := 0.1
const WATCHED := 2.6
const FINE := 1.0 / 240.0
const HALVINGS := 4
const COARSE := 1.0 / 60.0
const WINDUP := 0.5
const EARLY := 0.02
const TAIL := 0.034
const FACES := 0.8
const LEAN_IN := 0.65
const LEAN_BACK := 0.8
const STARTS := 0.05
const TOUCH := 0.05
const CLEAR := 0.03
const GIVES_WAY := 7.0
const ARM_ROOM := 1.4
const ARM_ROOMS: Dictionary[StringName, float] = {&"twin_sickles": 1.55, &"destiny_sword": 1.55, &"tanto": 1.3, &"torch": 1.2, &"fists": 1.2}
const EDGES_BACK := 3.0
const SPOT_EASE := 9.0
const TUB_AIM := 0.55
const KEEPS_OFF := 1.12
const WAYS_OUT: Array[float] = [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]

@onready var _giant: AkanameGiant = get_parent()

var _tub := HurtboxComponent.new()
var _head := CollisionShape3D.new()
var _tongue: Array[CollisionShape3D] = []
var _blade: BladePath
var _swung := INF
var _landed := false
var _touch := Vector3.ZERO
var _wood: Array[Node] = []
var _spot := Vector3.ZERO

func _ready() -> void:
	_wood = _giant.find_children("tub_*", "MeshInstance3D", true, false)
	var round_tub := CylinderShape3D.new()
	round_tub.radius = TUB_WIDE
	round_tub.height = TUB_TALL
	var shape := CollisionShape3D.new()
	shape.shape = round_tub
	shape.position.y = TUB_TALL / 2.0
	_tub.add_child(shape)
	_tub.stats = _giant.get_node(^"StatsComponent")
	_tub.ignores_hits = true
	var hurtbox: HurtboxComponent = _giant.get_node(^"HurtboxComponent")
	_tub.collision_layer = hurtbox.collision_layer
	_tub.collision_mask = 0
	add_child(_tub)
	_tub.owner = _giant
	_tub.hit_ignored.connect(_on_tub_hit)
	hurtbox.hit_received.connect(func(_damage: float) -> void:
		_landed = true
		_keep_wood_dark.call_deferred())
	var ball := SphereShape3D.new()
	ball.radius = HEAD_WIDE
	_head.shape = ball
	_head.disabled = true
	_tub.add_child(_head)
	for i in 12:
		var part := CollisionShape3D.new()
		part.shape = BoxShape3D.new()
		part.disabled = true
		_tub.add_child(part)
		_tongue.append(part)

func _physics_process(delta: float) -> void:
	_keep_out(delta)
	var worn := _giant.is_alive() and not _giant.broken and _giant._risen
	_tub.monitorable = worn and _giant.hurtbox.monitorable
	_tub.global_transform = _giant.pose.tub_now.orthonormalized()
	var ducked := worn and _giant.pose.inside > 0.5
	_giant.hurtbox_shape.set_deferred(&"disabled", ducked or (worn and _tub_covers()))
	($"../Head" as BoneShapes).active = not ducked
	_head.set_deferred(&"disabled", not ducked or _giant.pose.peek < SHOWN)
	_head.global_position = _giant.pose.head_now * Vector3(0.0, 0.42, 0.0)
	_lay_tongue(ducked and _giant.tongue.is_held())
	_spot = _spot.lerp(_softest(ducked) - _giant.global_position, 1.0 - exp(-SPOT_EASE * delta))
	_watch_swing(ducked or (worn and _tub_covers()))
	if ducked:
		_give_arm_room(delta)

func _on_tub_hit() -> void:
	if not _giant.is_covered():
		return
	var tongue := _struck_tongue()
	if tongue != Vector3.INF:
		_giant.tongue_struck(tongue)

## Follows the hero's weapon ahead of the picture, so it stops on the wood and never in it
func _watch_swing(shut: bool) -> void:
	var player := _giant.get_player() as Player
	if player == null:
		return
	var swing := player.state_machine.current_state
	if shut and swing.name == &"Bounce":
		_spring_clear(player, swing)
		return
	if not shut or swing.name != &"Attack" or player.global_position.distance_to(_tub.global_position) > WATCHED:
		_blade = null
		player.hides_slash = false
		return
	var elapsed: float = player.attack_duration - swing._time_left
	if _blade == null or elapsed < _swung:
		_blade = BladePath.new(player)
		_landed = false
		_make_room(player, swing)
	_swung = elapsed
	if _landed or elapsed > player.attack_hit_end + TAIL:
		return
	var at := maxf(elapsed, player.attack_hit_start * WINDUP)
	var last := elapsed + get_process_delta_time() + get_physics_process_delta_time()
	var before := INF
	while at <= last:
		var gap := _gap(player, at)
		if gap <= 0.0:
			if before < INF:
				at -= FINE * gap / (gap - before)
			else:
				var back := at - FINE
				for i in HALVINGS:
					var middle := (at + back) / 2.0
					if _gap(player, middle) <= 0.0:
						at = middle
					else:
						back = middle
				_gap(player, at)
			_giant.tub_struck(_touch, at)
			return
		before = gap
		at += FINE

func _keep_out(delta: float) -> void:
	var player := _giant.get_player() as Player
	if player == null or _giant.pose.inside <= 0.0 or player.global_position.y - _giant.global_position.y > AkanameGiant.TUB_HEIGHT:
		return
	var middle := _giant.pose.tub_place().origin
	var off := (player.global_position - middle) * Vector3(1.0, 0.0, 1.0)
	if off.length() >= KEEPS_OFF:
		return
	var way := off.normalized() if off.length() > 0.05 else -_giant.global_basis.z
	var step := way * (KEEPS_OFF - off.length())
	player.add_collision_exception_with(_giant)
	for turn in WAYS_OUT:
		var out := way.rotated(Vector3.UP, turn) * KEEPS_OFF - off
		if not player.test_move(player.global_transform.translated(Vector3.UP * CLEAR), out) and (not player.is_on_floor() or _giant.player_has_room(out.normalized())):
			step = out
			break
	player.move_and_collide(step.limit_length(GIVES_WAY * delta))
	player.remove_collision_exception_with(_giant)

func _give_arm_room(delta: float) -> void:
	var player := _giant.get_player() as Player
	if player == null or not player.is_alive():
		return
	var short: float = ARM_ROOMS.get(player._weapon().id, ARM_ROOM) - ((player.global_position - _tub.global_position) * Vector3(1.0, 0.0, 1.0)).length()
	var away := -_toward(player)
	if short > 0.0 and _giant.player_has_room(away):
		player.move_and_collide(away * minf(short, EDGES_BACK * delta))

func _spring_clear(player: Player, bounce: State) -> void:
	var clip := player.anim_player().get_animation("%s/%s" % [bounce.LIBRARY, "ab"[bounce._turn]])
	if _blade == null:
		return
	_blade._clip = clip
	_keep_clear(player, clip.length - bounce._left)

func _keep_clear(player: Player, seconds: float) -> void:
	var step := get_physics_process_delta_time()
	var short := -minf(_gap(player, seconds), _gap(player, seconds + step))
	var way := _toward(player)
	if short > 0.0 and _giant.player_has_room(-way):
		player.move_and_collide(-way * minf(short, GIVES_WAY * step))

## Turns to the tub and steps in or back a little before the blow, so the weapon meets the wood in the middle of its swing
func _make_room(player: Player, swing: State) -> void:
	var off := angle_difference(player.armature.rotation.y, player.yaw_toward(_tub.global_position))
	if absf(off) < FACES:
		player.armature.rotation.y += off
	var back := 0.0
	var strike := INF
	var at := player.attack_step.draw_time
	while at <= player.attack_hit_end:
		if at < player.attack_hit_start - EARLY:
			back = minf(back, (_gap(player, at) - CLEAR) * player.attack_hit_start / maxf(at, STARTS))
		else:
			strike = minf(strike, _gap(player, at))
		at += COARSE
	var way := _toward(player)
	player.hides_slash = strike < LEAN_IN + maxf(swing._step.dot(way) * player.attack_hit_start, 0.0)
	if not player.hides_slash:
		return
	var step := 0.0
	if strike > -TOUCH:
		step = strike + TOUCH
	else:
		step = maxf(maxf(back, -LEAN_BACK), strike + 3.0 * TOUCH)
	if step < 0.0 and not _giant.player_has_room(-way):
		return
	swing._step = way * step / maxf(swing._time_left + player.attack_hit_start - player.attack_duration, STARTS)

func _toward(player: Player) -> Vector3:
	return ((_tub.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()

## How far the hero would have to step ahead for his weapon to touch the wood. Below 0 it is inside
func _gap(player: Player, seconds: float) -> float:
	var into := _tub.global_transform.affine_inverse()
	var way := into.basis * _toward(player)
	var flat := Vector2(way.x, way.z)
	var least := INF
	for point in _blade.at(seconds):
		var here := into * point
		if here.y < 0.0 or here.y > TUB_TALL:
			continue
		var level := here.y / WOOD_STEP
		var wide := lerpf(WOOD[int(level)], WOOD[mini(int(level) + 1, WOOD.size() - 1)], fmod(level, 1.0))
		var off := Vector2(here.x, here.z)
		var along := off.dot(flat)
		var side := off.length_squared() - along * along
		if side >= wide * wide:
			continue
		var deep := sqrt(wide * wide - side)
		var gap := -along - deep
		if gap < least and gap > -2.0 * deep:
			least = gap
			_touch = point + _toward(player) * gap
	return least

func _struck_tongue() -> Vector3:
	var player := _giant.get_player()
	if player == null:
		return Vector3.INF
	var chest := player.global_position
	var nearest := Vector2(chest.x, chest.z).distance_to(Vector2(_tub.global_position.x, _tub.global_position.z)) - TUB_WIDE
	var found := Vector3.INF
	for i in _tongue.size():
		if _tongue[i].disabled:
			continue
		var at := _tongue[i].global_position
		var gap := Vector2(chest.x - at.x, chest.z - at.z).length()
		if gap < nearest:
			nearest = gap
			found = at
	return found

func _keep_wood_dark() -> void:
	for wood: MeshInstance3D in _wood:
		wood.material_overlay = null

func soft_spot() -> Vector3:
	return _giant.global_position + _spot

func _softest(ducked: bool) -> Vector3:
	return _giant.pose.tub_place().origin + Vector3.UP * TUB_AIM if ducked else _giant.body_shape.global_position

func _lay_tongue(out: bool) -> void:
	var joints := _giant.tongue.joints
	var middle := _giant.pose.tub_place().origin
	for i in _tongue.size():
		var part := _tongue[i]
		var free := out and i + 1 < joints.size() and Vector2(joints[i + 1].x - middle.x, joints[i + 1].z - middle.z).length() > TUB_WIDE + 0.1
		part.set_deferred(&"disabled", not free)
		if not free:
			continue
		var step := joints[i + 1] - joints[i]
		(part.shape as BoxShape3D).size = Vector3(TONGUE_WIDE, TONGUE_TALL, maxf(step.length(), 0.1))
		part.global_transform = Transform3D(Basis(Vector3.UP, atan2(step.x, step.z)), joints[i].lerp(joints[i + 1], 0.5) + Vector3.UP * TONGUE_TALL * 0.4)

func _tub_covers() -> bool:
	var player := _giant.get_player()
	if player == null:
		return false
	var from := player.global_position + Vector3.UP * CHEST
	var to := Vector3(_giant.global_position.x, from.y, _giant.global_position.z)
	to = to.move_toward(from, BODY_WIDE)
	var into := _tub.global_transform.affine_inverse()
	for i in STEPS:
		var at := into * from.lerp(to, float(i) / (STEPS - 1))
		if at.y > 0.0 and at.y < TUB_TALL and Vector2(at.x, at.z).length() < TUB_WIDE:
			return true
	return false

## Finds where the hero stands and where the camera hangs so that both faces show in a talk
extends RefCounted

const FOV := 48.0
const WIDEST := 74.0
const LENS := 0.2
const NEAREST := 1.0
const FARTHEST := 1.75
const FAR_TALK := 2.7
const LONGEST_WALK := 1.7
const LEVEL := 0.35
const UNEVEN := 1.2
const LIFT := 0.12
const SEEN := 6.0
const FACE := 0.13
const HEAD_LOW := 0.24
const TALL := 0.6
const CHEAT := deg_to_rad(24.0)
const TURNS: Array[float] = [0.0, 20.0, -20.0, 40.0, -40.0, 65.0, -65.0, 95.0, -95.0, 130.0, -130.0, 180.0]
const REACHES: Array[float] = [1.3, 1.1, 1.6]
const SLANTS: Array[float] = [0.0, 14.0, -14.0, 28.0, -28.0, 42.0, -42.0]
const FRONT_SLANTS: Array[float] = [28.0, -28.0, 42.0, -42.0, 54.0, -54.0, 64.0, -64.0]
const FRONT_FOV := 34.0
const FRONT_FACE := 38.0
const BACKS: Array[float] = [1.0, 0.82, 1.2, 0.66, 0.52, 0.42]
const LIFTS: Array[float] = [0.12, 0.5, -0.12]
const WORST_FACE := 100.0
const LOOM := 0.75
const LOOK_LEVELS := 4
const MOST_BODIES := 12
const BETWEEN: Array[float] = [0.16, 0.25, 0.33, 0.42, 0.5, 0.58, 0.67, 0.75, 0.84]
const MOST_BETWEEN := 2
const SHAPE := 16.0 / 9.0
const FREE := Rect2(0.08, 0.42, 0.84, 0.44)
const BIG_FOV := 54.0
const BIG_STANDS: Array[float] = [0.0, 20.0, -20.0, 35.0, -35.0, 50.0, -50.0]
const BIG_BACKS: Array[float] = [0.0, 1.0, 2.0, 3.2]
const BIG_SIDES: Array[float] = [0.0, 15.0, 30.0, 45.0, 60.0, 75.0]
const BIG_FARS: Array[float] = [1.5, 1.75, 2.0, 2.3, 2.7]
const BIG_LIFTS: Array[float] = [0.0, -0.6, 0.5]
const BIG_FACE := 40.0
const BIG_FRONT := 50.0
const BIG_WALK := 3.6
const BIG_JUMP := 0.6
const BIG_PLACES := Rect2(0.2, 0.48, 0.6, 0.38)
const HERO_SHARE := Vector2(0.18, 0.24)

var stand := Vector3.ZERO
var eye := Transform3D.IDENTITY
var fov := FOV
## He is put on his place behind a cut, since he cannot walk there
var jumps := false
var hidden := 0
var looms := 0

var _player: Player
var _speaker: Node3D
var _hero_head := Vector3.ZERO
var _his_head := Vector3.ZERO
var _his_way := Vector3.ZERO
var _turns := true
var _size := 1.0
var _space: PhysicsDirectSpaceState3D
var _skip: Array[RID] = []
var _unseen: Array[RID] = []
var _things: Array[MeshInstance3D] = []
var _looks: Dictionary[Node, int] = {}


## hero_head is above his feet, his_way is where the speaker faces if he does not turn to the hero
static func find(player: Player, speaker: Node3D, hero_head: Vector3, his_head: Vector3, turns: bool, his_way: Vector3, may_walk: bool, things: Array[MeshInstance3D]) -> RefCounted:
	var view := _begin(player, speaker, hero_head, his_head, turns, his_way, things)
	view._search(may_walk)
	return view


## For someone far taller than the hero: both from the front, one on each side, the hero small before him
static func find_big(player: Player, speaker: Node3D, hero_head: Vector3, his_head: Vector3, his_way: Vector3, things: Array[MeshInstance3D]) -> RefCounted:
	var view := _begin(player, speaker, hero_head, his_head, false, his_way, things)
	view._search_big()
	return view


static func _begin(player: Player, speaker: Node3D, hero_head: Vector3, his_head: Vector3, turns: bool, his_way: Vector3, things: Array[MeshInstance3D]) -> RefCounted:
	var view: RefCounted = load("res://systems/talk/talk_view.gd").new()
	view._player = player
	view._speaker = speaker
	view._hero_head = hero_head
	view._his_head = his_head
	view._turns = turns
	view._his_way = _flat(his_way).normalized()
	view._size = maxf((his_head.y - speaker.global_position.y) / maxf(hero_head.y, 0.1), 1.0)
	view._space = player.get_world_3d().direct_space_state
	view._skip.assign([player.get_rid()])
	for body in [speaker] + speaker.find_children("*", "CollisionObject3D", true, false):
		if body is CollisionObject3D:
			view._skip.append(body.get_rid())
	for foe in player.get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if foe is CollisionObject3D and foe.is_inside_tree():
			view._skip.append(foe.get_rid())
	view._unseen = view._skip.duplicate()
	view._gather(things)
	return view


static func _flat(way: Vector3) -> Vector3:
	return way * Vector3(1.0, 0.0, 1.0)


## Everything drawn near the speaker, since many posts and cloths have no body to hit
static func things_near(speaker: Node3D) -> Array[MeshInstance3D]:
	var near: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in speaker.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.skin != null or not mesh.is_visible_in_tree() or mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		if box.grow(SEEN).has_point(speaker.global_position) and not _is_air(mesh) and not _is_carried(mesh):
			near.append(mesh)
	return near


static func _is_air(mesh: MeshInstance3D) -> bool:
	var material := mesh.get_active_material(0) if mesh.mesh.get_surface_count() > 0 else null
	var base := material as BaseMaterial3D
	return base != null and base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA


static func _is_carried(mesh: Node) -> bool:
	var up := mesh.get_parent()
	while up != null:
		if up is CharacterBody3D or up is Skeleton3D or up is Camera3D:
			return true
		up = up.get_parent()
	return false


func _gather(things: Array[MeshInstance3D]) -> void:
	for mesh in things:
		if is_instance_valid(mesh) and mesh.is_visible_in_tree() and (_speaker is CharacterBody3D or not _speaker.is_ancestor_of(mesh)):
			_things.append(mesh)
			var up: Node = mesh
			for level in LOOK_LEVELS:
				_looks[up] = mini(_looks.get(up, LOOK_LEVELS), level)
				up = up.get_parent()
				if up == null:
					break


func _search(may_walk: bool) -> void:
	var tries: Array[Dictionary] = []
	for place in _stands(may_walk):
		_add_tries(tries, place)
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	var best := INF
	for one in tries:
		if one["cost"] >= best:
			break
		var spot: Vector3 = one["eye"]
		if _is_stuck(spot):
			continue
		one["cost"] += _count_people(spot, one["to"]) + _count_cut_off(one)
		if one["cost"] >= best:
			continue
		var from_here: int = _count_hidden(spot, one["stand"], best - one["cost"])
		var cost: float = one["cost"] + from_here * 0.8
		if cost >= best:
			continue
		var near := _count_looms(spot, one["to"])
		cost += near * 0.22 + _between_them(spot, one["stand"]) * 0.45
		if cost < best:
			best = cost
			stand = one["stand"]
			fov = one["fov"]
			hidden = from_here
			looms = near
			eye = Transform3D(Basis.IDENTITY, spot).looking_at(one["to"])
	if best == INF:
		_keep_view()


func _keep_view() -> void:
	stand = _player.global_position
	eye = _player.camera.global_transform
	fov = _player.camera.fov
	hidden = 99


func _search_big() -> void:
	var tries: Array[Dictionary] = []
	var tall := _his_head.y - _player.global_position.y
	var half := tan(deg_to_rad(BIG_FOV) * 0.5)
	for place in _big_stands():
		var hero: Vector3 = place["at"] + _hero_head
		var look := _flat(_his_head - hero).normalized()
		for side: float in [1.0, -1.0]:
			for turn in BIG_SIDES:
				var way := _his_way.rotated(Vector3.UP, deg_to_rad(turn) * side)
				for far in BIG_FARS:
					var spot := Vector3(_his_head.x, hero.y, _his_head.z) + way * far * tall
					var there := _flat(spot - hero)
					var hero_face := rad_to_deg(look.slerp(there.normalized(), CHEAT / maxf(look.angle_to(there), CHEAT)).angle_to(there))
					var cost: float = place["cost"] + maxf(turn - BIG_FACE, 0.0) * 0.03 + maxf(hero_face - 65.0, 0.0) * 0.03
					var share := 1.1 / (there.length() * 2.0 * half)
					cost += absf(share - clampf(share, HERO_SHARE.x, HERO_SHARE.y)) * 6.0
					for lift in BIG_LIFTS:
						var from := spot + Vector3.UP * lift
						var picture := _aim_big(from, hero)
						var his := place_in(picture, BIG_FOV, _his_head)
						var mine := place_in(picture, BIG_FOV, hero)
						if not (his.is_finite() and mine.is_finite()):
							continue
						var off := his.clamp(BIG_PLACES.position, BIG_PLACES.end).distance_to(his) + mine.clamp(BIG_PLACES.position, BIG_PLACES.end).distance_to(mine)
						tries.append({"stand": place["at"], "jumps": place["jumps"], "eye": from, "picture": picture, "cost": cost + off * 10.0 + maxf(0.26 - absf(his.x - mine.x), 0.0) * 6.0 + absf(lift) * 0.15})
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	var best := INF
	for one in tries:
		if one["cost"] >= best:
			break
		var spot: Vector3 = one["eye"]
		if _is_stuck(spot):
			continue
		var from_here := _count_hidden(spot, one["stand"], best - one["cost"])
		var cost: float = one["cost"] + from_here * 0.8
		if cost >= best:
			continue
		var near := _count_looms(spot, spot - (one["picture"] as Transform3D).basis.z)
		cost += near * 0.3
		if cost < best:
			best = cost
			stand = one["stand"]
			eye = one["picture"]
			jumps = one["jumps"]
			hidden = from_here
			looms = near
	fov = BIG_FOV
	if best == INF:
		_keep_view()


func _aim_big(spot: Vector3, hero: Vector3) -> Transform3D:
	var look := (_his_head - spot).normalized() + (hero - spot).normalized()
	var picture := Transform3D(Basis.IDENTITY, spot).looking_at(spot + look)
	var low := (BIG_PLACES.get_center().y - 0.5) * 2.0 * tan(deg_to_rad(BIG_FOV) * 0.5)
	return picture.rotated_local(Vector3.RIGHT, atan(low))


func _big_stands() -> Array[Dictionary]:
	var here := _player.global_position
	var from := _speaker.global_position
	var apart := _flat(here - from).length()
	var aside := rad_to_deg(_his_way.angle_to(_flat(here - from)))
	var found: Array[Dictionary] = [{"at": here, "cost": maxf(aside - BIG_FRONT, 0.0) * 0.03, "jumps": false}]
	if not _player.is_on_floor():
		return found
	for turn in BIG_STANDS:
		for back in BIG_BACKS:
			var at := from + _his_way.rotated(Vector3.UP, deg_to_rad(turn)) * (apart + back)
			var walk := _flat(at - here).length()
			at.y = here.y
			var ground := _floor_at(at)
			if walk < 0.12 or is_nan(ground) or absf(ground - here.y) > LEVEL:
				continue
			at.y = ground
			if walk <= BIG_WALK and _can_walk(here, at):
				found.append({"at": at, "cost": 0.05 + walk * 0.08, "jumps": false})
			elif not _player.test_move(Transform3D(_player.global_basis, at + Vector3.UP * LIFT), Vector3.ZERO):
				found.append({"at": at, "cost": BIG_JUMP, "jumps": true})
	return found


func _stands(may_walk: bool) -> Array[Dictionary]:
	var here := _player.global_position
	var from := _speaker.global_position
	var out := _flat(here - from)
	var apart := out.length()
	var near := NEAREST * lerpf(1.0, _size, 0.6)
	var far := FARTHEST * lerpf(1.0, _size, 0.6)
	var found: Array[Dictionary] = []
	var wrong := maxf(near - apart, 0.0) * 6.0 + maxf(apart - far, 0.0) * 0.5
	found.append({"at": here, "cost": wrong + absf(here.y - from.y) * UNEVEN})
	if not may_walk or not _player.is_on_floor():
		return found
	out = out.normalized() if apart > 0.05 else _speaker.global_basis.z.normalized()
	if not _turns:
		out = _his_way
	for turn in TURNS:
		for reach in REACHES:
			var at := from + out.rotated(Vector3.UP, deg_to_rad(turn)) * reach * lerpf(1.0, _size, 0.6)
			at.y = here.y
			var walk := _flat(at - here).length()
			if walk < 0.12 or walk > LONGEST_WALK * lerpf(1.0, _size, 0.6):
				continue
			var ground := _floor_at(at)
			if is_nan(ground) or absf(ground - here.y) > LEVEL:
				continue
			at.y = ground
			if _can_walk(here, at):
				found.append({"at": at, "cost": 0.12 + walk * 0.4 + absf(at.y - from.y) * UNEVEN})
	return found


func _floor_at(at: Vector3) -> float:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.7, at + Vector3.DOWN * 0.7, 1, _skip))
	return hit["position"].y if not hit.is_empty() else NAN


func _can_walk(from: Vector3, to: Vector3) -> bool:
	return not _player.test_move(Transform3D(_player.global_basis, from + Vector3.UP * LIFT), to - from) \
		and not is_nan(_floor_at((from + to) * 0.5))


func _add_tries(tries: Array[Dictionary], place: Dictionary) -> void:
	var at: Vector3 = place["at"]
	var hero := at + _hero_head
	var line := _flat(_his_head - hero)
	if line.length() < 0.2:
		return
	var along := line.normalized()
	var middle := (hero + _his_head) * 0.5
	var camera := _player.get_viewport().get_camera_3d()
	var front: bool = _speaker.get(&"talk_from_front") == true
	var side_now := signf(along.cross(Vector3.UP).dot(camera.global_position - middle)) if camera != null else 1.0
	for side: float in [1.0, -1.0]:
		for slant in FRONT_SLANTS if front else SLANTS:
			var way := (along.cross(Vector3.UP) * side).rotated(Vector3.UP, deg_to_rad(slant))
			var his := _his_way if not _turns else (-along).slerp(way, CHEAT / (PI / 2.0))
			var his_face := rad_to_deg(his.angle_to(way))
			var hero_face := rad_to_deg(along.slerp(way, CHEAT / (PI / 2.0)).angle_to(way))
			var turned := maxf(his_face - 75.0, 0.0) * 0.03 + maxf(hero_face - 75.0, 0.0) * 0.024
			if his_face > WORST_FACE:
				turned += 1.5
			if front:
				turned = maxf(his_face - FRONT_FACE, 0.0) * 0.06
			var span := line.length() * (cos(deg_to_rad(slant)) if front else 1.0)
			for back in BACKS:
				var reach := (1.35 * lerpf(1.0, _size, 0.8) + line.length() * 0.62) * back
				for lift in LIFTS:
					var spot := middle + way * reach + Vector3.UP * lift
					var wide := clampf(rad_to_deg(2.0 * atan((span * 0.5 + 0.38 * _size) / 1.7 / reach)), FRONT_FOV if front else FOV, WIDEST)
					wide = maxf(wide, minf(rad_to_deg(2.0 * atan((absf(hero.y - _his_head.y) * 0.5 + 0.5 * _size) / reach)), WIDEST))
					wide = maxf(wide, minf(rad_to_deg(2.0 * atan(absf(hero.y - _his_head.y) * 1.4 / reach)), WIDEST))
					var apart := absf(hero.y - _his_head.y)
					if apart > TALL:
						wide = maxf(wide, minf(rad_to_deg(2.0 * atan(apart / 0.62 / reach)), WIDEST))
					var half := reach * tan(deg_to_rad(wide) * 0.5)
					var drop := maxf(HEAD_LOW * half, apart * 0.5 - half * 0.04)
					tries.append({
						"stand": at, "eye": spot, "to": middle + Vector3.UP * drop, "fov": wide,
						"cost": place["cost"] + turned + absf(back - 1.0) * 0.6 + absf(lift - LIFTS[0]) * 0.35 + absf(slant) * 0.002 + (0.12 if side != side_now else 0.0),
					})


func _is_stuck(spot: Vector3) -> bool:
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if is_blocked(spot, spot + way * LENS):
			return true
	return false


func _count_hidden(spot: Vector3, at: Vector3, most: float) -> int:
	var count := 0
	for head: Vector3 in [_his_head, at + _hero_head]:
		var face := FACE * (_size if head == _his_head else 1.0)
		var across := (head - spot).cross(Vector3.UP).normalized() * face
		for point: Vector3 in [head, head + across, head - across, head + Vector3.UP * face, head + Vector3.DOWN * face, head + Vector3.DOWN * face * 2.8]:
			if is_blocked(spot, point):
				count += 1
				if count * 0.8 >= most:
					return count
	return count


## Where a point shows in the picture, 0 to 1 from the top left
func place_in(picture: Transform3D, wide: float, point: Vector3) -> Vector2:
	var at := picture.affine_inverse() * point
	if at.z > -0.05:
		return Vector2(INF, INF)
	var half := tan(deg_to_rad(wide) * 0.5) * -at.z
	return Vector2(0.5 + at.x / half / SHAPE * 0.5, 0.5 - at.y / half * 0.5)


func _count_cut_off(one: Dictionary) -> float:
	var picture := Transform3D(Basis.IDENTITY, one["eye"]).looking_at(one["to"])
	var cost := 0.0
	for head: Vector3 in [_his_head, (one["stand"] as Vector3) + _hero_head]:
		var at := place_in(picture, one["fov"], head)
		cost += minf(at.clamp(FREE.position, FREE.end).distance_to(at) * 8.0, 4.0)
	return cost


## Someone else standing before the lens, or big beside the two
func _count_people(spot: Vector3, to: Vector3) -> float:
	var cost := 0.0
	var ahead := (to - spot).normalized()
	var depth := _flat(to - spot).length()
	for other: Node3D in _player.get_tree().get_nodes_in_group(NPC.GROUP):
		if other == _speaker:
			continue
		var way := other.global_position + Vector3.UP * 0.7 - spot
		var deep := way.dot(ahead)
		if way.length() < 0.7:
			cost += 3.0
		elif deep > 0.0 and deep < depth * 1.1 and rad_to_deg(ahead.angle_to(way)) < 48.0:
			cost += lerpf(1.2, 0.3, deep / depth / 1.1)
	return cost


func _between_them(spot: Vector3, at: Vector3) -> int:
	var count := 0
	for share: float in BETWEEN:
		if is_blocked(spot, (at + _hero_head).lerp(_his_head, share)):
			count += 1
			if count == MOST_BETWEEN:
				break
	return count


## Things right before the lens fill the picture even when they hide no face
func _count_looms(spot: Vector3, to: Vector3) -> int:
	var count := 0
	var look := Basis.looking_at(to - spot)
	for x: float in [-0.62, -0.3, 0.3, 0.62]:
		for y: float in [-0.25, 0.2]:
			if is_blocked(spot, spot + look * Vector3(x, y, -1.0).normalized() * LOOM):
				count += 1
	return count


func is_blocked(from: Vector3, to: Vector3) -> bool:
	for i in MOST_BODIES:
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, _unseen))
		if hit.is_empty():
			break
		if not _is_drawn(hit["collider"]):
			return true
		_unseen.append(hit["rid"])
	for mesh in _things:
		if not is_instance_valid(mesh):
			continue
		var into := mesh.global_transform.affine_inverse()
		var a := into * from
		var b := into * to
		if mesh.get_aabb().intersects_segment(a, b) == null:
			continue
		var faces := mesh.mesh.generate_triangle_mesh()
		if faces != null and not faces.intersect_segment(a, b).is_empty():
			return true
	return false


## A stall is one solid box to bodies, so where the look is known only the look counts
func _is_drawn(body: Object) -> bool:
	var node := body as Node
	return node != null and (_looks.has(node) or (_looks.get(node.get_parent(), LOOK_LEVELS) as int) < 2)

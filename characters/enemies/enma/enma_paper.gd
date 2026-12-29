extends Node3D

signal lands(spot: Vector3)
signal lets_go(wound: float)

const LOOK := preload("res://characters/enemies/enma/enma_paper.gdshader")
const EMBER := preload("res://characters/enemies/enma/enma_ember.gdshader")
const FIRE := preload("res://characters/enemies/enma/fire/enma_paper_fire.gdshader")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const ScrollFire := preload("res://characters/enemies/enma/fire/enma_scroll_fire.gd")
const Written := preload("res://characters/enemies/enma/enma_script.gd")
const Page := preload("res://characters/enemies/enma/enma_page.gd")
const GROUP := &"laid_paper"
const WIDE := Page.FIGHT_WIDE
const KNOTS := 48
const FALLS := 0.22
const ROLLS := 0.54
const STARTS_FAST := 1.35
const LIFT := 0.045
const PAST_EDGE := 0.1
const LANDS_PAST := 0.62
const ARCH := 0.45
const HAND_ROLL := Vector2(0.11, 0.085)
const HAND_ROD := 0.072
const END_ROLL := Vector2(0.125, 0.085)
const END_ROD := 0.05
const END_ROD_SIZE := 1.4
const WAVE_FROM := 0.12
const WAVE_SPEED := 46.0
const HUMP := Vector2(0.28, 1.2)
const LETS_GO := 0.22
const GONE_FROM := 0.25
const GONE_BY := 0.5
const ROD_ENDS := 0.13
const BEFORE_HIM := 0.42
const NEAR_DESK := 0.72
const BESIDE_HIM := 0.35
const CHEST := 0.6
const PUSHED := 0.2
const SLIPS := 16.0
const CLEARS := 9.0
const FIRE_IN_ROW := 5
const FIRE_APART := 0.24
const FIRE_OUTLASTS := 1.35

var hand: Node3D
var mark: DangerMarker
var mark_from := 0.0
var desk_at := 0.0

var _sheet: MeshInstance3D
var _rod: MeshInstance3D
var _look := ShaderMaterial.new()
var _fire: MultiMeshInstance3D
var _fire_look: ShaderMaterial
var _floor_fire: ScrollFire
var _length := 0.0
var _edge := Vector2.ZERO
var _since := 0.0
var _slope := 1.0
var _shown := 0.0
var _landed := false
var _jerk := -1.0
var _held := true
var _burns := false
var _burnt := 0.0
var _met_hero := false
var _side := 0.0
var _hides := 0.0
var _from := Vector2.ZERO
var _aside := 0.0
var _across_hand := Vector3.RIGHT
var _curve := PackedVector2Array()


static func roll_out(parent: Node, place: Transform3D, length: float, edge: Vector2, roll: Mesh, look: Material, from: Node3D = null) -> Node3D:
	var paper: Node3D = new()
	parent.add_child(paper)
	paper.global_transform = place
	paper._length = length
	paper._edge = edge
	paper.hand = from
	paper._make(roll, look)
	return paper


func _make(roll: Mesh, look: Material) -> void:
	add_to_group(GROUP)
	_look.shader = LOOK
	_fire = Flames.blocks(ceili((_length + 2.0) / FIRE_APART) * FIRE_IN_ROW, FIRE)
	_fire_look = Flames.look_of(_fire)
	_fire_look.set_shader_parameter(&"in_row", FIRE_IN_ROW)
	_fire_look.set_shader_parameter(&"apart", FIRE_APART)
	_fire_look.set_shader_parameter(&"only_hanging", ScrollFire.Sim.can_run())
	_fire.hide()
	add_child(_fire)
	for part: Array in [[&"script_picture", Written.ink()], [&"wide", WIDE], [&"size", Page.FIGHT_SIZE], [&"deep", Written.DEEP], [&"pitch", Written.PITCH], [&"columns", float(Written.COLUMNS)], [&"hump_high", HUMP.x], [&"hump_long", HUMP.y], [&"origin", global_position], [&"along", -global_basis.z], [&"across", global_basis.x]]:
		_tell(part[0], part[1])
	if ScrollFire.Sim.can_run():
		ScrollFire.warm_up(ScrollFire.GRID, 1)
	_sheet = MeshInstance3D.new()
	_sheet.mesh = Page.ribbon(320, 8)
	_sheet.material_override = _look
	_sheet.custom_aabb = AABB(Vector3(-22.0, -4.0, -22.0), Vector3(44.0, 12.0, 44.0))
	_fire.custom_aabb = _sheet.custom_aabb
	add_child(_sheet)
	_rod = MeshInstance3D.new()
	_rod.mesh = Page.long_rod(roll, WIDE / END_ROD_SIZE / 2.0)
	_rod.material_override = look
	add_child(_rod)
	if hand != null:
		(hand.find_parent("Skeleton3D") as Skeleton3D).skeleton_updated.connect(_follow)
	_follow()


func _exit_tree() -> void:
	if ScrollFire.Sim.can_run():
		ScrollFire.Sim.drop_spare(ScrollFire.SOURCE)


func _process(delta: float) -> void:
	_since += delta
	if _jerk >= 0.0:
		_jerk += WAVE_SPEED * delta
	_follow()
	var hero := get_tree().get_first_node_in_group(&"player") as Player
	if hero == null:
		return
	if not _met_hero:
		_meet_hero(hero)
	_make_way(hero, delta)


func _follow() -> void:
	if not is_inside_tree():
		return
	var share := _paid_out()
	if _held:
		_hold(share)
	_lay_curve()
	_shown = _run_out(_since)
	var landing := _curve[KNOTS]
	if not _landed and _shown >= _slope:
		_landed = true
		lands.emit(global_transform * Vector3(0.0, landing.y, -landing.x))
	share = _paid_out()
	var end := sqrt(lerpf(END_ROLL.x * END_ROLL.x, END_ROLL.y * END_ROLL.y, share)) * lerpf(END_ROLL.y / END_ROLL.x, 1.0, smoothstep(0.0, 0.7, _shown / _slope))
	for part: Array in [[&"curve", _curve], [&"drop", _slope], [&"shown", _shown], [&"across_hand", _across_hand], [&"aside", _aside], [&"hangs", _slope], [&"hand_roll", Vector2(_hand_radius(share), HAND_ROD)], [&"end_roll", Vector2(end, END_ROD)], [&"jerk", _jerk], [&"wave", 1.0 - 0.85 * share]]:
		_tell(part[0], part[1])
	var tip := _middle(_shown)
	var way := (tip - _middle(_shown - 0.06)).normalized()
	var middle := tip + Vector2(-way.y, way.x) * end
	_rod.transform = Transform3D(Basis(Vector3.RIGHT, -_shown / end) * Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3.ONE * END_ROD_SIZE), Vector3(0.0, middle.y, -middle.x))
	if _floor_fire != null:
		_floor_fire.reach(maxf(_shown - _slope, 0.0))
	if _landed and is_instance_valid(mark):
		mark.cover(tip.x - mark_from + end)


func _hold(share: float) -> void:
	var inside := global_transform.affine_inverse()
	var middle := Vector3(0.0, _edge.y + 0.9, -(_edge.x - 0.8))
	_across_hand = global_basis.x
	if is_instance_valid(hand):
		middle = inside * (hand.global_transform * Vector3(0.0, 0.0, Page.FIGHT_GRIP))
		_across_hand = hand.global_basis.z.normalized()
		if _across_hand.dot(global_basis.x) < 0.0:
			_across_hand = -_across_hand
	_aside = middle.x
	_from = Vector2(-middle.z, middle.y + _hand_radius(share))


func _lay_curve() -> void:
	var high := ARCH * (1.0 - smoothstep(0.0, 1.0, _since / (FALLS + ROLLS)))
	var over := Vector2(maxf(_edge.x + PAST_EDGE, _from.x + 0.25), _edge.y)
	var down := Vector2(over.x + LANDS_PAST, LIFT)
	var drops := Vector2(0.3, -1.0).normalized()
	var reach := _from.distance_to(over)
	var bends := [_from, _from + Vector2(reach * 0.42, reach * 0.06 + high), over - drops * reach * 0.4 + Vector2(0.0, high * 0.5), over, over + drops * 1.1, down - Vector2(0.5, 0.0), down]
	var fine := PackedVector2Array()
	for part in [0, 3]:
		for i in 32:
			fine.append((bends[part] as Vector2).bezier_interpolate(bends[part + 1], bends[part + 2], bends[part + 3], i / 32.0))
	fine.append(down)
	var gone := PackedFloat32Array([0.0])
	for i in range(1, fine.size()):
		gone.append(gone[-1] + fine[i].distance_to(fine[i - 1]))
	_slope = gone[-1]
	_curve.resize(KNOTS + 1)
	var at := 0
	for i in KNOTS + 1:
		var wanted := _slope * i / KNOTS
		while at < fine.size() - 2 and gone[at + 1] < wanted:
			at += 1
		_curve[i] = fine[at].lerp(fine[at + 1], clampf((wanted - gone[at]) / maxf(gone[at + 1] - gone[at], 0.0001), 0.0, 1.0))


func _middle(along: float) -> Vector2:
	if along >= _slope:
		return _curve[KNOTS] + Vector2(along - _slope, 0.0)
	var k := maxf(along, 0.0) / _slope * KNOTS
	var i := mini(int(k), KNOTS - 1)
	return _curve[i].lerp(_curve[i + 1], k - i)


func _on_floor() -> float:
	return maxf(_length - END_ROLL.x - _edge.x - PAST_EDGE - LANDS_PAST, 0.5)


func _run_out(seconds: float) -> float:
	if seconds < FALLS:
		return _slope * maxf(pow(seconds / FALLS, 1.6), 0.01)
	var part := minf((seconds - FALLS) / ROLLS, 1.0)
	return _slope + _on_floor() * (STARTS_FAST * part - (STARTS_FAST - 1.0) * part * part)


func _paid_out() -> float:
	return clampf(_shown / (_slope + _on_floor()), 0.0, 1.0)


func _hand_radius(share: float) -> float:
	return sqrt(lerpf(HAND_ROLL.x * HAND_ROLL.x, HAND_ROLL.y * HAND_ROLL.y, share))


func _hangs_at(high: float) -> float:
	for i in range(KNOTS, 0, -1):
		if _curve[i - 1].y >= high:
			return _curve[i].x
	return _curve[0].x


func hides_hero() -> bool:
	return _hides > 0.0


func _make_way(hero: Player, delta: float) -> void:
	var stands := hero.get_global_transform_interpolated().origin
	var at := global_transform.affine_inverse() * stands
	var gap := _hangs_at(CHEST) + at.z
	var wanted := _side
	if _side == 0.0 or absf(at.x) > WIDE / 2.0 + BESIDE_HIM:
		_side = 1.0 if gap > 0.0 else -1.0
		wanted = _side
	elif absf(gap) > PUSHED:
		wanted = signf(gap)
	elif absf(_side) < 1.0:
		wanted = signf(_side)
	_side = move_toward(_side, wanted, SLIPS * delta)
	var chest := stands + Vector3.UP * CHEST
	var camera := get_viewport().get_camera_3d()
	var seen_from := camera.global_position if camera != null else chest
	var eye := global_transform.affine_inverse() * seen_from
	var hidden := gap > -PUSHED and -eye.z > _hangs_at(CHEST) and absf(at.x) < WIDE / 2.0 + BESIDE_HIM
	_hides = move_toward(_hides, 1.0 if hidden else 0.0, CLEARS * delta)
	for part: Array in [[&"hero", Vector3(-at.z, at.x, 1.0)], [&"hero_at", chest], [&"seen_from", seen_from], [&"hero_side", _side], [&"hides", _hides], [&"desk_at", desk_at]]:
		_tell(part[0], part[1])


static func falls_past(place: Transform3D, edge: float, spot: Vector3) -> float:
	var at := place.affine_inverse() * spot
	if absf(at.x) > WIDE / 2.0 + BESIDE_HIM or -at.z > edge + NEAR_DESK or -at.z < edge:
		return edge
	return -at.z + BEFORE_HIM - PAST_EDGE


func _meet_hero(hero: Player) -> void:
	if _burns:
		return
	var at := global_transform.affine_inverse() * (hero.global_position + hero.velocity * PlayerBump.LEAD)
	var landing := _curve[KNOTS].x
	if absf(at.x) > WIDE / 2.0 + ROD_ENDS or -at.z < _edge.x or -at.z > _length:
		return
	if _run_out(_since + PlayerBump.LEAD) < _slope + maxf(-at.z - landing, -0.3):
		return
	_met_hero = true
	hero.bump.roll_under(-global_basis.z, END_ROLL.x * 2.0)


func top_at(point: Vector3) -> float:
	var at := global_transform.affine_inverse() * point
	var along := _slope - at.z - _curve[KNOTS].x
	if not _landed or absf(at.x) > WIDE / 2.0 or along < _slope - LANDS_PAST * 0.5 or along > _shown or _burnt >= GONE_BY:
		return -INF
	var hump := 0.0 if _jerk < 0.0 else exp(-pow((along - _jerk) / HUMP.y, 2.0)) * HUMP.x
	return global_position.y + (LIFT + hump) * (1.0 - smoothstep(GONE_FROM, GONE_BY, _burnt))


func jerk() -> void:
	_jerk = 0.6
	create_tween().tween_method(_heat, 0.0, 1.0, WAVE_FROM)


func _heat(amount: float) -> void:
	_look.set_shader_parameter(&"heat", amount)


func burn_away(seconds: float) -> void:
	if _burns:
		return
	_burns = true
	_fire.show()
	if ScrollFire.Sim.can_run():
		_floor_fire = ScrollFire.burn(self, _slope, _curve[KNOTS].x, maxf(_shown - _slope, 0.0), WIDE)
	var embers := ShaderMaterial.new()
	embers.shader = EMBER
	embers.set_shader_parameter(&"own", 1.0)
	_rod.material_override = embers
	create_tween().tween_method(func(left: float) -> void: embers.set_shader_parameter(&"shown", left), 1.0, 0.0, seconds * 0.7)
	create_tween().tween_callback(_let_go).set_delay(seconds * LETS_GO)
	var tween := create_tween()
	tween.tween_method(_burn, 0.0, FIRE_OUTLASTS, seconds * FIRE_OUTLASTS)
	tween.tween_callback(queue_free)


func _burn(amount: float) -> void:
	_burnt = amount
	_tell(&"burnt", amount)
	if _floor_fire != null:
		_floor_fire.burnt = amount
	if amount >= 1.0 and _sheet.visible:
		_sheet.hide()
		remove_from_group(GROUP)


func _tell(part: StringName, value: Variant) -> void:
	_look.set_shader_parameter(part, value)
	_fire_look.set_shader_parameter(part, value)


func _let_go() -> void:
	_held = false
	_look.set_shader_parameter(&"hand_shown", 0.0)
	lets_go.emit(_hand_radius(_paid_out()) / HAND_ROLL.x)

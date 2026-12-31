## Gozu's last scene: he fights to stay up, his knees go one after the other, the fire on his horns tears loose,
## circles over him and flies off to light the cave's last torches,
## the Gate Seal tears off his belt, and he fades on his knees in their light
extends BossEnding

const SEAL := preload("res://assets/summit/gate_seal_hung.tscn")
const THUD := preload("res://assets/sfx/secrets/chest_settle.wav")
const Flame := preload("res://characters/enemies/gozu/fire/gozu_flame.gd")
const TEAR := preload("res://assets/sfx/seal/snap.wav")
const WHOOSH := preload("res://assets/sfx/enemies/heavy_swing.wav")
const FALL := &"death"
const REELS := &"crash"
const REEL_PACE := 0.85
const REEL_STEPS: Array[float] = [0.3, 0.95]
const SINKS_FROM := 1.05
const SINK_BLEND := 0.35
const SINKS: Array[Vector2] = [Vector2(1.05, 0.3), Vector2(1.65, 0.76), Vector2(1.85, 0.74), Vector2(2.2, 0.6), Vector2(2.6, 1.02), Vector2(3.4, 1.42), Vector2(10.8, 1.46), Vector2(12.4, 1.92)]
const ONE_KNEE_AT := 1.62
const KNEES_AT := 2.55
const HEAVES := 0.02
const GRIT_AT: Array[float] = [2.6, 2.75, 2.95]
const ROOF := 12.0
const FLARE_AT := 2.75
const LIFT_AT := 3.3
const HORNS_OUT := 0.3
const CIRCLES: Array[float] = [1.2, 1.7]
const FLIGHTS: Array[float] = [1.8, 1.9]
const LEAST_TURNS: Array[float] = [0.5, 0.9]
const WIDE_AT := 3.95
const BACK_AT := 7.6
const CROSS := 0.35
const WALL_AT := 2.6
const FADE_AT := 11.4
const LAST_AT := 10.85
const WARMTH := 13.0
const WARM_HIGH := 4.0
const WARM_REACH := 24.0
const LAST_KEY := 1.8
const REELS_LIT := 2.5
const RING_TOP := 4.1
const FAR_COSTS := 0.3
const FACES := 3.0
const ZOOM := 4.0
const CLUB_LIES_BY := 3.4
const CLUB_THICK := 0.14
const GLOW := Color(1.0, 0.6, 0.3)
const WARM_GLOW := Color(1.0, 0.52, 0.22)
const GLOW_LIGHT := 6.0
const HEAD := 1.5
const AROUND := 24
const WIDE_FAR: Array[float] = [12.0, 10.0, 8.0, 6.5, 5.2, 4.0]
const WIDE_HIGH: Array[float] = [1.5, 2.6]
const WIDE_ROOM := 1.2
const WIDEST := 78.0
const OFF_TORCH := 5.0
const LAST_FAR: Array[float] = [4.6, 3.8]
const LOOK_UP := 1.0
const PULL := 0.5
const LAST_SIDE := 0.45
const HERO_WAY := 0.5
const SEAL_SIZE := 0.72
const BELT_SIZE := 0.875
const STRAIGHTEN := 0.35
const PAST_HIS_FACE := 0.95

var _belt: Node3D
var _belt_light: OmniLight3D
var _worn: Node3D
var _hung := Quaternion.IDENTITY
var _flames: Array[Node3D] = []
var _wide := Transform3D.IDENTITY
var _wide_lens := 0.0
var _last_way := Vector3.ZERO
var _last_far := 0.0
var _torchlight: OmniLight3D
var _warmth: OmniLight3D


func _init() -> void:
	length = 13.6
	rip_at = 7.9
	cut_at = 8.55
	top_at = 8.75
	catch_at = 9.3


func _prepare() -> void:
	_worn = player.get_node(^"Armature/Skeleton3D/WornSeal")
	_worn.hide()
	_belt = (boss.get_node(^"Model") as Node3D).find_child("GateSeal", true, false)
	_belt_light = OmniLight3D.new()
	_belt_light.light_color = glow
	_belt_light.omni_range = 3.0
	_belt_light.light_energy = 0.0
	add_child(_belt_light)
	boss.play_anim(REELS, 0.2, REEL_PACE)
	for step in REEL_STEPS:
		at(step, _step)
	at(SINKS_FROM, boss.play_anim.bind(FALL, SINK_BLEND, 0.0))
	at(ONE_KNEE_AT, _one_knee)
	at(KNEES_AT, _knees)
	for moment in GRIT_AT:
		at(moment, _drop_grit)
	(boss as GozuBoss).look.set_horns_alight()
	at(FLARE_AT, _flare)
	at(LIFT_AT, _lift_fire)
	at(rip_at, _tear)
	at(WALL_AT, lower_wall)
	at(FADE_AT, (boss as GozuBoss).fade_away)
	at(LAST_AT, _look_back)
	_torchlight = OmniLight3D.new()
	_torchlight.light_color = GLOW
	_torchlight.omni_range = 6.0
	_torchlight.light_energy = 0.0
	add_child(_torchlight)
	_warmth = OmniLight3D.new()
	_warmth.light_color = WARM_GLOW
	_warmth.omni_range = WARM_REACH
	_warmth.omni_attenuation = 0.7
	_warmth.light_energy = 0.0
	_warmth.light_specular = 0.0
	add_child(_warmth)
	_warmth.global_position = boss.global_position + Vector3.UP * WARM_HIGH
	_send_fire()
	if _wide_lens > 0.0:
		at(WIDE_AT, func() -> void: cutscene.cross_to(_wide, CROSS))
		at(BACK_AT, func() -> void: cutscene.cross_to(_boss_view(time), CROSS))


func _show(moment: float) -> void:
	_belt_light.global_position = _belt.global_position + way * 0.35 + Vector3.UP * 0.1
	_belt_light.light_energy = 0.4 * smoothstep(rip_at - 0.8, rip_at - 0.1, moment)
	_belt_light.visible = moment < rip_at
	if moment >= SINKS_FROM:
		boss.anim_player.seek(_sunk(moment), true)
		_rest_club(smoothstep(KNEES_AT, CLUB_LIES_BY, moment))
	var stays := 1.0 - smoothstep(length - HOME, length, moment)
	_torchlight.light_energy = REELS_LIT * (1.0 - smoothstep(LIFT_AT, WIDE_AT, moment))
	_torchlight.global_position = boss.global_position + (_last_way if moment >= LAST_AT else way).rotated(Vector3.UP, 0.9) * 2.2 + Vector3.UP * 2.6
	_warmth.light_energy = 0.0
	for flame in _flames:
		var lit := smoothstep(0.0, 0.9, moment - LIFT_AT - flame.seconds()) * stays / _flames.size()
		_torchlight.light_energy += GLOW_LIGHT * lit
		_warmth.light_energy += WARMTH * lit
	for flame in _flames:
		flame.show_at(moment - LIFT_AT)
		if flame.arrived(moment - LIFT_AT):
			(boss as GozuBoss).torches.light(flame.torch)


func _flare() -> void:
	(boss as GozuBoss).look.set_horns_alight()
	sound((boss as GozuBoss).ignite_sound, boss.global_position + Vector3.UP * 2.0, -2.0)


func _sunk(moment: float) -> float:
	var last := SINKS[0]
	for next in SINKS:
		if moment < next.x:
			return lerpf(last.y, next.y, smoothstep(last.x, next.x, moment)) + HEAVES * sin(moment * 2.4) * smoothstep(SINKS[5].x, SINKS[5].x + 1.0, moment)
		last = next
	return last.y


func _rest_club(share: float) -> void:
	var club: MeshInstance3D = boss._weapon
	club.basis = boss._weapon_rest
	var reach := -club.global_basis.z
	var long := -club.get_aabb().position.z * reach.length()
	var drop := clampf((boss.global_position.y + CLUB_THICK - club.global_position.y) / long, -1.0, 1.0)
	var flat := (reach * Vector3(1.0, 0.0, 1.0)).normalized() * sqrt(1.0 - drop * drop)
	club.global_basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(reach.normalized(), flat + Vector3.UP * drop), share)) * club.global_basis


func _step() -> void:
	var gozu := boss as GozuBoss
	sound(gozu.hoof_sounds.pick_random(), boss.global_position, 2.0, 0.9)
	sound(gozu.chain_sound, boss.global_position + Vector3.UP, -4.0)
	cutscene.shake(0.05, 0.25)
	gozu._show_dust(boss.global_position - way * 0.2, 0.4, 0.6)


func _one_knee() -> void:
	sound(THUD, boss.global_position, 0.0, 1.15)
	cutscene.shake(0.08, 0.35)
	(boss as GozuBoss)._show_dust(boss.global_position + way * 0.3, 0.6, 0.7)


func _drop_grit() -> void:
	var from := boss.global_position + Vector3.UP * 1.5 + (way * randf_range(-2.4, -0.4) + way.cross(Vector3.UP) * randf_range(-2.4, 2.4))
	var hit := boss.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF, 1, cutscene._ignored()))
	if not hit.is_empty():
		(boss as GozuBoss)._show_dust(hit.position + Vector3.DOWN * 0.3, 0.3, 0.7)


func _lift_fire() -> void:
	(boss as GozuBoss).look.put_out(HORNS_OUT)
	sound(WHOOSH, boss.global_position + Vector3.UP * 2.0, 2.0, 0.6)


func _send_fire() -> void:
	var torches := (boss as GozuBoss).torches
	if torches == null:
		return
	var horns := (boss as GozuBoss).look.horns()
	var goals := torches.get_children()
	var across := boss.global_basis.x
	if (horns[0].global_position - horns[1].global_position).dot(across) * (goals[0].global_position - goals[1].global_position).dot(across) < 0.0:
		horns.reverse()
	for i in goals.size():
		var side := across if (horns[i].global_position - horns[1 - i].global_position).dot(across) > 0.0 else -across
		_flames.append(Flame.on(self, horns[i], side, goals[i], CIRCLES[i], FLIGHTS[i], LEAST_TURNS[i], cutscene._ignored()))
		at(LIFT_AT + CIRCLES[i], sound.bind(WHOOSH, boss.global_position + Vector3.UP * 3.5, 0.0, 0.8))
	_find_wide()
	_find_last()


func _flame_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for flame in _flames:
		spots.append((flame.torch.get_node(^"Light") as Node3D).global_position)
	return spots


func _find_wide() -> void:
	var here := boss.global_position
	var spots := _flame_spots()
	var most := 0.0
	for i in AROUND:
		for far in WIDE_FAR:
			for high in WIDE_HIGH:
				var eye := here + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND) * far + Vector3.UP * high
				if _free_share(here + Vector3.UP * HEAD, eye) < 1.0 or spots.any(func(spot: Vector3) -> bool: return eye.distance_to(spot) < OFF_TORCH):
					continue
				var seen: Array[Vector3] = [here + Vector3.UP * HEAD]
				for spot in spots:
					if _sees(eye, spot):
						seen.append(spot)
				var over: Array[Vector3] = seen + ([here, here + Vector3.UP * RING_TOP] as Array[Vector3])
				var shot := _frame(eye, over)
				var lens := _lens_for(shot, over)
				if seen.size() == 1 or lens > WIDEST:
					continue
				var worth := seen.size() * 10.0 - lens * 0.1 - far * FAR_COSTS
				if worth > most:
					most = worth
					_wide = shot
					_wide_lens = maxf(lens, 40.0)


func _sees(eye: Vector3, spot: Vector3) -> bool:
	return (boss as GozuBoss).sight.sees(eye, spot)


func _frame(eye: Vector3, seen: Array[Vector3]) -> Transform3D:
	var middle := Vector3.ZERO
	for spot in seen:
		middle += (spot - eye).normalized()
	return Transform3D(Basis.looking_at(middle), eye)


func _lens_for(shot: Transform3D, seen: Array[Vector3]) -> float:
	var picture := get_viewport().get_visible_rect().size
	var wide := 0.0
	for spot in seen:
		var at_eye := shot.affine_inverse() * spot
		if at_eye.z > -0.5:
			return INF
		wide = maxf(wide, maxf(absf(at_eye.y), absf(at_eye.x) * picture.y / picture.x) / -at_eye.z)
	return rad_to_deg(2.0 * atan(wide * WIDE_ROOM))


func _find_last() -> void:
	var here := boss.global_position
	var most := -INF
	for i in AROUND:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND)
		for far in LAST_FAR:
			var eye := here + out * far + Vector3.UP
			if _free_share(here + Vector3.UP * 1.3, eye + out * PULL) < 1.0:
				continue
			var worth := out.dot(way) * FACES - (3.0 if out.angle_to(way) < HERO_WAY else 0.0)
			for spot in _flame_spots():
				var aside := ((spot - eye) * Vector3(1.0, 0.0, 1.0)).angle_to(-out)
				if aside > 0.15 and aside < LAST_SIDE and _sees(eye, spot):
					worth += 4.0
			if worth > most:
				most = worth
				_last_way = out
				_last_far = far


func _look_back() -> void:
	_key.light_energy = LAST_KEY
	_key.light_color = GLOW
	_key.omni_range = 8.0
	cutscene.cross_to(_last_view(), CROSS)


func _last_view() -> Transform3D:
	var here := boss.global_position
	if _last_far <= 0.0:
		return _boss_view(0.0)
	return Transform3D(Basis.IDENTITY, here + _last_way * (_last_far + PULL * smoothstep(LAST_AT, length, time)) + Vector3.UP).looking_at(here + Vector3.UP * lerpf(1.2, 1.05, smoothstep(LAST_AT, length, time)))


func _hero_view(moment: float) -> Transform3D:
	return _last_view() if time >= LAST_AT else super(moment)


func _knees() -> void:
	sound(THUD, boss.global_position, 4.0, 0.85)
	sound((boss as GozuBoss).smash_sound, boss.global_position, -6.0, 0.8)
	cutscene.shake(0.16, 0.9)
	(boss as GozuBoss)._show_dust(boss.global_position + way * 0.3, 1.2, 1.3)


func _tear() -> void:
	sound(TEAR, _belt.global_position, 2.0)
	sound(WHOOSH, _belt.global_position, -2.0, 1.5)
	_hung = (Basis(Vector3.UP, player.armature.global_rotation.y) * _spin(rip_at)).get_rotation_quaternion().inverse() * _belt.global_basis.get_rotation_quaternion()
	_belt.hide()


func _make_item() -> Node3D:
	var seal: Node3D = SEAL.instantiate()
	var holder := Node3D.new()
	holder.add_child(seal)
	seal.scale = Vector3.ONE * SEAL_SIZE
	return holder


func _item_start() -> Vector3:
	return _belt.global_position


## Out in front of him first, then up, so it passes his bowed head
func item_place(moment: float) -> Vector3:
	var place := super(moment)
	if moment >= top_at:
		return place
	var up := clampf((moment - rip_at) / (top_at - rip_at), 0.0, 1.0)
	var late := _item_start().y - place.y
	return place + way * PAST_HIS_FACE * sin(PI * pow(up, 0.45)) + Vector3.UP * late * (1.0 - smoothstep(0.0, 0.3, up))


func _item_sole() -> Vector3:
	return Vector3.FORWARD


func _lie() -> Basis:
	return super() * Basis(Vector3.BACK, PI)


func _item_turn(moment: float) -> Basis:
	var hung := _hung.slerp(Quaternion.IDENTITY, smoothstep(rip_at, rip_at + STRAIGHTEN, moment))
	return Basis(Vector3.UP, PI * (1.0 - smoothstep(cut_at - 0.3, cut_at, moment))) * _spin(moment) * Basis(hung)


func _spin(moment: float) -> Basis:
	var left := clampf((catch_at - moment) / (catch_at - rip_at), 0.0, 1.0)
	return Basis(Vector3.RIGHT, -TAU * 3.0 * left * left)


func _item_size(moment: float) -> float:
	return super(moment) * lerpf(BELT_SIZE, 1.0, smoothstep(rip_at, top_at, moment))


func _is_wide(moment: float) -> bool:
	return _wide_lens > 0.0 and moment >= WIDE_AT and moment < BACK_AT


func _boss_view(moment: float) -> Transform3D:
	if _is_wide(moment):
		return _wide
	var here := boss.global_position
	var out := way.rotated(Vector3.UP, _side)
	var k := smoothstep(0.0, WIDE_AT, moment)
	var eye := here + out * lerpf(4.1, 4.8, k) + Vector3.UP * lerpf(0.9, 0.7, k)
	var aim := here + Vector3.UP * lerpf(1.45, 1.05, smoothstep(ONE_KNEE_AT - 0.5, KNEES_AT + 0.4, moment))
	if not _flames.is_empty() and moment < WIDE_AT + CROSS:
		aim += Vector3.UP * LOOK_UP * smoothstep(FLARE_AT, WIDE_AT, moment)
	if moment > rip_at:
		aim = aim.lerp(item_place(moment), smoothstep(rip_at, rip_at + 0.45, moment) * 0.9)
	return Transform3D(Basis.IDENTITY, eye).looking_at(aim)


func _boss_lens(moment: float) -> float:
	if _is_wide(moment):
		return _wide_lens + ZOOM * (1.0 - smoothstep(WIDE_AT, BACK_AT, moment))
	return lerpf(46.0, 34.0, smoothstep(rip_at + 0.1, cut_at, moment))


func _end_pose() -> void:
	(boss as GozuBoss).look.put_out(0.0)
	if (boss as GozuBoss).torches != null:
		(boss as GozuBoss).torches.light_all()
	_belt.hide()
	boss.play_anim(FALL, 0.0)
	boss.anim_player.seek(SINKS[-1].y, true)
	boss.anim_player.pause()


func _let_go() -> void:
	if is_instance_valid(_worn):
		_worn._show()

extends Node

const Paper := preload("res://characters/enemies/enma/enma_paper.gd")
const Verdict := preload("res://characters/enemies/enma/enma_verdict.gd")
const Seal := preload("res://characters/enemies/enma/enma_seal.gd")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Needles := preload("res://characters/enemies/enma/enma_needles.gd")
const Lance := preload("res://characters/enemies/enma/enma_lance.gd")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const TURN_RATE := 200.0
const CLIPS := {&"taps": &"taps", &"scroll": &"throw", &"pound": &"pound", &"verdict": &"judge", &"spear": &"thrust", &"cage": &"whirl", &"roots": &"slam"}
const LENGTHS := {&"taps": 3.05, &"scroll": 3.1, &"pound": 2.8, &"verdict": 3.4, &"spear": 3.6, &"cage": 4.0, &"roots": 3.0}
const TURNS := {&"spear": [Vector2(0.0, 0.85), Vector2(1.62, 1.75)], &"roots": [Vector2(0.0, 0.25)], &"cage": [Vector2(0.0, 0.5)], &"verdict": [Vector2(0.0, 3.0)]}
const TAPS: Array[float] = [0.5, 1.0, 1.5]
const TAP_FUSE := 1.4
const TAP_RADIUS := 1.6
const SCROLL_AIM := 0.68
const SCROLL_OUT := 1.14
const SCROLL_HEAVY := 0.56
const SCROLL_WAITS := 1.42
const SCROLL_WAITING := 0.12
const SCROLL_JERK := 1.8
const SCROLL_EASES := 1.96
const SCROLL_CATCHES_UP := 1.2
const SCROLL_HIT := 2.0
const SCROLL_BURNS := 0.9
const SCROLL_REACHES := 1.3
const SCROLL_TURNS := Vector2(-48.0, 38.0)
const SCROLL_TURN_TIME := 0.42
const SCROLL_TURNS_BACK := 2.15
const DESK_SIZE := Rect2(-1.98, 1.19, 3.96, 1.06)
const OVER_DESK := 0.36
const POUNDS: Array[float] = [1.05, 1.9]
const POUND_REACH := Vector2(5.0, 8.6)
const VERDICTS: Array[Vector2] = [Vector2(0.35, 1.55), Vector2(1.4, 2.55)]
const VERDICT_WIDTH := 4.4
const SPEARS: Array[Vector2] = [Vector2(0.85, 1.5), Vector2(1.75, 2.4)]
const SPEAR := Vector2(1.9, 8.6)
const SPEAR_DOWN := Vector4(-0.16, -0.03, 0.24, 0.34)
const SPEAR_SIDE := 6.9
const REACHES := {&"cage": 6.0, &"spear": 8.0, &"roots": 10.0}
const CAGE_FROM := 1.35
const CAGE_UNTIL := 2.95
const CAGE_ROUND := 0.75
const CAGE_REACH := 6.3
const ROOTS := Vector2(1.7, 11.0)
const ROOT_TIMES: Array[float] = [1.3, 2.25]
const SLAM_AT := 1.08
const NEEDLES_OFF_STAMP := 1.25

var _strikes: Array[EnmaStrike] = []
var _cues: Array[Array] = []
var _elapsed := 0.0
var _paper: Paper

@onready var enma := get_parent() as EnmaBoss

func clip() -> StringName:
	return CLIPS[enma.move]

func length() -> float:
	return LENGTHS[enma.move]

func is_turning(elapsed: float) -> bool:
	for span: Vector2 in TURNS.get(enma.move, []):
		if elapsed >= span.x and elapsed < span.y:
			return true
	return false

func aims_at(point: Vector3) -> Vector3:
	if enma.move != &"spear":
		return point
	return enma.global_position + (point - enma.global_position).rotated(Vector3.UP, deg_to_rad(SPEAR_SIDE))

func begin() -> void:
	stop()
	_elapsed = 0.0
	enma.ghosts.call_up(enma.move)
	match enma.move:
		&"taps":
			for i in TAPS.size():
				_cue(TAPS[i], _tap.bind(TAPS[i] + TAP_FUSE, i == 1))
		&"scroll":
			_cue(SCROLL_AIM, _aim_scroll)
			_cue(SCROLL_OUT, _pace.bind(SCROLL_HEAVY))
			_cue(SCROLL_WAITS, _pace.bind(SCROLL_WAITING))
			_cue(SCROLL_JERK, _pace.bind(SCROLL_HEAVY))
			_cue(SCROLL_EASES, _pace.bind(SCROLL_CATCHES_UP))
			_cue(SCROLL_TURNS_BACK, enma.look.turn_body.bind(0.0, 0.6))
		&"pound":
			_add(CedarStrike.Kind.DISC, POUNDS[0], _here(), Vector2(POUND_REACH.x, 0.0), enma.pound_damage)
			_cue(POUNDS[0], _pound.bind(0.0, POUND_REACH.x))
			_cue(POUNDS[0] - 0.05, func() -> void: _add(CedarStrike.Kind.RING, POUNDS[1], _here(), POUND_REACH, enma.pound_damage))
			_cue(POUNDS[1], _pound.bind(POUND_REACH.x, POUND_REACH.y))
		&"verdict":
			for i in VERDICTS.size():
				_cue(VERDICTS[i].x, _call_verdict.bind(VERDICTS[i].y, i == 1))
		&"spear":
			enma.look.take_spear()
			for times in SPEARS:
				_cue(times.x, _aim_spear.bind(times.y))
				_cue(times.y - 0.08, enma.play_sound.bind(enma.spear_sound))
				_cue(times.y, _pierce)
		&"cage":
			enma.look.take_cage()
			_mark_cage()
		&"roots":
			_cue(0.25, _fan.bind(ROOT_TIMES[0], [-32.0, 0.0, 32.0] as Array[float]))
			_cue(SLAM_AT, enma.hit_ground.bind(3.0, 1.2))
			_cue(ROOT_TIMES[0] + 0.02, _fan.bind(ROOT_TIMES[1], [-16.0, 16.0] as Array[float]))

func update(elapsed: float) -> void:
	_elapsed = elapsed
	for cue in _cues.duplicate():
		if elapsed >= cue[0]:
			_cues.erase(cue)
			(cue[1] as Callable).call()
	for strike in _strikes:
		if strike.at >= 0.0 and elapsed >= strike.at:
			if _land(strike) or elapsed >= strike.until:
				strike.at = -1.0

func stop() -> void:
	for strike in _strikes:
		if is_instance_valid(strike.marker):
			strike.marker.queue_free()
		if strike.at >= 0.0 and is_instance_valid(strike.seal):
			strike.seal.queue_free()
	_strikes.clear()
	_cues.clear()
	enma.look.turn_body(0.0, 0.3)
	if is_instance_valid(_paper):
		_paper.burn_away(SCROLL_BURNS)
	enma.look.let_go()
	enma.ghosts.let_go()

func can_break_off() -> bool:
	if enma.move == &"cage" and _elapsed >= CAGE_FROM:
		return _elapsed >= CAGE_FROM + CAGE_ROUND
	return not _strikes.any(func(strike: EnmaStrike) -> bool: return strike.at >= 0.0 and strike.at - _elapsed < enma.LAST_MOMENT)

func threatens(point: Vector3, slack: float) -> bool:
	return _strikes.any(func(strike: EnmaStrike) -> bool: return strike.at >= 0.0 and strike.holds(point, slack))

func _cue(at: float, what: Callable) -> void:
	_cues.append([at, what])

func _here() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, enma.global_rotation.y), enma.global_position)

func _toward(point: Vector3, turn: float = 0.0) -> Transform3D:
	var way := point - enma.global_position
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z) + deg_to_rad(turn)), enma.global_position)

func _player_spot(leads: float) -> Vector3:
	var player := enma.get_player() as CharacterBody3D
	if player == null:
		return enma.global_position - enma.global_basis.z * 4.0
	var spot := player.global_position + player.velocity * Vector3(1.0, 0.0, 1.0) * leads
	var center := enma.arena_center()
	var off := ((spot - center) * Vector3(1.0, 0.0, 1.0)).limit_length(enma.reach_of_arena())
	return Vector3(center.x + off.x, enma.global_position.y, center.z + off.z)

func _add(kind: CedarStrike.Kind, at: float, place: Transform3D, size: Vector2, damage: float, grounded := true, unblockable := true, until := 0.0) -> EnmaStrike:
	var strike := EnmaStrike.new()
	strike.kind = kind
	strike.at = at
	strike.until = maxf(at, until)
	strike.place = place
	strike.size = size
	strike.damage = damage
	strike.on_ground = grounded
	strike.unblockable = unblockable
	strike.marker = Node3D.new()
	strike.marker.top_level = true
	add_child(strike.marker)
	strike.marker.global_transform = place
	var mark: DangerMarker = RingMarker.new() if kind == CedarStrike.Kind.RING else DangerMarker.new()
	strike.marker.add_child(mark)
	enma.keep_off_bodies(mark)
	var left := at - _elapsed
	var over := strike.until - _elapsed + 0.15
	match kind:
		CedarStrike.Kind.DISC:
			mark.show_circle(0.0, size.x, left, over, true, unblockable)
		CedarStrike.Kind.RING:
			mark.call(&"show_ring", size.x, size.y, left, over)
		_:
			mark.show_strip(size.x, 0.0, size.y, left, over, true, unblockable)
	_strikes.append(strike)
	return strike

func _land(strike: EnmaStrike) -> bool:
	var player := enma.get_player() as Player
	if player == null or not player.is_alive() or enma.player_calms_enemies() or (strike.on_ground and not player.is_on_floor()):
		return false
	if absf(player.global_position.y - strike.place.origin.y) > 3.0 or not strike.holds(player.global_position):
		return false
	if strike.with_cage and not enma.look.cage_meets(player.global_position):
		return false
	if player.hurtbox.take_hit(strike.damage, enma.global_position, strike.unblockable):
		enma._on_hit_parried(player.hurtbox)
	return true

func _tap(at: float, leads: bool) -> void:
	enma.stamp_desk(0.6)
	var spot := Transform3D(Basis(Vector3.UP, enma.global_rotation.y), _player_spot(TAP_FUSE * 0.4 if leads else 0.0))
	var strike := _add(CedarStrike.Kind.DISC, at, spot, Vector2(TAP_RADIUS, 0.0), enma.tap_damage, false)
	strike.seal = Seal.press(enma.get_parent(), spot, TAP_RADIUS * 1.5, TAP_FUSE, 2.4)
	_cue(at, _erupt.bind(spot.origin))

func _erupt(spot: Vector3) -> void:
	var spots: Array[Vector3] = []
	for i in 9:
		spots.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 9.0) * TAP_RADIUS * sqrt((i % 3 + 0.4) / 3.0))
	Flames.spawn(enma.get_parent(), spot, spots, Vector2(1.5, 2.6), 0.3, 2.2).set(&"rise", 0.08)
	GroundBurst.spawn(enma.get_parent(), spot, 1.0, 0.0, 0.7)
	enma.play_sound_at(enma.erupt_sound, spot)

func scroll_turn(point: Vector3) -> float:
	var way := (point - enma.global_position) * Vector3(1.0, 0.0, 1.0)
	return (-enma.global_basis.z).signed_angle_to(way, Vector3.UP) - asin(minf(SCROLL_REACHES / maxf(way.length(), 0.01), 1.0))

func can_throw_at(point: Vector3) -> bool:
	var turn := rad_to_deg(scroll_turn(point))
	return turn >= SCROLL_TURNS.x and turn <= SCROLL_TURNS.y

func _aim_scroll() -> void:
	var turn := clampf(scroll_turn(_player_spot(0.0)), deg_to_rad(SCROLL_TURNS.x), deg_to_rad(SCROLL_TURNS.y))
	enma.look.turn_body(turn, SCROLL_TURN_TIME)
	var place := Transform3D(Basis(Vector3.UP, enma.global_rotation.y + turn), enma.global_position)
	place.origin -= place.basis.x * SCROLL_REACHES
	var reach := _room(place)
	var desk := _past_desk(place)
	var edge := Paper.falls_past(place, desk, _player_spot(0.0))
	var starts := edge + Paper.PAST_EDGE
	var strike := _add(CedarStrike.Kind.STRIP, SCROLL_HIT, place.translated_local(Vector3.FORWARD * starts), Vector2(Paper.WIDE, reach - starts), enma.scroll_damage, false)
	_cue(SCROLL_OUT, _throw_scroll.bind(place, reach, desk, edge, strike.marker.get_child(0)))

func _past_desk(place: Transform3D) -> float:
	var desk := place.affine_inverse() * enma.desk.global_transform
	var most := 0.0
	for i in 21:
		for k in 7:
			var spot := desk * Vector3(DESK_SIZE.position.x + DESK_SIZE.size.x * i / 20.0, 0.0, DESK_SIZE.position.y + DESK_SIZE.size.y * k / 6.0)
			if absf(spot.x) < Paper.WIDE / 2.0 + 0.1:
				most = maxf(most, -spot.z)
	return most

func _throw_scroll(place: Transform3D, reach: float, desk: float, edge: float, mark: DangerMarker) -> void:
	enma.play_sound(enma.paper_sound)
	_paper = Paper.roll_out(enma.get_parent(), place, reach, Vector2(edge, enma.desk_height() + OVER_DESK), enma.look.scroll_mesh(), enma.look.things, enma.look.scroll_place())
	_paper.mark = mark
	_paper.desk_at = desk
	_paper.mark_from = edge + Paper.PAST_EDGE
	enma.look.pay_out_scroll()
	_paper.lets_go.connect(enma.look.wind_scroll_up)
	_cue(SCROLL_JERK, _paper.jerk)
	_paper.lands.connect(_scroll_lands)
	var spots: Array[Vector3] = []
	for i in 26:
		spots.append(place.basis * Vector3(randf_range(-0.7, 0.7), 0.0, -edge - 0.8 - (reach - edge - 1.1) * (i + randf()) / 26.0))
	_cue(SCROLL_HIT, func() -> void:
		_paper.burn_away(SCROLL_BURNS)
		enma.play_sound(enma.fire_sound)
		if not Paper.ScrollFire.Sim.can_run():
			Flames.spawn(enma.get_parent(), place.origin, spots, Vector2(0.8, 1.7), 0.45).set(&"rise", 0.1))

func _pace(speed: float) -> void:
	if enma.anim_player.current_animation == clip():
		enma.anim_player.play(clip(), -1.0, speed)

func _scroll_lands(spot: Vector3) -> void:
	enma.play_sound_at(enma.lay_sound, spot)
	enma.kick(1.2)
	GroundBurst.spawn(enma.get_parent(), spot, 1.1, 0.0, 0.08 if _paper.hides_hero() else 0.7).to_stone(enma.ASH, enma.ROCK)

func _room(place: Transform3D) -> float:
	var center := enma.arena_center()
	var reach := 4.0
	while reach < 20.0 and ((place * Vector3(0.0, 0.0, -reach - 0.5) - center) * Vector3(1.0, 0.0, 1.0)).length() < enma.reach_of_arena() + 0.4:
		reach += 0.5
	return reach

func _pound(inner: float, outer: float) -> void:
	enma.stamp_desk(2.0)
	enma.kick(3.0)
	GroundBurst.spawn(enma.get_parent(), enma.global_position, outer * 0.85, maxf(inner, outer * 0.45), 1.4).to_stone(enma.ASH, enma.ROCK)

func _call_verdict(at: float, leads: bool) -> void:
	var left := at - _elapsed
	var spot := _player_spot(left * 0.6 if leads else 0.0)
	var away := (spot - enma.global_position) * Vector3(1.0, 0.0, 1.0)
	var clear := VERDICT_WIDTH / 2.0 + 1.5
	if away.length() < clear:
		spot = enma.global_position + (away.normalized() if away.length() > 0.1 else -enma.global_basis.z) * clear
	var place := Transform3D(_toward(spot).basis, spot)
	var strike := _add(CedarStrike.Kind.STRIP, at, place * Transform3D(Basis(), Vector3(0.0, 0.0, VERDICT_WIDTH / 2.0)), Vector2.ONE * VERDICT_WIDTH, enma.verdict_damage, false)
	strike.marker.reset_physics_interpolation()
	enma.look.big.append(Verdict.spawn(enma.get_parent(), enma.look.stamp_mesh(), place, left, Verdict.HOVER_OVER_FIRST if leads else Verdict.HOVER))
	_cue(at, _verdict_lands.bind(place))

func _verdict_lands(place: Transform3D) -> void:
	enma.play_sound_at(enma.verdict_sound, place.origin)
	enma.kick(5.0)
	Seal.press(enma.get_parent(), place, VERDICT_WIDTH * 0.92, 0.35, 4.0)
	GroundBurst.spawn(enma.get_parent(), place.origin, 2.6, 1.6, 2.2).to_stone(enma.ASH, enma.ROCK)

func spear_strikes() -> float:
	var most := 0.0
	for times in SPEARS:
		var since := _elapsed - times.y
		most = maxf(most, smoothstep(SPEAR_DOWN.x, SPEAR_DOWN.y, since) * (1.0 - smoothstep(SPEAR_DOWN.z, SPEAR_DOWN.w, since)))
	return most

func _aim_spear(at: float) -> void:
	_add(CedarStrike.Kind.STRIP, at, _here().rotated_local(Vector3.UP, -deg_to_rad(SPEAR_SIDE)), SPEAR, enma.spear_damage, false, false)

func _pierce() -> void:
	Lance.strike(enma.get_parent(), enma.look.spear_grip(), enma.look.spear_tip(enma.global_position.y))
	enma.play_strike()
	enma.kick(2.5)

func _mark_cage() -> void:
	_add(CedarStrike.Kind.DISC, CAGE_FROM, _here(), Vector2(CAGE_REACH, 0.0), enma.cage_damage, false, true, CAGE_UNTIL).with_cage = true
	_cue(CAGE_FROM, enma.play_sound.bind(enma.sweep_sound))
	_cue(CAGE_FROM + 0.75, enma.play_sound.bind(enma.sweep_sound))

func _fan(at: float, turns: Array[float]) -> void:
	for turn in turns:
		var place := Transform3D(Basis(Vector3.UP, enma.global_rotation.y + deg_to_rad(turn)), enma.global_position)
		_add(CedarStrike.Kind.STRIP, at, place, ROOTS, enma.root_damage)
		_cue(at - 0.1, _grow.bind(place))

func _grow(place: Transform3D) -> void:
	var spots: Array[Vector3] = []
	var stamp := enma.look.weapon_place().origin
	for i in 14:
		var spot := place * Vector3(randf_range(0.22, 0.42) * (1.0 if i % 2 == 0 else -1.0), 0.0, -2.5 - 0.62 * i)
		if ((spot - enma.arena_center()) * Vector3(1.0, 0.0, 1.0)).length() < 13.0 and ((spot - stamp) * Vector3(1.0, 0.0, 1.0)).length() > NEEDLES_OFF_STAMP:
			spots.append(spot)
	if spots.is_empty():
		return
	Needles.grow(enma.get_parent(), spots, place.origin)
	enma.play_sound(RootBurst.SOUND)

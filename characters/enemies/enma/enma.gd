## Enma, King of Jigoku: the final boss, fought on the summit arena.
## Sits at his desk and writes, untouchable, until the player talks to him. His speech starts the
## mission story_mission, whose Defeat step wakes him and starts the fight, in three phases:
## he judges from his seat, his stamp and register striking all over the arena;
## at phase_two_health he stands up and takes his desk apart, flops, stomps, leaps, and lets a
## giant stamp fall from the sky; at phase_three_health the arena burns and he fights with the
## spear, the cage and the roots of the bosses already beaten.
## After a flop or a leap he is stunned for a moment, open to hits.
## Heals regen_amount every regen_interval seconds he goes without being hurt.
## While he sits, the desk and the back of his seat are solid as part of his own body, so locking
## on to him still works over the desk.
## Without a desk he starts on his feet, in the second phase.
class_name EnmaBoss
extends ArenaBoss

const ASH := Color(1.0, 0.86, 0.9)
const ROCK := Color(0.42, 0.35, 0.37)
const Death := preload("res://characters/enemies/enma/enma_death.gd")
const BELLY_CLIP := &"belly_flop"
const BODY_LAYER := 2
const BELLY_SOUND := preload("res://assets/sfx/enemies/akaname_giant/slam_1.wav")
const LastBlow := preload("res://characters/enemies/boss/last_blow.gd")
const Look := preload("res://characters/enemies/enma/enma_look.gd")
const Moves := preload("res://characters/enemies/enma/enma_moves.gd")
const Ghosts := preload("res://characters/enemies/enma/enma_ghosts.gd")
const Burning := preload("res://characters/enemies/enma/enma_burning.gd")
const Seal := preload("res://characters/enemies/enma/enma_seal.gd")
const Wood := preload("res://characters/enemies/enma/enma_wood.gd")
const SEAT_CLIPS := {&"idle": &"sit", &"walk": &"sit", &"run": &"sit", &"stun": &"sit"}
const SEAT_BODY := Vector3(3.6, 4.6, 4.8)
const SEAT_AHEAD := 0.0
const SEAT_NEAR := 5.0
const SEAT_FRONT := 50.0
const BORROWED: Array[StringName] = [&"cage", &"spear", &"roots"]
const FAR_FROM := 6.4
const FAR_WAIT := 0.9
const REPEAT_AFTER := 1.6
const MOVE_ANGLE := 40.0
const DESK_HEIGHT := 1.84
const FLOP_FROM := 0.8
const RISES_FROM_LEAP := 0.5
const HURRY := 2.5
const SEAT_FALL := 0.5
const ENTRANCE := 7.2
const LAY_AT := 3.95
const TAKE_AT := 4.45
const HUSH_AT := 5.2
const SWINGS_AT := 5.56
const STAMP_AT := 5.72
const NAME_AT := Vector2(0.26, 1.6)
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const LYING_BODY := Rect2(-1.4, -1.45, 2.8, 6.3)
const LYING_ARMS := Rect2(-2.6, 2.6, 5.2, 1.5)
const LYING_HIGH := Vector2(2.4, 1.4)
const LIES_DOWN := Vector2(1.2, 1.35)
const GETS_UP := Vector2(3.2, 4.1)
const STANDS_AGAIN := 3.9
const UP_AT := 3.7
const SAGS_AT := 1.7
const PLAYER_RADIUS := 0.3
const TOUCH := 0.05
const SMALL_STEP := 0.3
const LOCK_NEAR := Vector2(2.0, 1.4)
const LOCK_FAR := Vector2(11.0, 2.6)
const LOCK_SEATED := 2.6
const SHOVE_SPEED := 9.0

@export_group("Talk")
@export var speaker_name: String = "Enma"
## Mission his speech starts. He fights while its step to defeat him is current
@export var story_mission: StringName = &"jigoku_no_shima"
## His speech, one page each. Fit each page in the dialogue box
@export_multiline var speech: Array[String] = []
## Button under each page of speech. Pages past the end of this list get "..."
@export var speech_replies: Array[String] = []

@export_group("Leap")
## Jump that lands beside the player. hit_start and hit_end are the landing's hit window
## (touchdown), and the area is the landing hit around his feet
@export var leap_attack: BossAttack
## Seconds into the leap clip when his feet leave the ground
@export var leap_takeoff: float = 1.1
## Seconds after landing before he attacks or chases
@export var leap_recovery: float = 0.2
@export var leap_cooldown: float = 7.0
## Closest and farthest the player can be for him to leap
@export var leap_min_range: float = 7.0
@export var leap_max_range: float = 24.0
## Metres to the side of the player he lands, so he comes down beside them, not on top
@export var leap_side_offset: float = 3.5
## Farthest from the arena's centre he lands, so he never jumps into the lava
@export var leap_max_from_center: float = 10.0

@export_group("Phases")
@export var phase_two_health: float = 310.0
@export var phase_three_health: float = 157.0
@export var third_attacks: Array[BossAttack] = []
## Seconds he rests after a seated move, after one in the second phase and in the third
@export var move_rests: Vector3 = Vector3(1.0, 0.7, 0.5)
@export var tap_damage: float = 22.0
@export var scroll_damage: float = 35.0
@export var pound_damage: float = 35.0
@export var verdict_damage: float = 45.0
@export var spear_damage: float = 35.0
@export var cage_damage: float = 40.0
@export var root_damage: float = 30.0
@export var burn_damage: float = 6.0

@export_group("Court")
@export var desk: Node3D
@export var seat: Node3D

@export_group("Sound")
@export var brush_sound: AudioStream
@export var lay_sound: AudioStream
@export var stamp_sound: AudioStream
@export var name_rise_sound: AudioStream
@export var name_sound: AudioStream
@export var paper_sound: AudioStream
@export var erupt_sound: AudioStream
@export var fire_sound: AudioStream
@export var rise_sound: AudioStream
@export var crash_sound: AudioStream
@export var verdict_sound: AudioStream
@export var ghost_sound: AudioStream
@export var spear_sound: AudioStream
@export var sweep_sound: AudioStream

@export_group("Regeneration")
## Health he gets back every regen_interval seconds without being hurt
@export var regen_amount: float = 2.0
@export var regen_interval: float = 15.0

@onready var _belly: CollisionShape3D = $Belly
@onready var _desk_shape: CollisionShape3D = $Desk
@onready var _seat_back: CollisionShape3D = $SeatBack

var phase: int = 1
var move: StringName = &""
var look: Look
var moves: Moves
var ghosts: Ghosts
var burning: Burning
var _met := true
var _in_scene := false
var _talking := false
var _second_attacks: Array[BossAttack] = []
var _last_move: StringName = &""
var _hunting_for := 0.0
var _rest := 0.0
var _since_move := 0
var _far_for := 0.0
var _hurt_shape: Shape3D
var _lying_shape := BoxShape3D.new()
var _arms_shape := CollisionShape3D.new()
var _lay := 0.0
var _down := false
var _seat_shape: BoxShape3D
var _seat_tween: Tween
var _leap_wait: float = 0.0
var _kept_out: PhysicsBody3D
var _regen_wait: float = 0.0
var _talk_player: Player
var _talk_page: int = 0

func _ready() -> void:
	super._ready()
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D"):
		mesh.layers = BODY_LAYER
	keep_off_bodies(marker)
	for attack in third_attacks:
		if not has_anim(attack.anim):
			push_error("%s: no animation %s for its attacks" % [name, attack.anim])
	_second_attacks = attacks
	_hurt_shape = hurtbox_shape.shape
	var arms := BoxShape3D.new()
	arms.size = Vector3(LYING_ARMS.size.x, LYING_HIGH.y, LYING_ARMS.size.y)
	_arms_shape.shape = arms
	_arms_shape.position = Vector3(0.0, LYING_HIGH.y / 2.0, -LYING_ARMS.get_center().y)
	_arms_shape.disabled = true
	hurtbox.add_child(_arms_shape)
	_seat_shape = BoxShape3D.new()
	_seat_shape.size = SEAT_BODY
	look = Look.new()
	add_child(look)
	ghosts = Ghosts.new()
	add_child(ghosts)
	moves = Moves.new()
	add_child(moves)
	state_machine.state_changed.connect(_on_state_changed)
	_met = desk == null
	_desk_shape.disabled = desk == null
	_seat_back.disabled = seat == null
	look.set_desk(desk)
	enter_phase(_first_phase())
	if not _met:
		look.write_with_brush()
		play_anim(&"idle", 0.0)
	if leap_attack != null and not has_anim(leap_attack.anim):
		push_error("%s: no animation %s for its leap" % [name, leap_attack.anim])
	_free_player_from_desk.call_deferred()

func _free_player_from_desk() -> void:
	var player := get_player()
	if desk == null or player == null or is_queued_for_deletion():
		return
	var at := to_local(player.global_position)
	var out := _way_off(Vector2(at.x, at.z), Rect2(-SEAT_BODY.x / 2.0, -SEAT_BODY.z / 2.0, SEAT_BODY.x, SEAT_BODY.z))
	if out != Vector2.ZERO:
		player.global_position = to_global(at + Vector3(out.x, 0.0, out.y))

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	keep_player_out(delta)
	_lay_hurtbox(_lying())
	anim_player.speed_scale = HURRY if is_alive() and wants_shift() and _lying() > 0.9 else 1.0
	# Player attacks pass through him until he wakes up
	var awake := is_awake()
	if hurtbox.monitorable != awake:
		hurtbox.monitorable = awake
	if not awake:
		return
	if not _met:
		_choose_shot()
		if is_introduced() and state_machine.current_state.name not in [&"Idle", &"Alert"]:
			look.clear_ink()
			_meet()
			play_anim(&"idle", 0.3)
	_leap_wait = maxf(_leap_wait - delta, 0.0)
	_rest = maxf(_rest - delta, 0.0)
	_hunting_for = _hunting_for + delta if state_machine.current_state.name == &"Chase" else 0.0
	_update_regen(delta)

## Slides the player out from under his body, where he lies or has just landed
func keep_player_out(delta: float) -> void:
	var player := get_player() as PhysicsBody3D
	if player == null or not is_alive() or is_flying():
		_let_player_near()
		return
	var lying := _lying()
	var out := _way_off_him(player.global_position, lying)
	var inside := out.length()
	if inside < TOUCH or absf(player.global_position.y - global_position.y) > (_belly.shape as CylinderShape3D).height:
		_let_player_near()
		return
	if _kept_out == null:
		_kept_out = player
		add_collision_exception_with(player)
	var hit := player.move_and_collide(out.normalized() * (inside if inside < SMALL_STEP else minf(inside, SHOVE_SPEED * delta)))
	if hit != null:
		player.move_and_collide(hit.get_remainder().slide(hit.get_normal()))

func _way_off_him(point: Vector3, lying: float) -> Vector3:
	if lying <= 0.0:
		var off := (point - to_global(Vector3(0.0, 0.0, _belly.position.z))) * Vector3(1.0, 0.0, 1.0)
		var inside := (_belly.shape as CylinderShape3D).radius + PLAYER_RADIUS - off.length()
		return (off.normalized() if off.length() > TOUCH else -global_basis.z) * maxf(inside, 0.0)
	var local := to_local(point)
	var at := Vector2(local.x, -local.z)
	var out := _way_off(at, _lying_body(lying))
	if lying > 0.5:
		out += _way_off(at + out, LYING_ARMS)
	return global_basis * Vector3(out.x, 0.0, -out.y)

func _way_off(at: Vector2, area: Rect2) -> Vector2:
	var grown := area.grow(PLAYER_RADIUS)
	if not grown.has_point(at):
		return Vector2.ZERO
	var ways: Array[Vector2] = [Vector2(grown.end.x - at.x, 0.0), Vector2(grown.position.x - at.x, 0.0), Vector2(0.0, grown.end.y - at.y), Vector2(0.0, grown.position.y - at.y)]
	ways.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	return ways[0]

func _lying_body(lying: float) -> Rect2:
	var body := LYING_BODY
	body.end.y = lerpf(-body.position.y, LYING_BODY.end.y, lying)
	return body

func _lay_hurtbox(lying: float) -> void:
	if lying == _lay:
		return
	_lay = lying
	_arms_shape.set_deferred(&"disabled", lying < 0.5)
	if lying <= 0.0:
		hurtbox_shape.set_deferred(&"shape", _seat_shape if is_seated() else _hurt_shape)
		hurtbox_shape.position = _hurt_at()
		return
	var body := _lying_body(lying)
	var high := lerpf(SEAT_BODY.y, LYING_HIGH.x, lying)
	_lying_shape.size = Vector3(body.size.x, high, body.size.y)
	hurtbox_shape.set_deferred(&"shape", _lying_shape)
	hurtbox_shape.position = Vector3(0.0, high / 2.0, -body.get_center().y)

func _hurt_at() -> Vector3:
	return Vector3(0.0, SEAT_BODY.y / 2.0, -SEAT_AHEAD) if is_seated() else _hurt_rest

func keep_off_bodies(of: Node) -> void:
	for decal: Decal in of.find_children("*", "Decal", true, false):
		decal.cull_mask &= ~BODY_LAYER

func is_met() -> bool:
	return _met

func is_talking() -> bool:
	return _talking

func is_seated() -> bool:
	return phase == 1 and desk != null and is_alive()

func _first_phase() -> int:
	return 1 if desk != null else 2

func desk_height() -> float:
	return DESK_HEIGHT

func stamp_rest() -> Transform3D:
	var skeleton: Skeleton3D = $Model.find_child("Skeleton3D", true, false)
	anim_player.play(&"entrance")
	anim_player.seek(TAKE_AT, true)
	var stamp: Node3D = $Model.find_child("stamp", true, false)
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"weapon")) * stamp.transform

func play_anim(anim: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	if is_seated() and not _in_scene:
		if not _met:
			super.play_anim(&"talk" if _talking else &"write", blend)
			return
		if SEAT_CLIPS.has(anim):
			super.play_anim(SEAT_CLIPS[anim], maxf(blend, 0.25))
			return
	if anim == death_anim and _down:
		return
	if anim == &"stun" and anim_player.current_animation == &"leap" and is_alive():
		blend = RISES_FROM_LEAP
	super.play_anim(anim, blend, speed)

func is_down() -> bool:
	return _down

func seconds_to_stand() -> float:
	return maxf(STANDS_AGAIN - anim_player.current_animation_position, 0.0) / anim_player.get_playing_speed() if _down and _lying() > 0.0 else 0.0

func start_dying(blend := 0.0) -> void:
	if _down:
		_down = false
		super.play_anim(death_anim, blend)

func face_toward(point: Vector3) -> void:
	if not is_seated():
		super.face_toward(point)

func enter_phase(number: int) -> void:
	phase = number
	attacks = third_attacks if phase == 3 and not third_attacks.is_empty() else _second_attacks
	hurtbox_shape.set_deferred(&"shape", _seat_shape if is_seated() else _hurt_shape)
	hurtbox_shape.position = _hurt_at()
	_lay = 0.0
	_last_attack = null
	_last_move = &""
	_since_move = 0
	_far_for = 0.0
	_rest = 0.0

func wants_shift() -> bool:
	return (phase == 1 and stats.current_health <= phase_two_health) or (phase == 2 and stats.current_health <= phase_three_health)

func can_move() -> bool:
	return _rest <= 0.0

func rest_after_move() -> void:
	_rest = move_rests[phase - 1]

func choose_seat_move() -> void:
	var choices: Array[StringName] = [&"taps"]
	if _player_angle() <= SEAT_FRONT and distance_to_player() > 3.2 and moves.can_throw_at(get_player().global_position):
		choices.append(&"scroll")
	if distance_to_player() <= SEAT_NEAR + 0.6:
		choices.append(&"pound")
	_take(choices)

func wants_move(delta: float) -> bool:
	_far_for = _far_for + delta if distance_to_player() >= FAR_FROM else 0.0
	if not can_move() or (_since_move < 4 - phase and _far_for < FAR_WAIT):
		return false
	return phase == 2 or (_player_angle() <= MOVE_ANGLE and not _borrowed_moves().is_empty())

func choose_move() -> void:
	if phase == 2:
		_take([&"verdict"])
		return
	_take(_borrowed_moves())

func _borrowed_moves() -> Array[StringName]:
	var away := distance_to_player()
	return BORROWED.filter(func(id: StringName) -> bool: return away <= Moves.REACHES[id])

func _take(choices: Array[StringName]) -> void:
	if choices.size() > 1:
		choices.erase(_last_move)
	move = choices.pick_random()
	_last_move = move
	_since_move = 0
	_far_for = 0.0

func available_attacks() -> Array[BossAttack]:
	var ready := super.available_attacks()
	return ready if _hunting_for >= REPEAT_AFTER else ready.filter(func(attack: BossAttack) -> bool: return attack != _last_attack)

func _on_state_changed(from: State, _to: State) -> void:
	if from.name in [&"Attack", &"Leap"]:
		_since_move += 1

func is_resting() -> bool:
	return state_machine.current_state.name == &"Stunned" or _lying() > 0.0

func threatens(point: Vector3, slack: float) -> bool:
	return moves.threatens(point, slack) or (is_instance_valid(burning) and burning.holds(point, slack, true))

func reach_of_arena() -> float:
	return Burning.EDGE - 0.5 if phase == 3 else 12.0

func stamp_desk(dust: float) -> void:
	play_sound(stamp_sound)
	if desk != null:
		GroundBurst.spawn(get_parent(), desk.global_transform * Vector3(0.0, DESK_HEIGHT + 0.05, 1.5), 0.4, 0.0, dust * 0.5)

func hit_ground(ahead: float, dust: float) -> void:
	play_strike()
	kick(3.0)
	GroundBurst.spawn(get_parent(), global_position - global_basis.z * ahead, 1.6, 0.0, dust).to_stone(ASH, ROCK)

func kick(degrees: float) -> void:
	var player := get_player() as Player
	if player != null and horizontal_distance_to(player.global_position) < 14.0:
		player._kick_camera(Vector3.DOWN, degrees)

func play_sound_at(sound: AudioStream, at: Vector3) -> void:
	if sound != null:
		Spot.play_at(get_parent(), sound, at + Vector3.UP)

func burst_arm(part: String) -> void:
	play_sound(crash_sound)
	kick(2.0)
	if seat != null:
		var out := (seat.global_basis.x * (-1.0 if part.ends_with("_l") else 1.0) + Vector3.UP * 0.4) * 1.8
		seat.break_part(part, out)
		GroundBurst.spawn(get_parent(), seat.global_position + out * 0.8, 0.5, 0.0, 0.8)

func push_seat_back() -> void:
	play_sound(rise_sound)
	if seat == null:
		return
	_seat_tween = create_tween()
	_seat_tween.tween_method(seat.lean, 0.0, -0.8, SEAT_FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_seat_tween.tween_callback(_break_seat)

func _break_seat() -> void:
	_seat_back.set_deferred(&"disabled", true)
	play_sound(crash_sound)
	seat.shatter(global_basis.z * 2.5, 2.0)

func break_desk() -> void:
	_desk_shape.set_deferred(&"disabled", true)
	play_strike()
	play_sound(crash_sound)
	kick(5.0)
	if desk != null:
		look.hide_desk_things(true)
		desk.shatter(-global_basis.z * 7.0 + Vector3.UP * 1.2, 2.4)
	GroundBurst.spawn(get_parent(), global_position - global_basis.z * 1.8, 2.4, 0.0, 2.2)

func warn_of_fire(seconds: float) -> void:
	burning = Burning.spawn(self, arena_center() * Vector3(1.0, 0.0, 1.0) + Vector3.UP * global_position.y, seconds, burn_damage)

func drive_stamp() -> void:
	look.burn(true)
	play_sound(fire_sound)
	play_sound(crash_sound)
	kick(6.0)
	GroundBurst.spawn(get_parent(), global_position - global_basis.z * 2.2, 2.6, 0.0, 2.2)

func is_flying() -> bool:
	var state := state_machine.current_state
	return state != null and state.name == &"Leap" and not bool(state.get(&"_landed"))

func _let_player_near() -> void:
	if _kept_out != null and is_instance_valid(_kept_out):
		remove_collision_exception_with(_kept_out)
	_kept_out = null

func may_break_off(elapsed: float) -> bool:
	if anim_player.current_animation != BELLY_CLIP:
		return super(elapsed)
	var at := anim_player.current_animation_position
	return at < FLOP_FROM or at >= UP_AT

func _lying() -> float:
	if anim_player.current_animation != BELLY_CLIP:
		return 0.0
	var at := anim_player.current_animation_position
	return smoothstep(LIES_DOWN.x, LIES_DOWN.y, at) * (1.0 - smoothstep(GETS_UP.x, GETS_UP.y, at))

## Fighting only while the story mission says to defeat him
func is_awake() -> bool:
	if not is_alive():
		return false
	var step := Missions.current_step(story_mission)
	return step != null and step.kind == MissionStep.Kind.DEFEAT and step.target == enemy_id

func is_fighting() -> bool:
	return is_awake()

func can_notice_target() -> bool:
	return is_awake() and super.can_notice_target()

func can_be_locked_on() -> bool:
	return is_awake()

func get_lock_on_point() -> Vector3:
	var player := get_player()
	var near := horizontal_distance_to(player.global_position) if player != null else LOCK_FAR.x
	var up := remap(clampf(near, LOCK_NEAR.x, LOCK_FAR.x), LOCK_NEAR.x, LOCK_FAR.x, LOCK_NEAR.y, LOCK_FAR.y)
	if is_seated():
		up = maxf(up, LOCK_SEATED)
	return global_position + Vector3.UP * up

## Talkable on his throne until his speech has started the fight
func is_interactable() -> bool:
	return is_alive() and not is_awake() and _talk_player == null and not Missions.is_done(story_mission)

func start_dialogue(player: Player) -> void:
	if not is_interactable() or Dialogue.active or speech.is_empty():
		return
	_talk_player = player
	_talk_page = 0
	player.enter_dialogue()
	_talking = true
	play_anim(&"talk", 0.45)
	_show_talk_page()

func _show_talk_page() -> void:
	var reply := speech_replies[_talk_page] if _talk_page < speech_replies.size() else "..."
	var options: Array[String] = [reply]
	Dialogue.choice_made.connect(_on_talk_choice, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(speech[_talk_page], options, speaker_name)

func _on_talk_choice(_index: int) -> void:
	_talk_page += 1
	if _talk_page < speech.size():
		_show_talk_page()
		return
	var player := _talk_player
	_talk_player = null
	player.exit_dialogue()
	# The mission's Defeat step wakes him, and he goes straight for the player
	Missions.talked_to(enemy_id)
	Missions.start(story_mission)
	_target = player
	state_machine.change_state(&"Alert")

func _update_regen(delta: float) -> void:
	if not is_alive():
		return
	_regen_wait += delta
	if _regen_wait >= regen_interval:
		_regen_wait -= regen_interval
		stats.heal(regen_amount)

func _on_struck(damage: float) -> void:
	super._on_struck(damage)
	_regen_wait = 0.0

func _on_died() -> void:
	_met = true
	_down = _lying() > 0.3 or is_flying()
	_clear_fight()
	look.reset(true)
	if phase == 1 and desk != null:
		break_desk()
		_break_seat()
	Death.play(self)
	if get_player() is Player:
		LastBlow.new().begin(self, false)
	super._on_died()

func reset_fight() -> void:
	super.reset_fight()
	if not is_alive():
		return
	_leap_wait = 0.0
	_regen_wait = 0.0
	_clear_fight()
	_met = desk == null
	_talking = false
	look.reset(_met)
	if not _met:
		look.write_with_brush()
	hurtbox.ignores_hits = false
	if desk != null:
		desk.mend()
		_desk_shape.set_deferred(&"disabled", false)
	if seat != null:
		seat.mend()
		_seat_back.set_deferred(&"disabled", false)
	_free_player_from_desk.call_deferred()
	enter_phase(_first_phase())
	play_anim(&"idle")

func _clear_fight() -> void:
	moves.stop()
	if _seat_tween != null:
		_seat_tween.kill()
	if is_instance_valid(burning):
		burning.put_out()
	burning = null

func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(burning):
		burning.queue_free()

func gap_closer() -> StringName:
	return &"Leap"

func wants_charge(distance: float) -> bool:
	if leap_attack == null or _leap_wait > 0.0:
		return false
	if stats.current_health > leap_attack.unlock_health:
		return false
	return distance >= leap_min_range and distance <= leap_max_range

func start_leap_cooldown() -> void:
	_leap_wait = leap_cooldown * (enrage_rest_scale if is_enraged() else 1.0)

## Seconds into the leap, at its pace, when he takes off
func leap_takeoff_time() -> float:
	return leap_takeoff / current_pace

## Where to land: beside the player, on whichever side keeps him well inside the arena
func leap_target() -> Vector3:
	var player := get_player()
	if player == null:
		return global_position
	var across := player.global_position - global_position
	across.y = 0.0
	var side := Vector3(-across.z, 0.0, across.x).normalized() * leap_side_offset
	if randf() < 0.5:
		side = -side
	var center := arena_center()
	var best := _inside_arena(player.global_position + side, center)
	var other := _inside_arena(player.global_position - side, center)
	if best.distance_to(player.global_position + side) > other.distance_to(player.global_position - side):
		best = other
	best.y = global_position.y
	return best

## Middle of the arena's floor, or his own spot without an arena
func arena_center() -> Vector3:
	if arena == null:
		return global_position
	for child in arena.get_children():
		if child is CollisionShape3D:
			return (child as CollisionShape3D).global_position
	return arena.global_position

func _inside_arena(spot: Vector3, center: Vector3) -> Vector3:
	var off := spot - center
	off.y = 0.0
	off = off.limit_length(minf(leap_max_from_center, reach_of_arena() - 1.5))
	return Vector3(center.x + off.x, spot.y, center.z + off.z)

## Dust and earth thrown up where a flop, stomp or landing hits the ground
func on_strike(attack: BossAttack) -> void:
	if attack.area == BossAttack.Area.HALF:
		return
	var ahead := attack.center_ahead if attack.area == BossAttack.Area.CIRCLE else attack.near_edge + attack.length / 2.0
	var size := attack.radius if attack.area == BossAttack.Area.CIRCLE else attack.width / 2.0
	var at := global_position - global_basis.z.rotated(Vector3.UP, deg_to_rad(attack.beside)) * ahead
	GroundBurst.spawn(get_parent(), at, size, size * 0.5 if attack.area == BossAttack.Area.CIRCLE else 0.0, 2.0).to_stone(ASH, ROCK)
	if attack.anim == BELLY_CLIP:
		_belly_lands()

func _belly_lands() -> void:
	play_sound(BELLY_SOUND)
	kick(6.5)
	var belly := global_position - global_basis.z * 1.6
	GroundBurst.spawn(get_parent(), belly, 4.0, 3.1, 1.1).to_stone(ASH, ROCK)
	create_tween().tween_callback(_belly_sags).set_delay((SAGS_AT - current_attack.hit_start) / current_pace)

func _belly_sags() -> void:
	if not is_alive() or _lying() < 0.9:
		return
	play_strike()
	kick(2.5)
	GroundBurst.spawn(get_parent(), global_position - global_basis.z * 1.6, 3.4, 2.7, 0.5)

func _meet() -> void:
	_met = true
	look.take_stamp()

func raises_wall() -> void:
	barrier.call(&"_raise")

func play_entrance() -> float:
	if desk == null:
		_meet()
		raises_wall()
		return 1.6
	global_transform = _spawn
	_in_scene = true
	_talking = false
	look.write_with_brush()
	super.play_anim(&"entrance", 0.3)
	var cutscene := get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	cutscene.finished.connect(_on_entrance_seen, CONNECT_ONE_SHOT)
	_scene_tween().tween_method(func(t: float) -> void: cutscene.aim(_view(t)), 0.0, ENTRANCE, ENTRANCE)
	_at(LAY_AT, look.lay_brush_down)
	_at(LAY_AT + Look.LEAN_TIME, play_sound.bind(lay_sound))
	_at(TAKE_AT, look.take_stamp)
	_at(TAKE_AT, play_sound.bind(lay_sound))
	_at(HUSH_AT - 0.8, play_sound.bind(name_rise_sound))
	_at(HUSH_AT - 0.8, cutscene.shake.bind(0.03, 0.8))
	_at(SWINGS_AT, play_strike)
	_at(STAMP_AT, _stamp_the_name.bind(cutscene))
	return ENTRANCE

func _stamp_the_name(cutscene: Cutscene) -> void:
	play_sound(name_sound)
	raises_wall()
	cutscene.shake(0.34, 1.0)
	look.tear_page()
	look.throw_ink()
	var desk_at := desk.position
	var jolt := _scene_tween()
	jolt.tween_property(desk, ^"position:y", desk_at.y - 0.09, 0.04)
	jolt.tween_property(desk, ^"position:y", desk_at.y, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var here := Node3D.new()
	here.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(here)
	var page := desk.global_transform * Transform3D(Basis(), Vector3(NAME_AT.x, DESK_HEIGHT, NAME_AT.y))
	Seal.press(here, page, 0.78, 3.0, 6.0)
	var under := global_position - global_basis.z * 1.0
	GroundBurst.spawn(here, under, 2.6, 1.8, 1.2).to_stone(ASH, ROCK)
	GroundBurst.spawn(here, page.origin + Vector3.UP * 0.05, 0.7, 0.45, 0.7)
	Sparks.burst(here, page.origin + Vector3.UP * 0.1, 46, Vector2(3.0, 9.0), 0.5)
	var spots: Array[Vector3] = []
	for i in 14:
		spots.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 14.0) * 0.5)
	Flames.spawn(here, page.origin, spots, Vector2(0.4, 0.85), 0.55, 5.0).set(&"rise", 0.05)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.5, 0.2)
	flash.light_energy = 14.0
	flash.omni_range = 11.0
	here.add_child(flash)
	flash.global_position = page.origin + Vector3.UP * 0.9 - global_basis.z * 0.8
	var gone := here.create_tween()
	gone.tween_property(flash, ^"light_energy", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	gone.tween_interval(6.0)
	gone.tween_callback(here.queue_free)

func _on_entrance_seen() -> void:
	_in_scene = false
	_meet()
	play_anim(&"idle", 0.25)

func _scene_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _at(seconds: float, what: Callable) -> void:
	_scene_tween().tween_callback(what).set_delay(seconds)

func _choose_shot() -> void:
	if desk != null and is_instance_valid(barrier) and barrier.has_node(^"Shot"):
		(barrier.get_node(^"Shot") as Node3D).global_transform = _view(0.0)

func _view(t: float) -> Transform3D:
	var eye := _keyed([[0.0, Vector3(-1.05, 3.55, -3.0)], [2.6, Vector3(-0.7, 3.4, -2.95)], [3.7, Vector3(-0.3, 3.2, -3.4)], [4.6, Vector3(0.0, 2.7, -3.6)], [SWINGS_AT, Vector3(0.1, 2.3, -3.3)], [STAMP_AT + 0.12, Vector3(0.9, 2.65, -3.6)], [ENTRANCE, Vector3(0.7, 2.3, -4.8)]], t)
	var at := _keyed([[0.0, Vector3(0.1, 1.95, -1.35)], [2.6, Vector3(0.1, 2.0, -1.35)], [3.7, Vector3(0.05, 3.3, -0.7)], [4.6, Vector3(0.25, 3.2, -0.6)], [SWINGS_AT, Vector3(0.45, 3.3, -0.6)], [STAMP_AT + 0.12, Vector3(0.0, 2.5, -1.0)], [ENTRANCE, Vector3(0.0, 2.8, -0.6)]], t)
	return Transform3D(Basis.IDENTITY, _spawn * eye).looking_at(_spawn * at)

func _keyed(keys: Array[Array], t: float) -> Vector3:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]

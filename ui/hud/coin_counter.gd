## Top left coin balance. Coins that come in drop onto the icon in time with the stack sound,
## the count ticks up as they land, and a ping plays once it settles. Coins spent run it in
## reverse: coins lift off the icon as the count ticks down, then a ping
extends MarginContainer

const STACK_SOUND := preload("res://assets/sfx/ui/coin_stack.wav")
const PING_SOUND := preload("res://assets/sfx/ui/coin.wav")
const SPEND_PING_SOUND := preload("res://assets/sfx/ui/coin_paid.wav")
## How loud the coin sounds play, so they sit under the rest of the game
const VOLUME_DB := -6.0
const COIN := preload("res://ui/hud/coin_turn.png")
const COIN_CELL := 128
const COIN_PICTURES := 16
const TURN_TIME := 0.9
const DROP_TURNS := 1.0
const GAIN_COLOR := Color(1, 0.88, 0.62)
const SPEND_COLOR := Color(1, 0.62, 0.55)
## Gains this big or bigger get the full stack. Smaller ones, like a grunt's drop, only ping
const STACK_MIN := 20
## Seconds into coin_stack.wav that each clink lands, so every coin hits with one
const CLINKS: Array[float] = [0.25, 0.35, 0.41, 0.48, 0.53, 0.66, 0.79, 0.86, 0.92]
const SMALL_CLINKS: Array[float] = [0.24, 0.36]
## Seconds that each coin lifts off. The ping comes after the last
const LIFTS: Array[float] = [0.04, 0.13, 0.22, 0.31, 0.4, 0.49, 0.58, 0.68]
## Unpaused seconds before a gain plays, so a popup opening right after it shows first
const START_DELAY := 0.25
## Gap before the next change when one comes in while another plays
const NEXT_DELAY := 0.1
const FALL := 34.0
const FALL_TIME := 0.24
const RISE := 38.0
const RISE_TIME := 0.34
const DROP_SIZE := Vector2(17, 17)
const DROP_SPREAD := 5.0
## Mission coins cross the screen from the reward to the icon, this long each
const FLIGHT := 0.6
const FLIGHT_ARC := 90.0
const NOTE_SHIFT := 14.0
const NOTE_IN := 0.32
const NOTE_HOLD := 1.4
const NOTE_OUT := 0.45
const POP := 1.18
const BIG_POP := 1.32
const POP_TIME := 0.2

@onready var _icon: TextureRect = $Lines/Balance/Icon
@onready var _value: Label = $Lines/Balance/Value
@onready var _note: Control = $Lines/Gain
@onready var _note_label: Label = $Lines/Gain/Amount
@onready var _note_coin: TextureRect = $Lines/Gain/Coin

var _stack := AudioStreamPlayer.new()
var _ping := AudioStreamPlayer.new()
var _spend_ping := AudioStreamPlayer.new()
# Changes waiting their turn, oldest first: {"amount": signed coins, "now": play even while paused}
var _queue: Array[Dictionary] = []
# Coins of the playing change not counted yet. Below 0 while spending
var _left := 0.0
# Coins counted a second, signed like _left
var _rate := 0.0
var _wait := 0.0
var _flying := false
var _note_tween: Tween
var _turn_tween: Tween
# Each popping node's tween, so a new pop replaces the last instead of fighting it
var _pops: Dictionary[Control, Tween] = {}

func _ready() -> void:
	# The shop pauses the game, and purchases still need to show
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sounds := {_stack: STACK_SOUND, _ping: PING_SOUND, _spend_ping: SPEND_PING_SOUND}
	for player: AudioStreamPlayer in sounds:
		player.stream = sounds[player]
		player.bus = &"SFX"
		player.volume_db = VOLUME_DB
		add_child(player)
	for node: Control in [_icon, _value, _note]:
		node.offset_transform_enabled = true
		node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_icon.texture = _coin_picture()
	_note_coin.texture = _coin_picture()
	_note.hide()
	Money.gained.connect(_on_gained)
	Money.spent.connect(_on_spent)
	Money.balance_changed.connect(_show_balance.unbind(1))
	_show_balance()

## Balance as the player sees it: the real one less the change still to count
func shown_balance() -> int:
	var unshown := int(signf(_left)) * ceili(absf(_left))
	for change in _queue:
		unshown += change["amount"]
	return Money.balance - unshown

func _on_gained(amount: int, now: bool) -> void:
	_add_change(amount, now)

func _on_spent(amount: int) -> void:
	_add_change(-amount, true)

func _add_change(amount: int, now: bool) -> void:
	if now:
		# Anything waiting goes first, so it can't hold this one up
		for change in _queue:
			change["now"] = true
	var idle := _queue.is_empty() and is_zero_approx(_left)
	var last: Dictionary = _queue[-1] if not _queue.is_empty() else {}
	if not last.is_empty() and signi(last["amount"]) == signi(amount) and last["now"] == now:
		last["amount"] += amount
	else:
		_queue.append({"amount": amount, "now": now})
	if idle:
		_wait = 0.0 if now else START_DELAY

func _show_balance() -> void:
	_value.text = str(shown_balance())

func _process(delta: float) -> void:
	if not is_zero_approx(_left):
		var step := _rate * delta
		if absf(step) >= absf(_left):
			var spending := _left < 0.0
			_left = 0.0
			_settle(spending)
		else:
			_left -= step
		_show_balance()
		return
	if _queue.is_empty():
		return
	# Kill and mission coins wait out popups and menus, so the player sees them come in
	if not _queue[0]["now"] and (get_tree().paused or Dialogue.active or (Missions.holds_coins() and not _flying) or not Missions.is_processing()):
		_wait = START_DELAY
		return
	_wait -= delta
	if _wait <= 0.0:
		var amount: int = _queue.pop_front()["amount"]
		if amount > 0:
			_start_gain(amount)
		else:
			_start_spend(-amount)

## +N slides down under the balance and coins fall onto the icon
func _start_gain(amount: int) -> void:
	var big := amount >= STACK_MIN
	var clinks := CLINKS if big else SMALL_CLINKS
	_left = amount
	_rate = amount / clinks[-1]
	if big:
		_stack.play()
	if not _flying:
		for at in clinks:
			_drop(at)
	_flying = false
	_turn_icon(2.0 if big else 1.0, clinks[-1])
	_show_note("+%d" % amount, GAIN_COLOR, -NOTE_SHIFT)

## Send this many of the waiting coins from a spot on screen. They land in time with the stack sound
func fly_in(from: Vector2, amount: int) -> void:
	if _queue.is_empty() or _queue[0]["amount"] <= 0:
		return
	if _queue[0]["amount"] > amount:
		_queue[0]["amount"] -= amount
		_queue.push_front({"amount": amount, "now": _queue[0]["now"]})
	_flying = true
	_wait = FLIGHT
	for at in CLINKS if _queue[0]["amount"] >= STACK_MIN else SMALL_CLINKS:
		_fly(from, at)

func _fly(from: Vector2, land_at: float) -> void:
	var coin := _make_coin()
	var start := from - DROP_SIZE / 2 + Vector2(randf_range(-22, 22), randf_range(-8, 8))
	var rest := _coin_rest()
	var over := (start + rest) / 2 - Vector2(randf_range(-30, 30), FLIGHT_ARC * randf_range(0.4, 1.2))
	coin.position = start
	var tween := coin.create_tween()
	tween.tween_interval(land_at)
	tween.tween_property(coin, ^"modulate:a", 1.0, 0.08)
	tween.parallel().tween_method(_move_on_arc.bind(coin, start, over, rest), 0.0, 1.0, FLIGHT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(coin, ^"scale", Vector2.ONE, FLIGHT).from(Vector2.ONE * 1.5)
	tween.parallel().tween_method(_show_turn.bind(coin), 0.0, 2.0, FLIGHT)
	tween.tween_callback(_land.bind(coin))

func _move_on_arc(t: float, coin: Control, start: Vector2, over: Vector2, rest: Vector2) -> void:
	coin.position = start.lerp(over, t).lerp(over.lerp(rest, t), t)

## The other way round: coins lift off the icon and -N rises into place
func _start_spend(amount: int) -> void:
	_left = -amount
	_rate = -amount / LIFTS[-1]
	for at in LIFTS:
		_lift(at)
	_turn_icon(-1.0, LIFTS[-1])
	_show_note("−%d" % amount, SPEND_COLOR, NOTE_SHIFT)

## Bring the +N or -N in from shift pixels away
func _show_note(text: String, color: Color, shift: float) -> void:
	_note_label.text = text
	_note_label.add_theme_color_override(&"font_color", color)
	if _note_tween:
		_note_tween.kill()
	_note.show()
	_note.modulate.a = 0.0
	_note.offset_transform_position = Vector2(0, shift)
	_note_tween = create_tween().set_parallel()
	_note_tween.tween_property(_note, ^"modulate:a", 1.0, NOTE_IN * 0.6)
	_note_tween.tween_property(_note, ^"offset_transform_position", Vector2.ZERO, NOTE_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## One coin falling onto the icon, landing at the given second
func _drop(land_at: float) -> void:
	var coin := _make_coin()
	var rest := _coin_rest()
	coin.position = rest + Vector2(randf_range(-DROP_SPREAD, DROP_SPREAD), -FALL)
	var tween := coin.create_tween()
	tween.tween_interval(maxf(land_at - FALL_TIME, 0.0))
	tween.tween_property(coin, ^"modulate:a", 1.0, FALL_TIME * 0.4)
	tween.parallel().tween_property(coin, ^"position", rest, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(_show_turn.bind(coin), randf(), DROP_TURNS, FALL_TIME)
	tween.tween_callback(_land.bind(coin))

## One coin lifting off the icon at the given second, slowing as it rises and fades
func _lift(leave_at: float) -> void:
	var coin := _make_coin()
	var rest := _coin_rest()
	coin.position = rest
	var tween := coin.create_tween()
	tween.tween_interval(leave_at)
	tween.tween_callback(_pop.bind(_icon, POP))
	tween.tween_property(coin, ^"modulate:a", 1.0, 0.04)
	tween.tween_property(coin, ^"position", rest + Vector2(randf_range(-DROP_SPREAD, DROP_SPREAD), -RISE), RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(_show_turn.bind(coin), 0.0, -DROP_TURNS, RISE_TIME)
	tween.parallel().tween_property(coin, ^"modulate:a", 0.0, RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(coin.queue_free)

func _make_coin() -> TextureRect:
	var coin := TextureRect.new()
	coin.texture = _coin_picture()
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	coin.modulate.a = 0.0
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.process_mode = Node.PROCESS_MODE_ALWAYS
	coin.size = DROP_SIZE
	# On the HUD layer, not in this container, so nothing lays it out
	get_parent().add_child(coin)
	return coin

func _coin_picture() -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = COIN
	picture.region = Rect2(0, 0, COIN_CELL, COIN_CELL)
	return picture

func _show_turn(turn: float, coin: TextureRect) -> void:
	(coin.texture as AtlasTexture).region.position.x = posmod(roundi(turn * COIN_PICTURES), COIN_PICTURES) * COIN_CELL

func _turn_icon(turns: float, seconds: float) -> void:
	if _turn_tween:
		_turn_tween.kill()
	_turn_tween = create_tween()
	_turn_tween.tween_method(_show_turn.bind(_icon), 0.0, turns, seconds + TURN_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _coin_rest() -> Vector2:
	return _icon.get_global_rect().get_center() - DROP_SIZE / 2

func _land(coin: Control) -> void:
	coin.queue_free()
	_pop(_icon, POP)
	_pop(_value, POP)

## The count reached the new balance: a ping and a pop, then +N fades down or -N drifts up and away
func _settle(spending: bool) -> void:
	(_spend_ping if spending else _ping).play()
	_pop(_icon, BIG_POP)
	_pop(_value, BIG_POP)
	if _note_tween:
		_note_tween.kill()
	var away := Vector2(0, -NOTE_SHIFT * 0.5 if spending else NOTE_SHIFT * 0.5)
	_note_tween = create_tween()
	_note_tween.tween_interval(NOTE_HOLD)
	_note_tween.tween_property(_note, ^"modulate:a", 0.0, NOTE_OUT)
	_note_tween.parallel().tween_property(_note, ^"offset_transform_position", away, NOTE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_note_tween.tween_callback(_note.hide)
	_wait = NEXT_DELAY

func _pop(node: Control, size_to: float) -> void:
	if _pops.has(node):
		_pops[node].kill()
	node.offset_transform_scale = Vector2.ONE * size_to
	_pops[node] = node.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pops[node].tween_property(node, ^"offset_transform_scale", Vector2.ONE, POP_TIME)

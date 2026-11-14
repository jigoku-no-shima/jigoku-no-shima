class_name EscortBar
extends CanvasLayer

const CHIP_DELAY := 0.4
const CHIP_DRAIN := 0.8
const FADE_TIME := 0.25
const BACK := Color(0.078, 0.078, 0.078, 0.65)
const EDGE := Color(1.0, 1.0, 1.0, 0.3)
const CHIP := Color(0.949, 0.863, 0.651)
const HURT_TINT := Color(1.0, 0.45, 0.45)

@export var fill_color: Color = Color(0.29, 0.69, 0.38)
@export var low_fraction: float = 0.3
@export var low_color: Color = Color(0.86, 0.55, 0.16)

@onready var _bar: Control = $Bar
@onready var _name: Label = $Bar/Name
@onready var _fill: Control = $Bar/Fill

var _npc: EscortNPC
var _chip := 1.0
var _chip_wait := 0.0
var _flash := 0.0
var _alpha := 0.0

func _ready() -> void:
	_bar.modulate.a = 0.0
	var npc := get_parent() as EscortNPC
	if npc == null:
		push_error("EscortBar: parent must be an EscortNPC")
		return
	if not npc.is_node_ready():
		await npc.ready
	_npc = npc
	_name.text = _npc.display_name
	_fill.draw.connect(_draw_fill)
	_npc.stats.damaged.connect(_on_damaged)
	_npc.escort_started.connect(_on_escort_started)

func shows_bar() -> bool:
	return _bar.visible and _alpha > 0.0

func _on_escort_started() -> void:
	_chip = 1.0
	_chip_wait = 0.0

func _on_damaged(amount: float) -> void:
	var top := _npc.stats.get_stat(StatNames.MAX_HEALTH)
	if top > 0.0:
		_chip = maxf(_chip, minf((_npc.stats.current_health + amount) / top, 1.0))
	_chip_wait = CHIP_DELAY
	_flash = 0.15

func _process(delta: float) -> void:
	if _npc == null:
		return
	var paused := get_tree().paused
	var player := get_tree().get_first_node_in_group("player") as Player
	var hidden: bool = paused or Dialogue.active or player == null or not player.camera.current
	var want: float = 1.0 if _npc.is_escorting() and not hidden else 0.0
	_alpha = move_toward(_alpha, want, delta / FADE_TIME) if not paused else want
	_bar.visible = _alpha > 0.0
	_bar.modulate.a = _alpha
	if not paused:
		_flash = maxf(_flash - delta, 0.0)
		_chip_wait -= delta
		if _chip_wait <= 0.0:
			_chip = move_toward(_chip, _fraction(), CHIP_DRAIN * delta)
		_chip = maxf(_chip, _fraction())
	_fill.queue_redraw()

func _fraction() -> float:
	var top := _npc.stats.get_stat(StatNames.MAX_HEALTH)
	return clampf(_npc.stats.current_health / top, 0.0, 1.0) if top > 0.0 else 0.0

func _draw_fill() -> void:
	var rect := Rect2(Vector2.ZERO, _fill.size)
	var fraction := _fraction()
	var color := low_color if fraction <= low_fraction else fill_color
	if _flash > 0.0:
		color = color.lerp(HURT_TINT, 0.6)
	var inner := rect.grow(-1.0)
	var filled := inner.size.x * fraction
	_fill.draw_rect(rect, BACK)
	_fill.draw_rect(Rect2(inner.position + Vector2(filled, 0.0), Vector2(inner.size.x * _chip - filled, inner.size.y)), CHIP)
	_fill.draw_rect(Rect2(inner.position, Vector2(filled, inner.size.y)), color)
	_fill.draw_rect(rect, EDGE, false, 1.0)

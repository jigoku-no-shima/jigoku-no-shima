extends CanvasLayer

const SHOW_TIME := 3.0
const FADE_TIME := 0.5
const CHIP_DELAY := 0.4
const CHIP_DRAIN := 0.8
const BAR_SIZE := Vector2(60.0, 6.0)
const HEAD_GAP := 0.3
const FALLBACK_HEIGHT := 2.0
const SIGHT_MASK := 1
const ROOM_NAME := "BossTriggerRoom"
const BACK := Color(0.078, 0.078, 0.078, 0.65)
const EDGE := Color(1.0, 1.0, 1.0, 0.3)
const FILL := Color(0.8, 0.067, 0.0)
const BOSS_FILL := Color(0.557, 0.106, 0.071)
const CHIP := Color(0.949, 0.863, 0.651)


class Track:
	var shown := 0.0
	var chip := 1.0
	var chip_wait := 0.0

	func hit(before: float) -> void:
		chip = before if shown <= 0.0 else maxf(chip, before)
		chip_wait = CHIP_DELAY
		shown = SHOW_TIME

	func tick(fraction: float, delta: float) -> void:
		shown = maxf(shown - delta, 0.0)
		chip_wait -= delta
		if chip_wait <= 0.0:
			chip = move_toward(chip, fraction, CHIP_DRAIN * delta)
		chip = maxf(chip, fraction)


@onready var _bars: Control = $Bars
@onready var _boss_bar: Control = $BossBar
@onready var _boss_fill: Control = $BossBar/Fill
@onready var _boss_name: Label = $BossBar/Name

var _player: Player
## Boss whose bar shows now: the one fighting in the arena the player is in
var _boss: Boss
var _bosses: Array[Boss] = []
var _tracks: Dictionary = {}
var _shown: Dictionary = {}
var _in_boss_room := false

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		_watch(node as Enemy)
	get_tree().node_added.connect(_on_node_added)
	_bars.draw.connect(_draw_bars)
	_boss_fill.draw.connect(_draw_boss_fill)
	_boss_bar.visible = false
	var room := get_tree().root.find_child(ROOM_NAME, true, false) as Area3D
	if room == null:
		# Only bosses without their own arena need the shared room
		for boss in _bosses:
			if boss.arena == null:
				push_error("EnemyBars: %s has no arena and no %s was found, so its bar never shows" % [boss.name, ROOM_NAME])
		return
	room.body_entered.connect(_on_room_entered)
	room.body_exited.connect(_on_room_exited)

func shows_bar_for(enemy: Enemy) -> bool:
	return _shown.has(enemy)

func shows_boss_bar() -> bool:
	return _boss_bar.visible

## Enemies added later (respawns) get a bar once their stats are ready
func _on_node_added(node: Node) -> void:
	if node is Enemy:
		node.ready.connect(_watch.bind(node), CONNECT_ONE_SHOT)

func _watch(enemy: Enemy) -> void:
	if enemy == null:
		return
	if enemy is Boss:
		_bosses.append(enemy as Boss)
	_tracks[enemy] = Track.new()
	enemy.stats.damaged.connect(_on_damaged.bind(enemy))

func _on_damaged(amount: float, enemy: Enemy) -> void:
	var top := enemy.stats.get_stat(StatNames.MAX_HEALTH)
	if top > 0.0:
		(_tracks[enemy] as Track).hit(minf((enemy.stats.current_health + amount) / top, 1.0))

func _on_room_entered(body: Node3D) -> void:
	if body == _player:
		_in_boss_room = true

func _on_room_exited(body: Node3D) -> void:
	if body == _player:
		_in_boss_room = false

func _process(delta: float) -> void:
	var paused := get_tree().paused
	if not paused:
		_tick(delta)
	var hidden := paused or Dialogue.active or _player == null or not _player.camera.current
	_find_shown(hidden)
	_boss = null if hidden else _fighting_boss()
	_boss_bar.visible = _boss != null
	if _boss != null:
		_boss_name.text = _boss.boss_title
	_bars.queue_redraw()
	_boss_fill.queue_redraw()

func _tick(delta: float) -> void:
	for enemy in _tracks.keys():
		if not is_instance_valid(enemy):
			_tracks.erase(enemy)
			continue
		(_tracks[enemy] as Track).tick(_fraction(enemy as Enemy), delta)

func _find_shown(hidden: bool) -> void:
	_shown.clear()
	if hidden:
		return
	var camera := _player.camera
	var target: Node3D = _player.lock_on.target
	for key in _tracks:
		if not is_instance_valid(key) or key is Boss:
			continue
		var enemy := key as Enemy
		var track: Track = _tracks[enemy]
		var locked := enemy == target
		if track.shown <= 0.0 and not locked:
			continue
		var head := _head_of(enemy)
		if camera.is_position_behind(head) or not _can_see(enemy, head):
			continue
		var bottom := camera.unproject_position(head)
		var rect := Rect2(bottom - Vector2(BAR_SIZE.x / 2.0, BAR_SIZE.y), BAR_SIZE)
		_shown[enemy] = [rect, 1.0 if locked else clampf(track.shown / FADE_TIME, 0.0, 1.0)]

func _draw_bars() -> void:
	for enemy in _shown:
		if not is_instance_valid(enemy):
			continue
		var entry: Array = _shown[enemy]
		_draw_bar(_bars, entry[0], _fraction(enemy as Enemy), (_tracks[enemy] as Track).chip, FILL, entry[1])

func _draw_boss_fill() -> void:
	if not is_instance_valid(_boss):
		return
	_draw_bar(_boss_fill, Rect2(Vector2.ZERO, _boss_fill.size), _fraction(_boss), (_tracks[_boss] as Track).chip, BOSS_FILL, 1.0)

func _draw_bar(canvas: Control, rect: Rect2, fraction: float, chip: float, fill: Color, alpha: float) -> void:
	var fade := Color(1.0, 1.0, 1.0, alpha)
	var inner := rect.grow(-1.0)
	var filled := inner.size.x * fraction
	canvas.draw_rect(rect, BACK * fade)
	canvas.draw_rect(Rect2(inner.position + Vector2(filled, 0.0), Vector2(inner.size.x * chip - filled, inner.size.y)), CHIP * fade)
	canvas.draw_rect(Rect2(inner.position, Vector2(filled, inner.size.y)), fill * fade)
	canvas.draw_rect(rect, EDGE * fade, false, 1.0)

func _fraction(enemy: Enemy) -> float:
	var top := enemy.stats.get_stat(StatNames.MAX_HEALTH)
	return clampf(enemy.stats.current_health / top, 0.0, 1.0) if top > 0.0 else 0.0

func _head_of(enemy: Enemy) -> Vector3:
	var shape := enemy.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	var capsule: CapsuleShape3D = null
	if shape != null:
		capsule = shape.shape as CapsuleShape3D
	if capsule == null:
		return enemy.global_position + Vector3.UP * (FALLBACK_HEIGHT + HEAD_GAP)
	return shape.global_position + Vector3.UP * (capsule.height / 2.0 + HEAD_GAP)

func _can_see(enemy: Enemy, point: Vector3) -> bool:
	var exclude: Array[RID] = [_player.get_rid(), enemy.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(_player.camera.global_position, point, SIGHT_MASK, exclude)
	return _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## First boss that is fighting while the player is in its arena.
## Bosses without an arena use the shared BossTriggerRoom
func _fighting_boss() -> Boss:
	for boss in _bosses:
		if not is_instance_valid(boss) or not boss.is_fighting():
			continue
		var inside := boss.player_in_arena() if boss.arena != null else _in_boss_room
		if inside:
			return boss
	return null

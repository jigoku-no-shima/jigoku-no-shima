extends CanvasLayer

const SHOW_TIME := 3.0
const FADE_TIME := 0.5
const DEAD_TIME := 1.2
const CHIP_DELAY := 0.4
const CHIP_DRAIN := 0.8
const BAR_SIZE := Vector2(60.0, 6.0)
const HEAD_GAP := 0.3
const FALLBACK_HEIGHT := 2.0
const SIGHT_MASK := 1
const ROOM_NAME := "BossTriggerRoom"
const FLASH_TIME := 0.3
const FILL := Color(0.8, 0.05, 0.1)
const COMMON_BAR := preload("res://ui/boss_bar/boss_bar.tscn")


class Track:
	var shown := 0.0
	var chip := 1.0
	var chip_wait := 0.0
	var flash := 0.0

	func hit(before: float) -> void:
		chip = before if shown <= 0.0 else maxf(chip, before)
		chip_wait = CHIP_DELAY
		shown = SHOW_TIME
		flash = 1.0

	func tick(fraction: float, delta: float) -> void:
		shown = maxf(shown - delta, 0.0)
		flash = maxf(flash - delta / FLASH_TIME, 0.0)
		chip_wait -= delta
		if chip_wait <= 0.0:
			chip = move_toward(chip, fraction, CHIP_DRAIN * delta)
		chip = maxf(chip, fraction)


@onready var _bars: Control = $Bars

var _player: Player
## Boss whose bar shows now: the one fighting in the arena the player is in
var _boss: Boss
var _boss_bar: BossBar
## Plays its ending after its boss fell
var _fallen_bar: BossBar
var _bar_owner: Boss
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
	StatBar.dress(_bars, BAR_SIZE, FILL)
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
	return _boss != null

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
	_update_boss_bar(hidden)
	_bars.queue_redraw()

func _update_boss_bar(hidden: bool) -> void:
	if _boss_bar != null and is_instance_valid(_bar_owner) and not _bar_owner.is_alive() and _bar_owner.bar == null:
		_boss_bar.hide()
		_boss_bar.queue_free()
		_boss_bar = null
		_bar_owner = null
	if is_instance_valid(_fallen_bar) and get_tree().paused:
		_fallen_bar.queue_free()
		_fallen_bar = null
	for bar: Variant in [_boss_bar, _fallen_bar]:
		if not is_instance_valid(bar) or bar.visible != hidden:
			continue
		bar.visible = not hidden
		if bar == _boss_bar and not hidden and not bar.has_arrived():
			bar.arrive()
	if hidden:
		return
	if _boss_bar != null and _boss != _bar_owner:
		if is_instance_valid(_bar_owner) and not _bar_owner.is_alive():
			_boss_bar.set_health(0.0, (_tracks[_bar_owner] as Track).chip, 0.0)
			_boss_bar.fall()
			_fallen_bar = _boss_bar
		else:
			_boss_bar.queue_free()
		_boss_bar = null
		_bar_owner = null
	if _boss == null:
		return
	if _boss_bar == null:
		_boss_bar = (_boss.bar if _boss.bar != null else COMMON_BAR).instantiate()
		add_child(_boss_bar)
		_bar_owner = _boss
		_boss_bar.set_title(_boss.boss_title)
		_boss_bar.set_phases(_boss.phase_borders())
		_boss_bar.arrive()
		_boss.blow_refused.connect(_boss_bar.clank)
	var track: Track = _tracks[_boss]
	_boss_bar.set_health(_fraction(_boss), track.chip, track.flash)
	_boss_bar.set_guarded(_boss.ignores_blows())
	_boss_bar.set_raging(_boss is ArenaBoss and (_boss as ArenaBoss).is_enraged())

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
		var left := track.shown if enemy.is_alive() else track.shown - SHOW_TIME + DEAD_TIME
		if left <= 0.0 and not locked:
			continue
		var head := _head_of(enemy)
		if camera.is_position_behind(head) or not _can_see(enemy, head):
			continue
		var bottom := camera.unproject_position(head)
		var rect := Rect2(bottom - Vector2(BAR_SIZE.x / 2.0, BAR_SIZE.y), BAR_SIZE)
		_shown[enemy] = [rect, 1.0 if locked else clampf(left / FADE_TIME, 0.0, 1.0)]

func _draw_bars() -> void:
	for enemy in _shown:
		if not is_instance_valid(enemy):
			continue
		var entry: Array = _shown[enemy]
		var track: Track = _tracks[enemy]
		StatBar.draw_ink(_bars, entry[0], _fraction(enemy as Enemy), track.chip, track.flash, entry[1])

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
		if not is_instance_valid(boss) or not boss.is_fighting() or not boss.is_introduced():
			continue
		var inside := boss.holds_player() if boss.arena != null else _in_boss_room
		if inside:
			return boss
	return null

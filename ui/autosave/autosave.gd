## Save on its own after play time, shop visits, and finished missions
extends CanvasLayer

## Play seconds between saves when nothing else asks
const INTERVAL := 300.0
## Play seconds after any save before asked save runs. Also retry wait
const GAP := 30.0

@onready var _status: SaveStatus = $Status

var _player: Player
var _since_save := 0.0
## Set while save is asked for, until one holds it
var _wanted := false
## Set during own save, whose result shows after Saving
var _saving_here := false
var _missions_done := 0

func _ready() -> void:
	Save.saved.connect(_on_saved)
	_player = get_tree().get_first_node_in_group("player") as Player
	var shop := get_tree().get_first_node_in_group("shop")
	if shop != null:
		shop.connect(&"closed", _ask)
	# Count after Continue loads slot, or loading looks like missions finishing
	_watch_missions.call_deferred()

## Count play time, then save once asked, past GAP, and on floor
func _process(delta: float) -> void:
	# Paused tree skips this, so menus hold saves and their time never counts
	_since_save += delta
	if _since_save >= INTERVAL:
		_wanted = true
	# No slot, as in an F6 run? Nothing to save into
	if Save.active_slot == 0 or not _wanted or _since_save < GAP:
		return
	# Own save still showing? One save at a time
	if not _status.is_busy() and _on_ground():
		_autosave()

## Check player is on floor, so load never starts mid-air. False if no player
func _on_ground() -> bool:
	return _player != null and _player.is_on_floor() and not _player.is_talking

## Show Saving, let it draw, then save in background
func _autosave() -> void:
	var run := _status.show_saving()
	await _status.wait_drawn()
	# Quit to Title removed scene meanwhile? Saving now would put player at zero
	if not is_inside_tree():
		return
	# Gathered now, so clock restarts and later asks need next save
	_since_save = 0.0
	_wanted = false
	_saving_here = true
	var ok := false
	if Save.save_in_background():
		ok = await Save.saved
	_saving_here = false
	_status.show_result(run, ok)

## Restart clock on any save. Failure asks again after GAP
func _on_saved(ok: bool) -> void:
	_since_save = 0.0
	if _saving_here:
		# Own save was gathered before its write, so asks made since still stand
		if not ok:
			_wanted = true
		return
	# Other saves gather and write at once, so they hold every ask
	_wanted = not ok
	if not ok:
		_status.show_failed()
	elif not _status.is_busy():
		_status.clear()

func _ask() -> void:
	_wanted = true

## Count finished missions, then ask for save when one more finishes
func _watch_missions() -> void:
	_missions_done = Missions.done().size()
	Missions.changed.connect(_on_missions_changed)

func _on_missions_changed() -> void:
	var done := Missions.done().size()
	if done > _missions_done:
		_wanted = true
	_missions_done = done

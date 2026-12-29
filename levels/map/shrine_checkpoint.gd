## A Jizo shrine the player can pray at to make it their respawn point and refill their health.
## Once they have prayed at two, each also offers travel to the others
extends StaticBody3D

const GROUP := &"shrine"
const TRAVEL_SCREEN := "res://ui/travel/travel_screen.tscn"
const SPIRIT_FADE := preload("res://ui/travel/spirit_fade.gd")
const FADE_OUT := 0.4
const FADE_IN := 0.6

@export var sound: AudioStream = preload("res://assets/sfx/ui/chime2.wav")
## Where the player respawns, relative to the shrine. In front of it by default
@export var respawn_offset: Vector3 = Vector3(0, 0.5, 1.5)
@export var interact_prompt: String = "Press {key} to pray"
@export var travel_prompt: String = "Press {key} to travel"
## How fast praying fills the player's health back to full
@export var heal_per_second: float = 40.0
## Never rename: saves remember prayed shrines by it
@export var shrine_id: StringName = &""
## Shown on the travel map
@export var place_name: String = ""

var _audio: AudioStreamPlayer3D

func _ready() -> void:
	add_to_group(GROUP)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = sound
	_audio.bus = &"SFX"
	_audio.position.y = 1.0
	_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_audio)

func is_interactable() -> bool:
	return true

func respawn_spot() -> Vector3:
	return global_transform * respawn_offset

## Called by the player's interaction area. Sets the respawn point and refills health
func start_dialogue(player: Player) -> void:
	_remember_old_checkpoint(player)
	if not player.has_prayed_at(shrine_id):
		get_tree().call_group(&"hud", &"announce", "Shrine unlocked: %s" % place_name)
	player.pray_at(shrine_id, respawn_spot())
	player.stats.refill_health(heal_per_second)
	_audio.play()

func can_travel(player: Player) -> bool:
	return player.has_prayed_at(shrine_id) and not _destinations(player).is_empty()

func start_travel(player: Player) -> void:
	var places := _destinations(player)
	if places.is_empty():
		return
	var area := player.get_node(^"InteractionArea")
	var screen: Node = load(TRAVEL_SCREEN).instantiate()
	screen.chosen.connect(_on_place_chosen.bind(player, screen))
	screen.closed.connect(area._update_prompt)
	add_child(screen)
	screen.open(self, places, get_tree().get_nodes_in_group(GROUP), area._using_pad)

func _destinations(player: Player) -> Array[Node]:
	if Missions.is_escort_active():
		return []
	var places := get_tree().get_nodes_in_group(GROUP).filter(func(shrine: Node) -> bool: return shrine != self and player.has_prayed_at(shrine.shrine_id))
	places.sort_custom(func(a: Node, b: Node) -> bool: return a.global_position.y < b.global_position.y)
	return places

## Saves from before travel hold only the last shrine's spot, not its id
func _remember_old_checkpoint(player: Player) -> void:
	if not player.has_checkpoint():
		return
	for shrine in get_tree().get_nodes_in_group(GROUP):
		if shrine.respawn_spot().distance_to(player.respawn_position()) < 1.0:
			player.pray_at(shrine.shrine_id, shrine.respawn_spot())

func _on_place_chosen(shrine: Node3D, player: Player, screen: Node) -> void:
	var cover := SPIRIT_FADE.new()
	add_child(cover)
	cover.fade_through(FADE_OUT, FADE_IN, _arrive.bind(player, shrine, screen)).finished.connect(cover.queue_free)

func _arrive(player: Player, shrine: Node3D, screen: Node) -> void:
	Dialogue.sounds.hush()
	screen.close()
	if not player.is_alive():
		return
	player.pray_at(shrine.shrine_id, shrine.respawn_spot())
	player.velocity = Vector3.ZERO
	player.global_position = shrine.respawn_spot()

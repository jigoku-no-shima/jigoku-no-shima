## A Jizo shrine the player can pray at to make it their respawn point and refill their health and stamina.
## Once they have prayed at two, each also offers travel to the others
extends StaticBody3D

const GROUP := &"shrine"
const TRAVEL_SCREEN := "res://ui/travel/travel_screen.tscn"
const SPIRIT_FADE := preload("res://ui/travel/spirit_fade.gd")
const TRAVEL_SOUND := preload("res://assets/sfx/world/travel.wav")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const WARM := Color(1.0, 0.72, 0.36)
const FADE_OUT := 0.4
const FADE_IN := 0.6

@export var sound: AudioStream = preload("res://assets/sfx/world/shrine.wav")
## Where the player respawns, relative to the shrine. In front of it by default
@export var respawn_offset: Vector3 = Vector3(0, 0.5, 1.5)
@export var interact_prompt: String = "Press {key} to pray"
@export var travel_prompt: String = "Press {key} to travel"
## How fast praying fills the player's health back to full
@export var heal_per_second: float = 40.0
## How fast praying fills their stamina back to full
@export var stamina_per_second: float = 60.0
## Never rename: saves remember prayed shrines by it
@export var shrine_id: StringName = &""
## Shown on the travel map
@export var place_name: String = ""

var _audio: AudioStreamPlayer3D
var _travel := AudioStreamPlayer.new()

func _ready() -> void:
	add_to_group(GROUP)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = sound
	_audio.bus = &"SFX"
	_audio.position.y = 1.0
	_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_audio)
	_travel.stream = TRAVEL_SOUND
	_travel.bus = &"SFX"
	_travel.process_mode = Node.PROCESS_MODE_ALWAYS
	_audio.add_child(_travel)

func is_interactable() -> bool:
	return true

func respawn_spot() -> Vector3:
	return global_transform * respawn_offset

## Called by the player's interaction area. Sets the respawn point, refills health and stamina
func start_dialogue(player: Player) -> void:
	_remember_old_checkpoint(player)
	if not player.has_prayed_at(shrine_id):
		get_tree().call_group(&"hud", &"announce", "Shrine unlocked: %s" % place_name)
	player.pray_at(shrine_id, respawn_spot())
	player.stats.refill_health(heal_per_second)
	player.stats.refill_stamina(stamina_per_second)
	_audio.play()
	HandAct.quick(player, &"pray", global_position)
	_shine(player)

func _shine(player: Player) -> void:
	_flare(_audio, Vector3.ZERO, 2.0, 5.0, 1.5)
	_flare(player, Vector3(0.0, 0.7, -0.35), 0.6, 1.6, 1.9)
	var motes := WaterFx.glints(Vector3(0.22, 0.3, 0.22), 20, WARM, 0.05)
	player.add_child(motes)
	motes.position = Vector3.UP * 0.35
	motes.finished.connect(motes.queue_free)
	motes.restart()

func _flare(at: Node3D, spot: Vector3, energy: float, reach: float, seconds: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = WARM
	light.omni_range = reach
	light.light_energy = 0.0
	at.add_child(light)
	light.position = spot
	var tween := light.create_tween()
	tween.tween_property(light, ^"light_energy", energy, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_property(light, ^"light_energy", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(light.queue_free)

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
	_travel.play()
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

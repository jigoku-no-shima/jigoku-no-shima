extends StaticBody3D

const MISSION := &"the_boat"
const SAIL_STEP := 2
const FADE_COVER := preload("res://levels/map/fade_cover.gd")
const FADE_OUT := 0.35
const FADE_IN := 0.5

@export var spot_id: StringName = &""
@export var arrival: Marker3D
@export var interact_prompt: String = "Press {key} to get in the boat"

var _sailing := false

func _ready() -> void:
	add_to_group(&"mission_spot")

func is_interactable() -> bool:
	return Missions.step_number(MISSION) >= SAIL_STEP and not _sailing and not Missions.is_escort_active()

func start_dialogue(player: Player) -> void:
	_sailing = true
	var cover := FADE_COVER.new()
	add_child(cover)
	cover.fade_through(FADE_OUT, FADE_IN, _arrive.bind(player)).finished.connect(_on_faded_in.bind(cover))

func _arrive(player: Player) -> void:
	if not player.is_alive():
		return
	player.velocity = Vector3.ZERO
	player.global_position = arrival.global_position
	player.armature.rotation.y = arrival.global_rotation.y
	player.spring_arm_pivot.rotation.y = arrival.global_rotation.y
	Missions.talked_to(spot_id)

func _on_faded_in(cover: Node) -> void:
	cover.queue_free()
	_sailing = false

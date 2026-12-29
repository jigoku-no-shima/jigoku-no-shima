extends Node3D

const Spot := preload("res://systems/audio/spot_sound.gd")
const SOUND := preload("res://assets/sfx/world/fire_small.wav")
const FLARE_SECONDS := 1.2

@export var boss: ArenaBoss

func _ready() -> void:
	_set_burning(false)
	boss.tree_exiting.connect(_light_up)

func _light_up() -> void:
	if not is_inside_tree():
		return
	_set_burning(true)
	if boss.is_alive():
		return
	for torch: Node3D in get_children():
		var light := torch.get_node(^"Light") as OmniLight3D
		create_tween().tween_property(light, ^"omni_range", light.omni_range, FLARE_SECONDS).from(0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		Spot.play_at(torch, SOUND, torch.global_position)

func _set_burning(burning: bool) -> void:
	for torch in get_children():
		(torch.get_node(^"Light") as Node3D).visible = burning
		(torch.get_node(^"Fire") as Node3D).visible = burning

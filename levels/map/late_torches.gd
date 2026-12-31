extends Node3D

const Spot := preload("res://systems/audio/spot_sound.gd")
const SPREADS := 0.25
const SETTLES := 1.1
const FLARE := 1.7
const LOUDNESS := -6.0

@export var boss: ArenaBoss

func _ready() -> void:
	for torch: Node3D in get_children():
		_set_burning(torch, false)
	(boss as GozuBoss).torches = self
	boss.tree_exiting.connect(light_all)

func light_all() -> void:
	for torch: Node3D in get_children():
		light(torch)

func light(torch: Node3D) -> void:
	var lamp := torch.get_node(^"Light") as OmniLight3D
	if not is_inside_tree() or lamp.visible:
		return
	_set_burning(torch, true)
	if boss.is_alive():
		return
	var usual := lamp.omni_range
	var flare := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	flare.tween_property(lamp, ^"omni_range", usual * FLARE, SPREADS).from(0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	flare.tween_property(lamp, ^"omni_range", usual, SETTLES).set_trans(Tween.TRANS_SINE)
	Spot.play_at(torch, (boss as GozuBoss).ignite_sound, torch.global_position, 45.0, LOUDNESS)

func _set_burning(torch: Node3D, burning: bool) -> void:
	(torch.get_node(^"Light") as Node3D).visible = burning
	(torch.get_node(^"Fire") as Node3D).visible = burning

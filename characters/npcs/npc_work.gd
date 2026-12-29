extends Node

const BLEND := 0.35
const FACING := 0.2

@export var animations: AnimationPlayer
@export var work: StringName = &"work"
@export var rest: StringName = &"idle"

var _spot: Vector3

@onready var _npc: NPC = get_parent()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_spot = _npc.global_position
	animations.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animations.play(work)
	animations.seek(randf() * animations.current_animation_length, true)


func _process(delta: float) -> void:
	if not _npc.is_talking() and not animations.can_process():
		return
	var clip := work if is_working() else rest
	if animations.current_animation != clip:
		animations.play(clip, BLEND)
	animations.advance(delta)


func _physics_process(_delta: float) -> void:
	if _npc.is_talking() and get_tree().paused:
		_npc.look_at_player()


func is_working() -> bool:
	if _npc.is_talking() or get_tree().paused or _npc.state_machine.current_state.name != &"Idle":
		return false
	return _npc.home_position.is_equal_approx(_spot) and absf(angle_difference(_npc.rotation.y, _npc.home_yaw)) < FACING

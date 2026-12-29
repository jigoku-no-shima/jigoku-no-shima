## Splash, rings and sound of a villager's steps in water, only near the player
extends Node

const Spot := preload("res://systems/audio/spot_sound.gd")
const STEP_SOUND := preload("res://assets/sfx/player/step_water.tres")
const NEAR := 22.0
const STEP := 0.45
const LEAP := 1.0
const STILL := 0.2
const LOUDNESS := -13.0
const TALL := 1.1
const SMALLEST := 0.7

var splashes := 0

var _npc: NPC
var _size := 1.0
var _last := Vector3.INF
var _gone := 0.0


func _ready() -> void:
	_npc = get_parent() as NPC
	await _npc.ready
	if _npc is EscortNPC:
		set_physics_process(false)
		(_npc as EscortNPC).stepped.connect(func() -> void: foot_down(_npc.global_position))
	var body := (_npc.get_node(^"CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_size = clampf(body.height / TALL, SMALLEST, 1.0)


func _physics_process(delta: float) -> void:
	var at := _npc.global_position
	var moved := Vector2(at.x - _last.x, at.z - _last.z).length()
	_last = at
	if moved < STILL * delta or moved > LEAP or _npc.state_machine.current_state.name == &"Work":
		return
	_gone += moved
	if _gone > STEP:
		_gone = 0.0
		foot_down(at)


## True if the foot landed in water
func foot_down(at: Vector3) -> bool:
	if _npc.distance_to_player() > NEAR:
		return false
	var fresh := get_tree().get_first_node_in_group(&"fresh_water")
	var sea := get_tree().get_first_node_in_group(&"sea_water")
	var foul: bool = fresh != null and fresh.is_foul(at)
	if not (fresh != null and fresh.step_in(at, _size)) and not (sea != null and sea.step_in(at, _size)):
		return false
	splashes += 1
	Spot.play_at(_npc, STEP_SOUND, at, NEAR, LOUDNESS, (0.92 if foul else 1.0) * lerpf(1.15, 1.0, inverse_lerp(SMALLEST, 1.0, _size)))
	return true

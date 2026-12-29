extends Node3D

const PULL := 9.0
const DRAG := 0.5
const MOST := 0.28
const PUSH := 0.75
const QUIET := 0.35

@onready var _swing: Node3D = $Swing
@onready var _touch: Area3D = $Touch
@onready var _sound: AudioStreamPlayer3D = $Sound

var _lean := Vector2.ZERO
var _speed := Vector2.ZERO
var _wait := 0.0


func _ready() -> void:
	set_physics_process(false)
	_touch.body_entered.connect(_on_body_entered)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.hitbox.area_entered.connect(_on_hit.bind(player))


func _physics_process(delta: float) -> void:
	_wait -= delta
	_speed -= (_lean * PULL + _speed * DRAG) * delta
	_lean = (_lean + _speed * delta).limit_length(MOST)
	if _lean.length() < 0.002 and _speed.length() < 0.004 and _wait <= 0.0:
		_lean = Vector2.ZERO
		_speed = Vector2.ZERO
		set_physics_process(false)
	_swing.rotation = Vector3(-_lean.y, 0.0, _lean.x)


func ring(from: Vector3, strength: float) -> void:
	if _wait > 0.0:
		return
	_wait = QUIET
	var away := global_basis.inverse() * (_touch.global_position - from)
	_speed += Vector2(away.x, away.z).normalized() * PUSH * strength
	_sound.volume_db = linear_to_db(0.45 * strength)
	_sound.pitch_scale = randf_range(1.17, 1.23)
	_sound.play()
	set_physics_process(true)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		ring(body.global_position, 0.7)


func _on_hit(area: Area3D, player: Player) -> void:
	if area == _touch:
		ring(player.global_position, 1.0)

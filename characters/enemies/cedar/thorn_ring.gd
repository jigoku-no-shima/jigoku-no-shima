class_name ThornRing
extends Node3D

const THORNS := preload("res://assets/forest/thorn_brush_b.glb")
const RingMarker := preload("res://characters/enemies/cedar/ring_marker.gd")
const Spot := preload("res://systems/audio/spot_sound.gd")
const PIECES := 26
const PIECE := Vector3(0.36, 0.36, 0.36)
const GROW := 0.7
const SHRINK := 0.8
const BITE_EVERY := 1.0
const MIN_HEIGHT := 2.5
const FADES_AT := 3.6
const BACK_AT := 4.4
const FADE_SECONDS := 0.4

var inner: float = 8.0
var outer: float = 10.4
var damage: float = 8.0
var grown := false

var _pieces: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _faded: Dictionary[MeshInstance3D, bool] = {}
var _bite_wait := 0.0
var _boss: CedarBoss
var _marker := RingMarker.new()

static func spawn(boss: CedarBoss, center: Vector3, inner_radius: float, outer_radius: float, bite: float, warning: float) -> ThornRing:
	var ring := ThornRing.new()
	ring._boss = boss
	ring.inner = inner_radius
	ring.outer = outer_radius
	ring.damage = bite
	boss.get_parent().add_child(ring)
	ring.global_position = center
	ring._warn(warning)
	return ring

func _warn(seconds: float) -> void:
	add_child(_marker)
	_marker.show_ring(inner, outer, seconds, seconds + 0.2)
	for i in PIECES:
		var angle := TAU * (i + randf_range(-0.2, 0.2)) / PIECES
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var piece: Node3D = THORNS.instantiate()
		add_child(piece)
		piece.global_position = _boss.ground_at(global_position + out * (inner + 0.55 * (outer - inner) + randf_range(-0.2, 0.2)))
		piece.rotation.y = angle + randf_range(-0.35, 0.35)
		piece.scale = PIECE * 0.01
		piece.hide()
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D"):
			_meshes.append(mesh)
		_pieces.append(piece)
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(_grow)

## Thorns close to the camera fade over time, not by distance, so a shaking or turning camera never makes them stutter
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for mesh in _meshes:
		var away := mesh.global_position.distance_to(camera.global_position)
		if away < FADES_AT:
			_faded[mesh] = true
		elif away > BACK_AT:
			_faded.erase(mesh)
		mesh.transparency = move_toward(mesh.transparency, 1.0 if _faded.has(mesh) else 0.0, delta / FADE_SECONDS)
		mesh.visible = mesh.transparency < 1.0

func _grow() -> void:
	if not is_physics_processing():
		return
	grown = true
	Spot.play_at(get_parent(), _boss.thorn_sound, global_position)
	for piece in _pieces:
		piece.show()
		var size := PIECE * randf_range(0.85, 1.15)
		var tween := create_tween()
		tween.tween_property(piece, ^"scale", size, GROW).set_delay(randf() * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		GroundBurst.spawn(get_parent(), piece.global_position, 0.5, 0.0, 0.5)

func holds(point: Vector3) -> bool:
	var off := point - global_position
	return grown and Vector2(off.x, off.z).length() > inner and absf(off.y) < MIN_HEIGHT

func _physics_process(delta: float) -> void:
	_bite_wait -= delta
	if _bite_wait > 0.0 or not is_instance_valid(_boss) or not _boss.is_fighting() or _boss.player_calms_enemies():
		return
	var player := _boss.get_player() as Player
	if player == null or not player.is_alive() or not player.is_on_floor() or not holds(player.global_position) or not _boss.player_in_arena():
		return
	_bite_wait = BITE_EVERY
	var out := ((player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	player.hurtbox.take_hit(damage, player.global_position + out, true)

func wither() -> void:
	grown = false
	set_physics_process(false)
	_marker.hide_marker()
	var tween := create_tween().set_parallel()
	for piece in _pieces:
		tween.tween_property(piece, ^"scale", Vector3.ONE * 0.01, SHRINK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)

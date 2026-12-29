## Iron chains that snap tight round his shut tub when a blow meets it, as on his bar: nothing gets through
extends MultiMeshInstance3D

const IRON := Color(0.30, 0.32, 0.36)
const GLOW := Color(0.62, 0.8, 1.0)
const LINKS := 42
const MIDDLE := 0.42
const SLANTS := 0.25
const OFF := 0.045
const LOOSE := 0.16
const SNAPS := 0.07
const HOLDS := 0.75
const GOES := 0.22
const SHIVERS := 0.02
const Flesh := preload("res://characters/enemies/akaname_giant/giant_flesh.gd")

var _since := INF
var _look := StandardMaterial3D.new()
@onready var _giant: AkanameGiant = get_parent()

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var link := TorusMesh.new()
	link.inner_radius = 0.045
	link.outer_radius = 0.085
	link.rings = 14
	link.ring_segments = 8
	_look.albedo_color = IRON
	_look.metallic = 0.6
	_look.roughness = 0.4
	_look.emission_enabled = true
	_look.emission = GLOW
	link.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = link
	multimesh.instance_count = LINKS * 2
	_wind(0.0)
	hide()

func clank() -> void:
	_since = 0.0

func loosen() -> void:
	_since = INF
	hide()

func _process(delta: float) -> void:
	if _since == INF:
		return
	_since += delta
	var gone := smoothstep(HOLDS, HOLDS + GOES, _since)
	visible = gone < 1.0 and _giant.pose.inside > 0.5
	if not visible:
		loosen()
		return
	var tight := clampf(_since / SNAPS, 0.0, 1.0)
	_wind(LOOSE * (1.0 - tight * tight) - 0.13 * gone)
	_look.emission_energy_multiplier = 1.6 * exp(-_since * 7.0)
	var shiver := SHIVERS * sin(_since * 70.0) * exp(-_since * 9.0)
	global_transform = _giant.pose.tub_now.orthonormalized().translated_local(Vector3(shiver, 0.0, shiver))

func _wind(off: float) -> void:
	for i in LINKS * 2:
		var way := 1.0 if i < LINKS else -1.0
		var turn := TAU * i / LINKS
		var here := _spot(turn, way, off)
		var along := (_spot(turn + 0.05, way, off) - _spot(turn - 0.05, way, off)).normalized()
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var flat := out.rotated(along, PI * 0.25 if i % 2 == 0 else -PI * 0.25)
		var side := along.cross(flat).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis(along * 1.15, side.cross(along).normalized(), side * 0.8), here))

func _spot(turn: float, way: float, off: float) -> Vector3:
	var high := MIDDLE + SLANTS * way * sin(turn)
	var level := high / Flesh.WOOD_STEP
	var wide := lerpf(Flesh.WOOD[int(level)], Flesh.WOOD[int(level) + 1], fmod(level, 1.0)) + OFF + off
	return Vector3(cos(turn) * wide, high, sin(turn) * wide)

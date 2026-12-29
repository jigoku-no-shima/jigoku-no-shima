extends Node3D

const RopeLine := preload("res://cine/boat/rope_line.gd")
const CLOTH := preload("res://cine/boat/cloth.gdshader")
const WEAVE := preload("res://assets/paint/kit_weave.png")
const BLOTS := preload("res://assets/cave/cave_rock_top.png")
const PLANK := preload("res://assets/beach/boat_plank.glb")

const SEA_START := "void fragment() {"
const SEA_CUT := "#include \"res://cine/boat/hull_cut.gdshaderinc\"\n\nvoid fragment() {\n\tif (inside_hull((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {\n\t\tdiscard;\n\t}\n"
const WATERLINE := 0.27
const YARD_AT := Vector3(0.0, 4.15, -0.115)
const TALL := 2.4
const YARD_WHOLE := Transform3D(Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), YARD_AT)
const HOLE := Vector3(-0.8, 0.35, -0.2)
const DEBRIS := 40
const SPLINTERS := 9
const BREAK := Vector3(0.0, 2.6, -0.9)
const TOP_TIP := Vector3(0.0, 1.95, 0.0)
const CLEAT := Vector3(0.83, 0.74, 1.0)
const SHROUD := Vector3(0.84, 0.72, -0.2)
const STERN := Vector3(0.0, 0.8, 2.86)

@export_range(0.0, 1.0) var wind := 0.3
@export_range(0.0, 1.0) var sail_torn := 0.0
@export_range(0.0, 1.0) var mast_down := 0.0
@export_range(0.0, 1.0) var wrecked := 0.0
@export_range(0.0, 1.0) var lantern := 1.0

@export_group("Wreck pose")
@export var body_wreck: Transform3D
@export var yard_wreck: Transform3D

var _cloth: Array[ShaderMaterial] = []
var _debris: Array[Node3D] = []
var _throws: Array[Dictionary] = []
var _splinters: Array[Node3D] = []
var _bursts: Array[Dictionary] = []
var _planks: Array[Transform3D] = []
var _paper: StandardMaterial3D
var _seas: Array[ShaderMaterial] = []
var _lines: Dictionary[StringName, RopeLine] = {}

@onready var _body: Node3D = $Body
@onready var _hull: Node3D = %Hull
@onready var _hull_broken: Node3D = %HullBroken
@onready var _top: Node3D = %MastTop
@onready var _yard: Node3D = %YardA
@onready var _boom: Node3D = %Boom
@onready var _sail: Node3D = %Sail
@onready var _sail_torn: Node3D = %SailTorn
@onready var _sail_rest: Node3D = %SailTornA
@onready var _scrap: Node3D = %Scrap
@onready var _oar: Node3D = %Oar
@onready var _oar_rest := _oar.transform
@onready var _lantern: Node3D = %Lantern
@onready var _lantern_rest := _lantern.transform
@onready var _swing: Node3D = %Swing
@onready var _light: OmniLight3D = %LanternLight
@onready var _halo: MeshInstance3D = %Halo


func _ready() -> void:
	_dress(_sail, 0)
	_dress(_sail_torn, 1)
	_dress(_sail_rest, 1)
	_dress(_scrap, 2)
	for part: MeshInstance3D in _lantern.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count() if part != _halo else 0:
			var source := part.mesh.surface_get_material(i)
			if source.resource_name == "lantern_paper":
				_paper = source.duplicate()
				_paper.emission_enabled = true
				_paper.emission = source.albedo_color
				part.set_surface_override_material(i, _paper)
	for name_of: StringName in [&"SheetPort", &"SheetStarboard", &"StayPort", &"StayStarboard", &"StayStern"]:
		var line := %Rope.get_node(NodePath(name_of)) as RopeLine
		line.build(16, 0.013)
		_lines[name_of] = line
	_coil(%Painter as RopeLine)
	for plank: Node3D in %Planks.get_children():
		_planks.append(plank.transform)
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for i in DEBRIS:
		var piece := PLANK.instantiate() as Node3D
		%Debris.add_child(piece)
		_debris.append(piece)
		_throws.append({
			"from": HOLE + Vector3(0.0, dice.randf_range(-0.15, 0.25), dice.randf_range(-0.7, 0.6)),
			"speed": Vector3(dice.randf_range(-3.4, 2.6), dice.randf_range(2.2, 7.4), dice.randf_range(-4.0, 3.4)),
			"axis": Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-1.0, 1.0), dice.randf_range(-1.0, 1.0)).normalized(),
			"spin": dice.randf_range(5.0, 13.0),
			"turn": dice.randf_range(0.0, TAU),
			"size": dice.randf_range(0.8, 1.25) if i < 14 else dice.randf_range(0.25, 0.55),
		})
	for i in SPLINTERS:
		var piece := PLANK.instantiate() as Node3D
		%Splinters.add_child(piece)
		_splinters.append(piece)
		_bursts.append({
			"from": BREAK + Vector3(dice.randf_range(-0.08, 0.08), dice.randf_range(-0.2, 0.25), dice.randf_range(-0.08, 0.08)),
			"speed": Vector3(dice.randf_range(-2.4, 2.4), dice.randf_range(1.0, 4.2), dice.randf_range(-3.0, 1.2)),
			"axis": Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-1.0, 1.0), dice.randf_range(-1.0, 1.0)).normalized(),
			"spin": dice.randf_range(6.0, 16.0),
			"turn": dice.randf_range(0.0, TAU),
			"size": dice.randf_range(0.14, 0.34),
		})
	seek(0.0)


func seek(t: float) -> void:
	var hit := clampf(wrecked, 0.0, 1.0)
	var fall := maxf(mast_down, smoothstep(0.0, 0.4, hit))
	var torn := maxf(sail_torn, smoothstep(0.0, 0.2, fall))
	_set_body(hit)
	_hull.visible = hit <= 0.0
	_hull_broken.visible = hit > 0.0
	var free := _body.global_basis.orthonormalized().inverse() * Vector3.DOWN
	var ahead := Vector3.FORWARD
	_set_sail(t, torn, fall, free, ahead)
	_set_lines(t, torn, fall, hit, free, ahead)
	_set_lantern(t, hit, free)
	for look in _seas:
		look.set_shader_parameter("hull_from_world", hull_from_world())
		look.set_shader_parameter("hull_cut", 1.0 if is_visible_in_tree() else 0.0)
	_set_debris(hit)
	var burst := clampf((fall - 0.13) / 0.6, 0.0, 1.0)
	%Splinters.visible = burst > 0.0 and burst < 1.0
	_throw(_splinters, _bursts, burst * 1.5, 1.0 - smoothstep(0.7, 1.0, burst))


func ride(height_at: Callable, x: float, z: float, yaw: float, t: float, sink := 0.0) -> void:
	var turned := Basis(Vector3.UP, yaw)
	var spots: Array[Vector3] = []
	for reach: Vector3 in [Vector3(0.0, 0.0, -2.2), Vector3(0.0, 0.0, 2.2), Vector3(-0.8, 0.0, 0.0), Vector3(0.8, 0.0, 0.0)]:
		var at := turned * reach + Vector3(x, 0.0, z)
		at.y = height_at.call(at.x, at.z, t)
		spots.append(at)
	var back := (spots[1] - spots[0]).normalized()
	var right := (spots[3] - spots[2]).normalized()
	var up := back.cross(right).normalized()
	global_transform = Transform3D(Basis(up.cross(back), up, back), Vector3(x, (spots[0].y + spots[1].y + spots[2].y + spots[3].y) / 4.0 - sink, z))


func cut_sea(sea: Node) -> void:
	for part: MeshInstance3D in sea.find_children("*", "MeshInstance3D", true, false):
		var look := part.material_override as ShaderMaterial
		if look == null or look in _seas:
			continue
		var cut := Shader.new()
		cut.code = look.shader.code.replace(SEA_START, SEA_CUT)
		look.shader = cut
		_seas.append(look)


func hull_from_world() -> Projection:
	return Projection(_body.global_transform.affine_inverse())


func _set_body(hit: float) -> void:
	var afloat := Transform3D(Basis.IDENTITY, Vector3(0.0, -WATERLINE, 0.0))
	var over := ease(hit, 0.45)
	var shock := exp(-7.0 * hit) * sin(hit * 34.0)
	_body.transform = afloat.interpolate_with(body_wreck, over)
	_body.transform.basis = _body.transform.basis * Basis.from_euler(Vector3(0.09, 0.05, -0.16) * shock)
	_body.position += Vector3(0.5, 0.28, 0.0) * exp(-5.0 * hit) * sin(minf(hit * 8.0, PI))


func _set_sail(t: float, torn: float, fall: float, free: Vector3, ahead: Vector3) -> void:
	var crack := smoothstep(0.0, 0.14, fall)
	var swing := clampf((fall - 0.14) / 0.42, 0.0, 1.0)
	var rest := clampf((fall - 0.56) / 0.44, 0.0, 1.0)
	var angle := 5.0 * crack + 146.0 * swing * swing * (1.0 - 0.2 * swing) / 0.8
	angle -= 9.0 * sin(minf(rest * 3.4, 1.0) * PI) * (1.0 - rest)
	angle += 24.0 * rest * rest
	_top.basis = Basis.from_euler(Vector3(deg_to_rad(-7.0 * swing), 0.0, deg_to_rad(angle)))
	_top.position = Vector3(0.0, 2.45, 0.0) + Vector3(-0.22, 0.06, 0.0) * sin(minf(swing * 1.6, 1.0) * PI * 0.5) + Vector3(-2.3, -4.2, 0.5) * rest * rest
	_top.visible = fall < 1.0
	var lost := smoothstep(0.72, 1.0, torn)
	var push := 0.32 * wind * (1.0 - 0.5 * lost)
	var bob := 0.03 * wind * sin(t * 5.3)
	var tilt := -0.32 * lost + 0.06 * lost * sin(t * 6.1)
	var rise := 0.07 * wind + bob - 0.36 * lost
	var slide := clampf((fall - 0.16) / 0.6, 0.0, 1.0)
	var boom := Transform3D(Basis(Vector3.BACK, tilt), YARD_AT + Vector3(0.0, -TALL + rise, -push))
	boom.basis = Basis.from_euler(Vector3(0.0, 0.5 * slide, 0.75 * slide)) * boom.basis
	boom.origin += Vector3(-2.6 * slide * slide - 0.4 * slide, 0.9 * slide * (1.0 - slide) - 3.4 * slide * slide, -1.1 * smoothstep(0.0, 0.45, slide) - 0.3 * slide)
	_boom.transform = _top.transform.affine_inverse() * boom
	var boom_from_sail := _sail_torn.transform.affine_inverse() * _boom.transform
	_sail.visible = torn <= 0.0
	_sail_torn.visible = torn > 0.0
	var late := smoothstep(0.34, 0.36, fall)
	_sail_rest.visible = torn > 0.0 and late < 0.5
	_scrap.visible = late >= 0.5
	var drop := clampf((fall - 0.13) / 0.27, 0.0, 1.0)
	var settle := clampf((fall - 0.4) / 0.6, 0.0, 1.0)
	var moved := YARD_WHOLE.interpolate_with(yard_wreck, smoothstep(0.0, 1.0, drop))
	moved.origin.y = lerpf(YARD_WHOLE.origin.y, yard_wreck.origin.y, drop * drop)
	moved.origin.x += 0.32 * sin(clampf(drop * 1.25 - 0.25, 0.0, 1.0) * PI)
	moved.basis = Basis(Vector3.BACK, 0.3 * sin(settle * 14.0) * exp(-5.0 * settle) * (1.0 - settle)) * moved.basis
	_yard.transform = moved
	for item in _cloth:
		item.set_shader_parameter("t", t)
		item.set_shader_parameter("torn", torn)
		item.set_shader_parameter("away", fall)
		item.set_shader_parameter("boom", boom_from_sail)
	_blow(_sail, wind, free, ahead)
	_blow(_sail_torn, wind, free, ahead)
	_blow(_sail_rest, wind, free, ahead)
	_blow(_scrap, wind * (1.0 - smoothstep(0.6, 1.0, wrecked)), free, ahead)


func _blow(part: Node3D, force: float, free: Vector3, ahead: Vector3) -> void:
	var into := (_body.global_basis.inverse() * part.global_basis).orthonormalized().inverse()
	for item in _cloth:
		if item.get_meta(&"part") == part:
			item.set_shader_parameter("wind", force)
			item.set_shader_parameter("down", into * free)
			item.set_shader_parameter("blow", into * ahead)


func _set_lines(t: float, torn: float, fall: float, hit: float, free: Vector3, ahead: Vector3) -> void:
	var gone := 1.0 - smoothstep(0.35, 0.9, hit)
	%Rope.visible = gone > 0.0
	if gone <= 0.0:
		return
	var home := (%Rope as Node3D).global_transform.affine_inverse()
	var port := home * _boom.global_transform * Vector3(-1.14, 0.0, 0.0)
	var starboard := home * _boom.global_transform * Vector3(1.14, 0.0, 0.0)
	var tip := home * _top.global_transform * TOP_TIP
	var shake := 0.03 * wind * sin(t * 11.0)
	_line(&"SheetPort", port, CLEAT * Vector3(-1.0, 1.0, 1.0), 0.05 + shake, fall < 0.16, 1.1 * gone, t, free, ahead)
	_line(&"SheetStarboard", starboard, CLEAT, 0.05 - shake, torn < 0.8, 1.2 * gone, t + 1.0, free, ahead)
	_line(&"StayPort", tip, SHROUD * Vector3(-1.0, 1.0, 1.0), 0.02 + 0.6 * smoothstep(0.1, 0.4, fall), fall < 0.6, 0.9 * gone, t + 2.0, free, ahead)
	_line(&"StayStarboard", tip, SHROUD, 0.02, fall < 0.15, 1.5 * gone, t + 3.0, free, ahead)
	_line(&"StayStern", tip, STERN, 0.03, fall < 0.13, 1.3 * gone, t + 4.0, free, ahead)
	(%Painter as Node3D).visible = hit <= 0.35


func _line(part: StringName, from: Vector3, to: Vector3, slack: float, whole: bool, length: float, t: float, free: Vector3, ahead: Vector3) -> void:
	if whole:
		_lines[part].hang(from, to, slack, free)
	else:
		_lines[part].stream(to, length, free, ahead, wind, t, t * 0.3)


func _set_lantern(t: float, hit: float, free: Vector3) -> void:
	var toss := hit * 1.5
	_lantern.transform = _lantern_rest
	if hit > 0.0:
		_lantern.position += Vector3(1.9, 2.6, -1.2) * toss - Vector3(0.0, 4.9, 0.0) * toss * toss
		_lantern.rotate_z(-toss * 5.0)
	_lantern.visible = hit < 0.85
	var gust := 0.12 + 0.88 * wind
	var hang := Quaternion(Vector3.DOWN, free.normalized())
	var push := Vector3(0.34 * wind + 0.2 * gust * sin(t * 3.7) + 0.08 * gust * sin(t * 6.3 + 1.0), 0.0, 0.26 * gust * sin(t * 2.9 + 0.6) + 0.1 * gust * sin(t * 5.1))
	_swing.basis = Basis(hang) * Basis.from_euler(Vector3(push.x, 0.3 * gust * sin(t * 1.7), push.z))
	var flicker := 0.86 + 0.08 * sin(t * 11.3) + 0.06 * sin(t * 17.9 + 2.0) - 0.16 * wind * pow(maxf(sin(t * 2.3 + sin(t * 5.1)), 0.0), 6.0)
	var glow := lantern * flicker * (1.0 - smoothstep(0.08, 0.3, hit))
	_light.light_energy = 3.2 * glow
	_light.visible = glow > 0.0
	_paper.emission_energy_multiplier = 1.5 * glow
	_halo.visible = glow > 0.0
	(_halo.material_override as ShaderMaterial).set_shader_parameter("strength", 0.6 * glow)


func _set_debris(hit: float) -> void:
	%Planks.visible = hit > 0.0
	var shiver := exp(-4.0 * hit) * sin(hit * 40.0) * (1.0 - hit)
	for i in _planks.size():
		(%Planks.get_child(i) as Node3D).transform = _planks[i] * Transform3D(Basis(Vector3.BACK, shiver * (0.5 - 0.35 * i)), Vector3.ZERO)
	var time := hit * 1.7
	%Debris.visible = hit > 0.0 and hit < 1.0
	_throw(_debris, _throws, time, 1.0 - smoothstep(0.75, 1.0, hit))
	_oar.transform = _oar_rest
	if hit > 0.0:
		_oar.position += Vector3(2.6, 3.4, -1.0) * time - Vector3(0.0, 4.9, 0.0) * time * time
		_oar.rotate_object_local(Vector3.RIGHT, time * 3.0)
	_oar.visible = hit < 0.95


func _throw(pieces: Array[Node3D], tosses: Array[Dictionary], time: float, scale_by: float) -> void:
	for i in pieces.size():
		var toss := tosses[i]
		var spin := Basis(toss.axis as Vector3, toss.turn + toss.spin * time)
		pieces[i].transform = Transform3D(spin.scaled(Vector3.ONE * maxf(toss.size * scale_by, 0.001)), toss.from + toss.speed * time - Vector3(0.0, 4.9, 0.0) * time * time)


func _dress(part: Node3D, cut: int) -> void:
	for item: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		item.custom_aabb = AABB(Vector3(-4.0, -5.0, -9.0), Vector3(8.0, 9.0, 12.0))
		for i in item.mesh.get_surface_count():
			var cloth := ShaderMaterial.new()
			cloth.shader = CLOTH
			cloth.set_shader_parameter("color", (item.mesh.surface_get_material(i) as BaseMaterial3D).albedo_color)
			cloth.set_shader_parameter("cut", cut)
			cloth.set_shader_parameter("weave", WEAVE)
			cloth.set_shader_parameter("blots", BLOTS)
			cloth.set_meta(&"part", part)
			item.set_surface_override_material(i, cloth)
			_cloth.append(cloth)


func _coil(line: RopeLine) -> void:
	line.build(120, 0.02, true, 3.0)
	var points := PackedVector3Array()
	for i in 1200:
		var s := i / 1199.0
		var around := s * 3.6 * TAU
		var wide := 0.088 + 0.014 * sin(around * 0.31)
		points.append(Vector3(cos(around) * wide, 0.03 + 0.032 * s * 3.6, sin(around) * wide))
	points.append_array([Vector3(-0.1, 0.13, 0.1), Vector3(-0.17, 0.1, 0.2), Vector3(-0.2, 0.02, 0.32), Vector3(-0.17, -0.05, 0.42)])
	line.lay(RopeLine.even(points, line.rings))

extends RefCounted

enum Kind {CLOD, CHIP, SPLINTER, BOARD}

const LOOK := preload("res://systems/combat/debris.gdshader")
const PUFFS := preload("res://assets/vfx/dust_puffs.png")
const VARIANTS := 4
const LUMPS: Array[Vector4] = [Vector4(0.0, 0.0, 0.0, 0.4), Vector4(0.24, 0.1, 0.1, 0.26), Vector4(-0.2, -0.08, 0.2, 0.24)]

static var _made: Dictionary[Array, ArrayMesh] = {}


static func mesh(kind: Kind, size := Vector3.ONE, variant := 0) -> ArrayMesh:
	var key := [kind, size, variant]
	if not _made.has(key):
		var chance := RandomNumberGenerator.new()
		chance.seed = 11 + kind * 7 + variant * 131
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind:
			Kind.CLOD:
				_add_clod(tool, chance, size)
			Kind.CHIP:
				_add_chip(tool, chance, size)
			Kind.SPLINTER:
				_add_splinter(tool, chance, size)
			Kind.BOARD:
				_add_board(tool, chance, size)
		tool.generate_normals()
		_made[key] = tool.commit()
	return _made[key]


static func pick(kind: Kind, size := Vector3.ONE) -> ArrayMesh:
	return mesh(kind, size, randi() % VARIANTS)


static func look(color: Color, spin := 9.0, glow := 0.0) -> ShaderMaterial:
	var painted := ShaderMaterial.new()
	painted.shader = LOOK
	painted.set_shader_parameter(&"color", color)
	painted.set_shader_parameter(&"spin", spin)
	painted.set_shader_parameter(&"glow", glow)
	return painted


static func paint_puffs(look_of: StandardMaterial3D, motion: ParticleProcessMaterial) -> void:
	look_of.albedo_texture = PUFFS
	look_of.particles_anim_h_frames = 2
	look_of.particles_anim_v_frames = 2
	look_of.particles_anim_loop = false
	motion.anim_offset_max = 1.0
	motion.angle_min = -35.0
	motion.angle_max = 35.0


static func _add_clod(tool: SurfaceTool, chance: RandomNumberGenerator, size: Vector3) -> void:
	tool.set_smooth_group(0)
	for lump in LUMPS:
		var phase := Vector3(chance.randf(), chance.randf(), chance.randf()) * TAU
		var place := Vector3(lump.x, lump.y, lump.z).rotated(Vector3.UP, chance.randf() * TAU)
		for corner in _ball(2):
			var bump := 1.0 + 0.13 * sin(corner.x * 5.0 + phase.x) + 0.12 * sin(corner.y * 6.0 + phase.y) + 0.1 * sin(corner.z * 7.0 + phase.z)
			var at := place + corner * lump.w * bump
			tool.set_color(_shade(0.82 + at.y * 0.75 + (bump - 1.0) * 1.3))
			tool.add_vertex(at * size)


static func _add_chip(tool: SurfaceTool, chance: RandomNumberGenerator, size: Vector3) -> void:
	tool.set_smooth_group(-1)
	var cuts: Array[Plane] = []
	for i in 9:
		var turn := Vector3(chance.randfn(), chance.randfn(), chance.randfn()).normalized()
		cuts.append(Plane(turn, chance.randf_range(0.2, 0.36)))
	var corners := _ball(2)
	for i in range(0, corners.size(), 3):
		var face: Array[Vector3] = []
		for corner in corners.slice(i, i + 3):
			var at := corner * 0.5
			for cut in cuts:
				at -= cut.normal * maxf(cut.distance_to(at), 0.0)
			face.append(at)
		var out := (face[2] - face[0]).cross(face[1] - face[0]).normalized()
		tool.set_color(_shade(0.9 + out.y * 0.22 + out.x * 0.08))
		for at in face:
			tool.add_vertex(at * size)


static func _add_splinter(tool: SurfaceTool, chance: RandomNumberGenerator, size: Vector3) -> void:
	tool.set_smooth_group(-1)
	const SIDES := 5
	var heights: Array[float] = [-0.5, -0.3, -0.05, 0.2, 0.36, 0.5]
	var widths: Array[float] = [0.04, 0.3, 0.5, 0.42, 0.22, 0.02]
	var bend := Vector3(chance.randf_range(-0.5, 0.5), 0.0, chance.randf_range(-0.5, 0.5))
	var rings: Array[PackedVector3Array] = []
	for i in heights.size():
		var ring := PackedVector3Array()
		for side in SIDES:
			var angle := TAU * side / SIDES + 0.4
			var jag := chance.randf_range(-0.06, 0.06) if i > 0 and i < heights.size() - 1 else 0.0
			var wide := widths[i] * chance.randf_range(0.7, 1.15)
			ring.append(Vector3(sin(angle) * wide, heights[i] + jag, cos(angle) * wide) + bend * heights[i] * heights[i] * 2.0)
		rings.append(ring)
	for i in rings.size() - 1:
		var raw := absf(heights[i] + heights[i + 1])
		for side in SIDES:
			var next := (side + 1) % SIDES
			tool.set_color(_shade(0.74 + 0.4 * raw + 0.07 * (side % 3)))
			_quad(tool, rings[i][side], rings[i + 1][side], rings[i + 1][next], rings[i][next], size)


static func _add_board(tool: SurfaceTool, chance: RandomNumberGenerator, size: Vector3) -> void:
	tool.set_smooth_group(-1)
	const TEETH := 5
	var odd := chance.randi() % 2
	var tops: Array[float] = []
	var lows: Array[float] = []
	for i in TEETH + 1:
		tops.append(0.5 - (0.22 if i % 2 == odd else 0.04) * chance.randf_range(0.5, 1.0))
		lows.append(-0.5 + (0.18 if i % 2 == odd else 0.03) * chance.randf_range(0.5, 1.0))
	tool.set_color(Color.WHITE)
	for i in TEETH:
		var left := float(i) / TEETH - 0.5
		var right := float(i + 1) / TEETH - 0.5
		var front: Array[Vector3] = [Vector3(left, lows[i], 0.5), Vector3(left, tops[i], 0.5), Vector3(right, tops[i + 1], 0.5), Vector3(right, lows[i + 1], 0.5)]
		var back: Array[Vector3] = []
		for at in front:
			back.append(at * Vector3(1.0, 0.96, -1.0))
		_quad(tool, front[0], front[1], front[2], front[3], size)
		_quad(tool, back[3], back[2], back[1], back[0], size)
		_quad(tool, front[1], back[1], back[2], front[2], size)
		_quad(tool, back[0], front[0], front[3], back[3], size)
		if i == 0:
			_quad(tool, back[0], back[1], front[1], front[0], size)
		if i == TEETH - 1:
			_quad(tool, front[3], front[2], back[2], back[3], size)


static func _shade(light: float) -> Color:
	light = clampf(light, 0.45, 1.25)
	return Color(light, light, light, 1.0)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, size: Vector3) -> void:
	for at: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(at * size)


static func _ball(rounds: int) -> PackedVector3Array:
	var corners := PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var face: Array[Vector3] = [Vector3(x, 0.0, 0.0), Vector3(0.0, y, 0.0), Vector3(0.0, 0.0, z)]
				if x * y * z > 0.0:
					face.reverse()
				corners.append_array(face)
	for i in rounds:
		var finer := PackedVector3Array()
		for j in range(0, corners.size(), 3):
			var a := corners[j]
			var b := corners[j + 1]
			var c := corners[j + 2]
			var ab := (a + b).normalized()
			var bc := (b + c).normalized()
			var ca := (c + a).normalized()
			finer.append_array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca])
		corners = finer
	return corners

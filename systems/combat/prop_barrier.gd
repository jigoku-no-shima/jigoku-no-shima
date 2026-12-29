class_name PropBarrier
extends ArenaBarrier

@export var piece: PackedScene
@export var piece_scale: float = 1.0
@export var dust: Color = Color(0.45, 0.4, 0.35)
@export var glow: Color = Color(1, 0.4, 0.1)
@export var footprint: float = 0.6
@export var rope_posts: bool = false
@export var post_spacing: float = 3.2
@export var post_scale: Vector3 = Vector3(1.3, 1.8, 1.3)
@export var rope_sag: float = 0.3
@export var dust_amount: int = 28
@export var dust_size: float = 1.0
@export var mystic: bool = false

const DEPTH := 3.8
var _pieces: Array[Node3D] = []
var _base: PackedFloat32Array = []
var _dusts: Array[GPUParticles3D] = []
var _lights: Array[OmniLight3D] = []

func _build() -> void:
	var width := post_spacing if rope_posts else _width()
	var count := maxi(ceili(TAU * radius / width), 3)
	var spots: Array[Vector3] = []
	for i in count:
		var ang := TAU * i / count
		var spot := global_position + Vector3(sin(ang), 0, cos(ang)) * radius
		spot.y = ArenaBarrier.low_ground(self, spot, footprint)
		spots.append(spot)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.billboard_keep_scale = true
	qm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	qm.distance_fade_min_distance = 0.8
	qm.distance_fade_max_distance = 2.6
	qm.proximity_fade_enabled = true
	qm.proximity_fade_distance = 0.5
	quad.material = qm
	for i in count:
		var spot := spots[i]
		var part: Node3D
		if rope_posts:
			part = _rope_post(spot, spots[(i + 1) % count], TAU * i / count, TAU * (i + 1) / count)
		else:
			var along := (spots[(i + 1) % count] - spots[(i - 1 + count) % count]).normalized()
			var up := (Vector3.UP - along * along.dot(Vector3.UP)).normalized()
			part = piece.instantiate() as Node3D
			add_child(part)
			part.global_transform = Transform3D(Basis(along, up, along.cross(up)).scaled(Vector3.ONE * piece_scale), spot)
			_add_veil(part.find_children("*", "MeshInstance3D", true, false))
		_base.append(part.position.y)
		part.position.y -= DEPTH
		part.visible = false
		_pieces.append(part)
		var d := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.8
		pm.direction = Vector3.UP
		pm.spread = 70.0
		pm.initial_velocity_min = 0.4
		pm.initial_velocity_max = 1.8
		pm.gravity = Vector3(0, 0.2, 0)
		pm.damping_min = 1.5
		pm.damping_max = 2.5
		pm.scale_min = 2.4 * dust_size
		pm.scale_max = 4.4 * dust_size
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.6))
		sc.add_point(Vector2(1, 1.1))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		GroundBurst.Debris.paint_puffs(qm, pm)
		var ramp := Gradient.new()
		ramp.set_color(0, Color(dust, 0.0))
		ramp.set_color(1, Color(dust, 0.0))
		ramp.add_point(0.12, Color(dust, 0.42))
		var rt := GradientTexture1D.new()
		rt.gradient = ramp
		pm.color_ramp = rt
		d.process_material = pm
		d.amount = dust_amount
		d.lifetime = 1.3
		d.one_shot = true
		d.explosiveness = 0.9
		d.emitting = false
		d.draw_pass_1 = quad
		add_child(d)
		d.global_position = spot + spot.direction_to(global_position) * 0.8 + Vector3.UP * 0.3
		_dusts.append(d)
		var light := OmniLight3D.new()
		light.light_color = glow
		light.omni_range = 5.0
		light.light_energy = 0.0
		add_child(light)
		light.global_position = spot + Vector3.UP * 1.0
		_lights.append(light)
		Save.keep_drawing()
	if mystic:
		_build_mystic()

const OVERSHOOT := 0.3
const HOP := 0.25

func _raise() -> void:
	super()
	for i in _pieces.size():
		_pop(i)
		var tw := _tween()
		tw.tween_property(_pieces[i], ^"position:y", _base[i] + OVERSHOOT, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pieces[i], ^"position:y", _base[i] - OVERSHOOT * 0.3, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_pieces[i], ^"position:y", _base[i], 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var lt := _tween()
		lt.tween_property(_lights[i], ^"light_energy", 4.0, 0.1)
		lt.tween_property(_lights[i], ^"light_energy", 0.6, 0.9)
	if mystic:
		_mystic_flash(true)
	_shake(0.25, 0.9)

func _lower() -> void:
	super()
	for i in _pieces.size():
		_puff(i)
		var tw := _tween()
		tw.tween_property(_pieces[i], ^"position:y", _base[i] + HOP, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_pieces[i], ^"position:y", _base[i] - DEPTH, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween().tween_property(_lights[i], ^"light_energy", 0.0, 0.6)
	if mystic:
		_mystic_flash(false)
	_shake(0.12, 0.6)

func _pop(i: int) -> void:
	_pieces[i].visible = true
	_puff(i)

func _puff(i: int) -> void:
	var d := _dusts[i]
	d.visible = true
	d.restart()
	_tween().tween_interval(d.lifetime + 0.1).finished.connect(func() -> void:
		d.emitting = false
		d.visible = false)

const VEIL_CLEAR := 0.75
const VEIL_MARGIN := 0.45
const VEIL_STOP := 1.0
const VEIL_SPEED := 5.0
const LENS_MARGIN := 1.0
const LENS_SPEED := 14.0
var _veils: Array[Dictionary] = []

func _add_veil(meshes: Array[Node]) -> void:
	var mesh := meshes[0] as MeshInstance3D
	var box := mesh.get_aabb()
	var size := box.size * mesh.global_basis.get_scale()
	var axis := size.max_axis_index()
	var reach := (size.x + size.y + size.z - size[axis]) * 0.25
	var along := mesh.global_basis[axis].normalized() * maxf(size[axis] * 0.5 - reach, 0.0)
	var mid := mesh.global_transform * box.get_center()
	_veils.append({"meshes": meshes, "from": mid - along, "to": mid + along, "reach": reach})

func _veil_material(source: Material, order: int) -> Material:
	var copy := source.duplicate() as BaseMaterial3D
	copy.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	copy.render_priority = order
	return copy

func _clear_view(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if camera == null or player == null:
		return
	var eye := camera.global_position + camera.global_basis.x * camera.h_offset
	var stop := player.global_position.move_toward(eye, VEIL_STOP)
	for veil in _veils:
		var near := Geometry3D.get_closest_points_between_segments(eye, stop, veil["from"], veil["to"])
		var gap: float = near[0].distance_to(near[1]) - veil["reach"]
		var clear := VEIL_CLEAR * (1.0 - smoothstep(0.0, VEIL_MARGIN, gap))
		var lens := eye.distance_to(Geometry3D.get_closest_point_to_segment(eye, veil["from"], veil["to"])) - float(veil["reach"])
		var gone := 1.0 - smoothstep(LENS_MARGIN * 0.4, LENS_MARGIN, lens)
		for mesh: MeshInstance3D in veil["meshes"]:
			mesh.transparency = move_toward(mesh.transparency, maxf(clear, gone), lerpf(VEIL_SPEED, LENS_SPEED, gone) * delta)

func inner_reach() -> float:
	if rope_posts:
		return 0.5 * post_scale.z + 0.15
	return -_box().position.z * piece_scale + 0.15

func _box() -> AABB:
	var probe := piece.instantiate() as Node3D
	var box := AABB()
	var first := true
	for mesh in probe.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != probe:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b := t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	probe.free()
	return box

func _width() -> float:
	var box := _box()
	return maxf(maxf(box.size.x, box.size.z) * piece_scale, 0.5)

const STONE_X := 1.27
var _post_mesh: ArrayMesh
var _rope_mat: Material
var _rope_dark: Material
var _attach := Vector2.ZERO

func _build_meshes() -> void:
	var src := piece.instantiate()
	var mesh := (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	_post_mesh = ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var mname := mesh.surface_get_material(i).resource_name
		var mat := _veil_material(mesh.surface_get_material(i), 1 if mname.contains("stone_rope") or mname.ends_with("paper") else 0)
		if mname.ends_with("paper"):
			_split_paper(arr, mat)
			continue
		var rope := mname.contains("rope")
		if mname.ends_with("rope"):
			_rope_mat = mat
		elif mname.ends_with("rope_dark"):
			_rope_dark = mat
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_painted(mat))
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var cut := 0.68 if rope else 0.5
		for t in range(0, idx.size(), 3):
			var c := (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
			if c.x < cut:
				continue
			for k in 3:
				st.set_normal(norms[idx[t + k]])
				st.add_vertex(verts[idx[t + k]] - Vector3(STONE_X, 0, 0))
		st.commit(_post_mesh)
	src.free()
	_attach = Vector2(-0.5, 0.785)

func _rope_post(spot: Vector3, next: Vector3, ang: float, nang: float) -> Node3D:
	if _post_mesh == null:
		_build_meshes()
	var part := Node3D.new()
	add_child(part)
	part.global_transform = Transform3D(Basis(Vector3.UP, ang), spot)
	var model := MeshInstance3D.new()
	model.mesh = _post_mesh
	model.scale = post_scale
	part.add_child(model)
	_add_veil([model])
	var a := part.global_transform * Vector3(-_attach.x * post_scale.x, _attach.y * post_scale.y, 0)
	var b := Transform3D(Basis(Vector3.UP, nang), next) * Vector3(_attach.x * post_scale.x, _attach.y * post_scale.y, 0)
	var sag := rope_sag
	for k in range(1, 16):
		var t := k / 16.0
		var on := a.lerp(b, t)
		sag = minf(sag, (on.y - ROPE_CLEAR - _ground(on)) / (4.0 * t * (1.0 - t)))
	sag = maxf(sag, 0.0)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var level := flat.length()
	var span := MeshInstance3D.new()
	part.add_child(span)
	span.global_transform = Transform3D(Basis(Vector3.UP, atan2(-flat.z, flat.x)), a.lerp(b, 0.5))
	var inside := span.global_transform.affine_inverse()
	span.mesh = _rope_tube(inside * a, inside * b, sag, [_blown(_rope_mat, level), _blown(_rope_dark, level)])
	var papers := MeshInstance3D.new()
	span.add_child(papers)
	var sheets := SurfaceTool.new()
	var length := a.distance_to(b)
	var longest := 0.1
	for k in _strips.size():
		var t := 0.5 + _strip_x[k] * PAPER_SCALE / length
		var top := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var stretch := minf((top.y - 0.1 - _ground(top)) / (_strip_len[k] * PAPER_SCALE), 1.0)
		if stretch < 0.55:
			continue
		sheets.append_from(_strips[k], 0, Transform3D(Basis.from_scale(Vector3(PAPER_SCALE, PAPER_SCALE * stretch, PAPER_SCALE)), inside * top))
		longest = maxf(longest, _strip_len[k] * PAPER_SCALE * stretch)
	papers.mesh = sheets.commit()
	if papers.mesh.get_surface_count() > 0:
		var look := _blown(_strips[0].surface_get_material(0), level)
		look.set_shader_parameter(&"top", Vector3(-sag, (b.y - a.y) / level, 4.0 * sag / (level * level)))
		look.set_shader_parameter(&"drop", longest)
		look.set_shader_parameter(&"flap", 0.12)
		papers.set_surface_override_material(0, look)
	_add_veil([span, papers])
	return part

func _blown(source: Material, level: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = CLOTH_LOOK
	look.render_priority = source.render_priority
	look.set_shader_parameter(&"albedo", (source as BaseMaterial3D).albedo_color)
	look.set_shader_parameter(&"flap", 0.0)
	look.set_shader_parameter(&"rope_half", level * 0.5)
	look.set_shader_parameter(&"rope_swing", 0.1)
	var paint: ShaderMaterial = PAINTS.get(source.resource_name)
	if paint != null:
		for part: StringName in [&"albedo", &"picture", &"strokes", &"stroke_size"]:
			look.set_shader_parameter(part, paint.get_shader_parameter(part))
	return look

func _painted(source: Material) -> Material:
	var paint: ShaderMaterial = PAINTS.get(source.resource_name)
	if paint == null:
		return source
	if source.resource_name.contains("stone_rope"):
		return _blown(source, 0.0)
	var look := paint.duplicate() as ShaderMaterial
	look.shader = Shader.new()
	look.shader.code = paint.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode depth_draw_always;")
	look.render_priority = source.render_priority
	return look

const CLOTH_LOOK := preload("res://assets/wind/cloth_veil.gdshader")
const PAINTS: Dictionary[String, ShaderMaterial] = {
	"rope_stone_stone": preload("res://assets/village/paint/village_stone.tres"),
	"rope_stone_dark": preload("res://assets/village/paint/village_stone_dark.tres"),
	"rope_stone_lichen": preload("res://assets/village/paint/village_stone.tres"),
	"rope_stone_rope": preload("res://assets/wind/rope_stone_rope.tres"),
	"rope_stone_rope_dark": preload("res://assets/wind/rope_stone_rope_dark.tres"),
	"rope_stone_paper": preload("res://assets/wind/rope_stone_paper.tres"),
}
const PAPER_SCALE := 1.2
const ROPE_CLEAR := 0.56

func _ground(at: Vector3) -> float:
	var terrain := get_tree().root.find_child("Terrain3D", true, false)
	var h := -INF
	if terrain != null:
		var th: float = terrain.get(&"data").get_height(at)
		if not is_nan(th):
			h = th
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0))
	if not hit.is_empty():
		h = maxf(h, hit.position.y)
	return h
var _strips: Array[ArrayMesh] = []
var _strip_x: PackedFloat32Array = []
var _strip_len: PackedFloat32Array = []

func _split_paper(arr: Array, mat: Material) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var group := range(verts.size())
	for t in range(0, idx.size(), 3):
		for k in [1, 2]:
			var r1 := _group_of(group, idx[t])
			var r2 := _group_of(group, idx[t + k])
			if r1 != r2:
				group[r2] = r1
	var tris := {}
	for t in range(0, idx.size(), 3):
		var r := _group_of(group, idx[t])
		if not tris.has(r):
			tris[r] = []
		tris[r].append(t)
	var mean := 0.0
	var tops: Array[Vector3] = []
	for r in tris:
		var low := INF
		var high := -INF
		var mid := Vector3.ZERO
		var n := 0
		for t: int in tris[r]:
			for k in 3:
				var v := verts[idx[t + k]]
				low = minf(low, v.y)
				high = maxf(high, v.y)
				mid += v
				n += 1
		mid /= n
		var anchor := Vector3(mid.x, high, mid.z)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		for t: int in tris[r]:
			for k in 3:
				st.set_normal(norms[idx[t + k]])
				if not uvs.is_empty():
					st.set_uv(uvs[idx[t + k]])
				st.add_vertex(verts[idx[t + k]] - anchor)
		_strips.append(st.commit())
		_strip_len.append(high - low)
		tops.append(anchor)
		mean += anchor.x
	mean /= tops.size()
	for p in tops:
		_strip_x.append(p.x - mean)

func _group_of(group: Array, x: int) -> int:
	while group[x] != x:
		x = group[x]
	return x

func _rope_tube(a: Vector3, b: Vector3, sag: float, looks: Array[Material]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var r := 0.13
	for strand in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(looks[strand])
		var segs := 40
		var sides := 6
		var centers: Array[Vector3] = []
		var rings: Array[PackedVector3Array] = []
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		var length := a.distance_to(b)
		for k in segs + 1:
			var t := float(k) / segs
			var c := a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
			var twist := t * length * 9.0 + strand * PI
			c += (side * cos(twist) + up * sin(twist)) * r * 0.45
			var ring := PackedVector3Array()
			for j2 in sides:
				var an := TAU * j2 / sides
				ring.append(c + (side * cos(an) + up * sin(an)) * r * 0.62)
			centers.append(c)
			rings.append(ring)
		for k in segs:
			for j2 in sides:
				var j3 := (j2 + 1) % sides
				_tri(st, rings[k][j2], rings[k + 1][j2], rings[k + 1][j3], centers[k], centers[k + 1])
				_tri(st, rings[k][j2], rings[k + 1][j3], rings[k][j3], centers[k], centers[k + 1])
		st.commit(mesh)
	return mesh

func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, c0: Vector3, c1: Vector3) -> void:
	var mid := (c0 + c1) * 0.5
	var out := ((p0 + p1 + p2) / 3.0 - mid).normalized()
	var pts := [p0, p1, p2] if (p1 - p0).cross(p2 - p0).dot(out) < 0.0 else [p0, p2, p1]
	for p: Vector3 in pts:
		var c := c0 if p.distance_to(c0) < p.distance_to(c1) else c1
		st.set_normal((p - c).normalized())
		st.add_vertex(p)

var _decal: Decal
var _runes: Decal
var _burst: MeshInstance3D
var _burst_mat: ShaderMaterial
var _vein_mat: ShaderMaterial
var _wisps: Array[GPUParticles3D] = []
var _spirits: GPUParticles3D
var _clock := 0.0
var _pulse := 0.0

const VEIN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;
uniform vec3 color : source_color;
uniform float veins = 0.0;
uniform float flash = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float n = noise(wpos * 1.6) * 0.65 + noise(wpos * 3.7) * 0.35;
	float line = 1.0 - smoothstep(0.0, 0.035, abs(n - 0.5));
	float flow = 0.55 + 0.45 * sin(TIME * 2.2 - wpos.y * 3.0 + n * 6.0);
	float a = line * flow * veins + flash;
	ALBEDO = color * a;
	ALPHA *= clamp(a, 0.0, 1.0);
}
"""

const BURST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float strength = 0.0;
uniform float rise = 0.0;
uniform float height = 7.0;
varying float y01;
void vertex() {
	y01 = VERTEX.y / height + 0.5;
}
void fragment() {
	float h = y01 / max(rise, 0.001);
	float fall = clamp(1.0 - h, 0.0, 1.0);
	float streak = 0.55 + 0.45 * sin(UV.x * 6.2831 * 37.0 + TIME * 2.0) * sin(UV.x * 6.2831 * 11.0 - TIME * 1.3);
	float a = fall * fall * strength * streak;
	ALBEDO = color * a * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

func _build_mystic() -> void:
	var reach := radius + 3.0
	var span := radius * 2.0 + 4.0
	var big := AABB(Vector3(-span, -2, -span), Vector3(span * 2.0, 12, span * 2.0))
	_decal = Decal.new()
	_decal.size = Vector3(reach * 2.0, 4.0, reach * 2.0)
	var g := Gradient.new()
	var c := Color(glow.r, glow.g, glow.b, 0.0)
	var on := Color(glow.r, glow.g, glow.b, 1.0)
	g.offsets = PackedFloat32Array([0.0, (radius - 2.2) / reach, (radius - 0.8) / reach, (radius + 0.6) / reach, (radius + 1.8) / reach, 1.0])
	g.colors = PackedColorArray([c, c, on, on, c, c])
	var size := 512
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var lit := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		Save.keep_drawing()
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var col := g.sample(minf(d, 1.0))
			img.set_pixel(x, y, col)
			lit.set_pixel(x, y, Color(col.r * col.a, col.g * col.a, col.b * col.a, col.a))
	_decal.texture_albedo = ImageTexture.create_from_image(img)
	_decal.texture_emission = ImageTexture.create_from_image(lit)
	_decal.albedo_mix = 0.12
	_decal.normal_fade = 0.6
	_decal.emission_energy = 0.0
	_decal.modulate = Color(1, 1, 1, 0)
	_decal.upper_fade = 0.2
	_decal.lower_fade = 0.2
	add_child(_decal)
	_runes = Decal.new()
	_runes.size = _decal.size
	var rune_tex := ImageTexture.create_from_image(_rune_image(reach))
	_runes.texture_albedo = rune_tex
	_runes.texture_emission = rune_tex
	_runes.albedo_mix = 0.2
	_runes.normal_fade = 0.6
	_runes.emission_energy = 0.0
	_runes.modulate = Color(1, 1, 1, 0)
	_runes.upper_fade = 0.2
	_runes.lower_fade = 0.2
	add_child(_runes)
	_vein_mat = ShaderMaterial.new()
	_vein_mat.shader = Shader.new()
	_vein_mat.shader.code = VEIN_SHADER
	_vein_mat.set_shader_parameter(&"color", Color(glow.r * 0.5 + 0.3, 1.0, glow.b * 0.5 + 0.3))
	for part in _pieces:
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = _vein_mat
	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = Shader.new()
	_burst_mat.shader.code = BURST_SHADER
	_burst_mat.set_shader_parameter(&"color", Color(glow.r * 0.6 + 0.3, 1.0, glow.b * 0.6 + 0.3))
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 7.0
	cyl.radial_segments = 96
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.material = _burst_mat
	_burst = MeshInstance3D.new()
	_burst.mesh = cyl
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.visible = false
	add_child(_burst)
	_burst.position = Vector3(0, 3.5 - 0.5, 0)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.4, 0.2, 0.6)
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.8
	pm.orbit_velocity_min = 0.12
	pm.orbit_velocity_max = 0.25
	pm.gravity = Vector3(0, 0.15, 0)
	pm.damping_min = 0.1
	pm.damping_max = 0.3
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.08
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color_ramp = ft
	var tube := TubeTrailMesh.new()
	tube.radius = 0.05
	tube.radial_steps = 6
	tube.sections = 6
	tube.section_length = 0.08
	tube.section_rings = 1
	var taper := Curve.new()
	taper.add_point(Vector2(0, 0.1))
	taper.add_point(Vector2(0.75, 0.7))
	taper.add_point(Vector2(1, 1))
	tube.curve = taper
	var tm := StandardMaterial3D.new()
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.use_particle_trails = true
	tm.disable_fog = true
	tm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	tm.distance_fade_min_distance = 1.5
	tm.distance_fade_max_distance = 4.0
	tm.albedo_color = Color(glow.r * 0.6 + 0.4, 1.0, glow.b * 0.6 + 0.4) * 1.6
	tube.material = tm
	for i in _dusts.size():
		var w := GPUParticles3D.new()
		w.process_material = pm
		w.draw_pass_1 = tube
		w.trail_enabled = true
		w.trail_lifetime = 0.6
		w.amount = 7
		w.lifetime = 3.5
		w.emitting = false
		w.visibility_aabb = big
		add_child(w)
		w.global_transform = Transform3D(Basis(Vector3.UP, TAU * i / _dusts.size()), _dusts[i].global_position)
		_wisps.append(w)
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	sp.emission_ring_axis = Vector3.UP
	sp.emission_ring_radius = radius + 0.5
	sp.emission_ring_inner_radius = radius - 1.0
	sp.emission_ring_height = 0.5
	sp.direction = Vector3.UP
	sp.spread = 10.0
	sp.initial_velocity_min = 0.2
	sp.initial_velocity_max = 0.4
	sp.gravity = Vector3(0, 0.05, 0)
	sp.turbulence_enabled = true
	sp.turbulence_noise_strength = 0.05
	sp.turbulence_noise_scale = 6.0
	sp.color_ramp = ft
	var orb := QuadMesh.new()
	orb.size = Vector2(0.7, 0.7)
	var om := StandardMaterial3D.new()
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.vertex_color_use_as_albedo = true
	om.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	om.disable_fog = true
	om.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	om.distance_fade_min_distance = 0.8
	om.distance_fade_max_distance = 2.6
	om.albedo_color = Color(glow.r * 0.6 + 0.4, 1.0, glow.b * 0.6 + 0.4) * 1.3
	om.albedo_texture = _soft_dot()
	orb.material = om
	_spirits = GPUParticles3D.new()
	_spirits.process_material = sp
	_spirits.draw_pass_1 = orb
	_spirits.amount = 12
	_spirits.lifetime = 5.0
	_spirits.emitting = false
	_spirits.visibility_aabb = AABB(Vector3(-reach, -2, -reach), Vector3(reach * 2.0, 12, reach * 2.0))
	add_child(_spirits)

func _soft_dot() -> Texture2D:
	var size := 64
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		Save.keep_drawing()
		for x in size:
			var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (0.6 + 0.4 * clampf(1.0 - d * 3.0, 0.0, 1.0) * 2.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _rune_image(reach: float) -> Image:
	var size := 1024
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var col := Color(glow.r * 0.4 + 0.5, 1.0, glow.b * 0.4 + 0.5, 1.0)
	var px := size / (reach * 2.0)
	var mid := radius - 2.9
	for edge in [mid - 0.75, mid + 0.75]:
		var steps := int(TAU * edge * px * 2.0)
		for k in steps:
			var a := TAU * k / steps
			_dot(img, Vector2(sin(a), cos(a)) * edge, px, col, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var count := int(TAU * mid / 1.5)
	var grid: Array[Vector2] = []
	for gy in 3:
		for gx in 3:
			grid.append(Vector2((gx - 1) * 0.2, (gy - 1) * 0.3))
	for r in count:
		var a := TAU * r / count
		var t := Vector2(cos(a), -sin(a))
		var n := Vector2(sin(a), cos(a))
		var center := n * mid
		var lines: Array = [[1, 7]]
		for k in rng.randi_range(2, 3):
			var p := rng.randi_range(0, 8)
			var q := rng.randi_range(0, 8)
			if p != q:
				lines.append([p, q])
		for l in lines:
			var p0: Vector2 = grid[l[0]]
			var p1: Vector2 = grid[l[1]]
			var w0 := center + t * p0.x + n * p0.y
			var w1 := center + t * p1.x + n * p1.y
			var steps := int(w0.distance_to(w1) * px * 2.0) + 1
			for k in steps + 1:
				_dot(img, w0.lerp(w1, float(k) / steps), px, col, 1)
	return img

func _dot(img: Image, at: Vector2, px: float, col: Color, r: int) -> void:
	var c := Vector2i(int(img.get_width() * 0.5 + at.x * px), int(img.get_height() * 0.5 + at.y * px))
	img.fill_rect(Rect2i(c.x - r, c.y - r, r * 2 + 1, r * 2 + 1), col)

func _shader_tween(tw: Tween, mat: ShaderMaterial, param: StringName, from: float, to: float, time: float) -> void:
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(param, v), from, to, time)

func _mystic_flash(up: bool) -> void:
	var tw := _tween()
	tw.tween_property(_decal, ^"modulate:a", 0.8, 0.15)
	tw.parallel().tween_property(_decal, ^"emission_energy", 1.0, 0.15)
	_burst.visible = true
	var bt := _tween()
	_shader_tween(bt, _burst_mat, &"rise", 0.0, 1.0, 0.25)
	_shader_tween(bt.parallel(), _burst_mat, &"strength", 1.6 if up else 0.8, 0.0, 0.9 if up else 0.7)
	bt.tween_callback(func() -> void: _burst.visible = false)
	var ft := _tween()
	_shader_tween(ft, _vein_mat, &"flash", 0.9 if up else 0.5, 0.0, 0.7)
	if up:
		for w in _wisps:
			w.emitting = true
		_spirits.emitting = true
		tw.tween_property(_decal, ^"emission_energy", 0.35, 1.2)
		tw.parallel().tween_property(self, ^"_pulse", 1.0, 1.2)
		var rt := _tween()
		rt.tween_interval(0.3)
		rt.tween_property(_runes, ^"modulate:a", 0.9, 1.0)
		var vt := _tween()
		vt.tween_interval(0.4)
		_shader_tween(vt, _vein_mat, &"veins", 0.0, 1.0, 1.5)
	else:
		_pulse = 0.0
		_tween().tween_interval(1.0).finished.connect(func() -> void:
			if not _up:
				for w in _wisps:
					w.emitting = false
				_spirits.emitting = false)
		tw.tween_property(_decal, ^"emission_energy", 0.0, 1.4)
		tw.parallel().tween_property(_decal, ^"modulate:a", 0.0, 1.4)
		var rt := _tween()
		rt.tween_property(_runes, ^"modulate:a", 0.0, 0.8)
		rt.parallel().tween_property(_runes, ^"emission_energy", 0.0, 0.8)
		var vt := _tween()
		_shader_tween(vt, _vein_mat, &"veins", float(_vein_mat.get_shader_parameter(&"veins")), 0.0, 0.6)

func _process(delta: float) -> void:
	if _up:
		_clear_view(delta)
	if _runes != null and _runes.modulate.a > 0.0:
		_runes.rotate_y(delta * 0.06)
	if _pulse <= 0.0:
		return
	_clock += delta
	var wave := 0.5 + 0.5 * sin(_clock * 1.6)
	_decal.emission_energy = lerpf(_decal.emission_energy, 0.25 + 0.2 * wave, _pulse * 0.1)
	_runes.emission_energy = lerpf(_runes.emission_energy, 0.5 + 0.4 * wave, _pulse * 0.1)
	for i in _lights.size():
		_lights[i].light_energy = lerpf(_lights[i].light_energy, 0.5 + 0.6 * (0.5 + 0.5 * sin(_clock * 1.6 + i * 0.7)), _pulse * 0.1)

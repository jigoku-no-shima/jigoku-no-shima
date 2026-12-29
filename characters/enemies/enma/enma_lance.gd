extends Node3D

const LOOK := preload("res://characters/enemies/enma/enma_lance.gdshader")
const Flames := preload("res://characters/enemies/enma/enma_flames.gd")
const Sparks := preload("res://characters/enemies/enma/enma_sparks.gd")
const LONG := 7.4
const FLASH := 0.28
const PICTURE := 256
const CRACK := 4.6

static var _crack: Texture2D


static func strike(parent: Node, hand: Vector3, tip: Vector3) -> void:
	var lance: Node3D = new()
	parent.add_child(lance)
	lance._pierce(hand, tip)


func _pierce(hand: Vector3, tip: Vector3) -> void:
	var way := (tip - hand).normalized()
	global_transform = Transform3D(Basis.looking_at(way), tip - way * LONG * 0.42)
	var look := ShaderMaterial.new()
	look.shader = LOOK
	look.set_shader_parameter(&"age", 0.0)
	var card := QuadMesh.new()
	card.size = Vector2(1.5, LONG)
	card.material = look
	for turn: float in [0.0, PI / 2.0]:
		var streak := MeshInstance3D.new()
		streak.mesh = card
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.layers = EnmaBoss.BODY_LAYER
		streak.basis = Basis(Vector3.FORWARD, turn) * Basis(Vector3.RIGHT, -PI / 2.0)
		add_child(streak)
	create_tween().tween_property(look, ^"shader_parameter/age", 1.0, FLASH).from(0.0)
	var ground := Vector3(tip.x, tip.y, tip.z)
	GroundBurst.spawn(get_parent(), ground, 1.1, 0.0, 1.7).to_stone(EnmaBoss.ASH, EnmaBoss.ROCK)
	Sparks.burst(get_parent(), ground + Vector3.UP * 0.3, 46, Vector2(4.0, 11.0), 0.3)
	var spots: Array[Vector3] = []
	for i in 7:
		spots.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 7.0) * randf_range(0.2, 0.9))
	Flames.spawn(get_parent(), ground, spots, Vector2(0.6, 1.3), 0.35, 2.4).set(&"rise", 0.06)
	_split(ground, way)
	create_tween().tween_callback(queue_free).set_delay(4.0)


func _split(at: Vector3, way: Vector3) -> void:
	if _crack == null:
		_crack = _paint()
	var mark := Decal.new()
	add_child(mark)
	mark.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at)
	mark.size = Vector3(CRACK, 1.2, CRACK)
	mark.texture_albedo = _crack
	mark.texture_emission = _crack
	mark.modulate = Color(0.95, 0.24, 0.05)
	mark.emission_energy = 4.0
	mark.cull_mask &= ~EnmaBoss.BODY_LAYER
	var tween := mark.create_tween()
	tween.tween_property(mark, ^"emission_energy", 0.0, 1.1).set_delay(0.25)
	tween.parallel().tween_property(mark, ^"modulate", Color(0.03, 0.02, 0.02), 1.1).set_delay(0.25)
	tween.tween_property(mark, ^"modulate:a", 0.0, 0.8).set_delay(1.2)


static func _paint() -> Texture2D:
	var chance := RandomNumberGenerator.new()
	chance.seed = 7
	var image := Image.create(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for i in 9:
		var turn := TAU * i / 9.0 + chance.randf_range(-0.2, 0.2)
		var at := Vector2.ONE * PICTURE / 2.0
		var long := chance.randf_range(0.5, 0.92) * PICTURE / 2.0
		var gone := 0.0
		while gone < long:
			turn += chance.randf_range(-0.5, 0.5)
			var step := chance.randf_range(7.0, 15.0)
			for k in int(step * 2.0):
				var wide := lerpf(4.6, 0.5, (gone + k * 0.5) / long)
				var spot := at + Vector2.from_angle(turn) * k * 0.5
				for y in range(floori(spot.y - wide), ceili(spot.y + wide) + 1):
					for x in range(floori(spot.x - wide), ceili(spot.x + wide) + 1):
						var part := clampf(wide - Vector2(x, y).distance_to(spot) + 0.5, 0.0, 1.0)
						if part > 0.0 and Rect2i(0, 0, PICTURE, PICTURE).has_point(Vector2i(x, y)):
							part = maxf(part, image.get_pixel(x, y).a)
							image.set_pixel(x, y, Color(part, part, part, part))
			at += Vector2.from_angle(turn) * step
			gone += step
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

extends Decal

const PICTURE := 128
const BARS: Array[Array] = [[0.0, 0.5, 0.62, 0.09], [0.0, -0.5, 0.62, 0.09], [0.0, 0.0, 0.3, 0.11], [-0.53, 0.0, 0.1, 0.36], [0.53, 0.0, 0.1, 0.36], [0.0, 0.26, 0.08, 0.2], [0.0, -0.26, 0.08, 0.2]]

static var _picture: Texture2D

static func press(parent: Node, place: Transform3D, width: float, glow: float, stay: float) -> Decal:
	var seal: Decal = new()
	parent.add_child(seal)
	seal.global_transform = place
	seal.size = Vector3(width, 1.6, width)
	if _picture == null:
		_picture = _paint()
	seal.texture_albedo = _picture
	seal.texture_emission = _picture
	seal.modulate = Color(0.9, 0.16, 0.05)
	seal.emission_energy = 3.0
	seal.cull_mask &= ~EnmaBoss.BODY_LAYER
	var tween := seal.create_tween()
	tween.tween_interval(glow)
	tween.tween_property(seal, ^"emission_energy", 0.0, 0.3)
	tween.parallel().tween_property(seal, ^"modulate", Color(0.03, 0.02, 0.02), 0.3)
	tween.tween_interval(maxf(stay - glow - 0.8, 0.0))
	tween.tween_property(seal, ^"modulate:a", 0.0, 0.5)
	tween.tween_callback(seal.queue_free)
	return seal

static func _paint() -> Texture2D:
	var image := Image.create(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	for y in PICTURE:
		for x in PICTURE:
			var at := (Vector2(x + 0.5, y + 0.5) / PICTURE - Vector2.ONE * 0.5) * 2.0
			var rim := maxf(absf(at.x), absf(at.y))
			var on := rim > 0.8 and rim < 0.96
			for bar in BARS:
				on = on or (absf(at.x - bar[0]) < bar[2] and absf(at.y - bar[1]) < bar[3])
			image.set_pixel(x, y, Color.WHITE if on else Color(0.0, 0.0, 0.0, 0.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

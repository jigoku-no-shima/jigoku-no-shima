extends Camera3D

const MELT := 0.35
const OVER_ALL := 90

var _eye: Camera3D
var _boss: GozuBoss
var _player: Player
var _scene: Cutscene
var _spots: Array[Array] = []
var _keys: Array[Array] = []
var _seconds := 0.0
var _time := 0.0
var _shake := 0.0
var _stage: Node

## The spots are where the eye is and the keys what it looks at, each with its time. Spots end with the lens
static func follow(boss: GozuBoss, spots: Array[Array], keys: Array[Array], seconds: float, stage: Node) -> Camera3D:
	var watch: Camera3D = new()
	watch._boss = boss
	watch._player = boss.get_player()
	watch._eye = watch._player.camera
	watch._spots = spots
	watch._keys = keys
	watch._seconds = seconds
	watch._stage = stage
	boss.get_parent().add_child(watch)
	return watch

func _ready() -> void:
	process_priority = 20
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	near = _eye.near
	far = _eye.far
	cull_mask = _eye.cull_mask
	environment = _eye.environment
	attributes = _eye.attributes
	_player.is_talking = true
	_player.state_machine.change_state(&"Talk")
	_player.hurtbox.spare(_seconds + 0.5)
	_scene = get_tree().get_first_node_in_group(Cutscene.GROUP) as Cutscene
	if _scene != null:
		_scene._hide_ui()
	_melt()
	_place()
	make_current()

## The picture melts into the next view of the same scene
func show_next(spots: Array[Array], keys: Array[Array], seconds: float) -> void:
	_melt()
	_spots = spots
	_keys = keys
	_seconds = seconds
	_time = 0.0
	_place()

func _melt() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.layer = OVER_ALL
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(picture)
	_boss.get_parent().add_child(layer)
	var tween := layer.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(picture, ^"modulate:a", 0.0, MELT).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(layer.queue_free)

func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)

func _process(delta: float) -> void:
	_time += delta
	if _time >= _seconds or not is_instance_valid(_eye):
		end()
		return
	_shake = move_toward(_shake, 0.0, delta * 0.35)
	_place()

func _place() -> void:
	global_transform = Transform3D(Basis.IDENTITY, _along(_spots)).looking_at(_along(_keys))
	fov = _along(_spots, 2)
	v_offset = randf_range(-1.0, 1.0) * _shake

func _along(keys: Array[Array], what: int = 1) -> Variant:
	for i in range(1, keys.size()):
		if _time <= keys[i][0]:
			return lerp(keys[i - 1][what], keys[i][what], smoothstep(keys[i - 1][0], keys[i][0], _time))
	return keys[-1][what]

func end() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_stage):
		if is_inside_tree() and _player.is_alive():
			_melt()
		_stage.bring_back()
	if current and is_instance_valid(_eye):
		_eye.make_current()
	if is_instance_valid(_player) and _player.is_talking:
		_player.is_talking = false
		if _player.is_alive():
			_player.state_machine.change_state(&"Idle")
	if is_instance_valid(_scene):
		_scene._restore_ui()
	queue_free()

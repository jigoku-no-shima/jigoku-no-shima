extends StaticBody3D

const Act := preload("res://levels/map/secrets/act.gd")
const Fx := preload("res://characters/enemies/onibi/spirit_fx.gd")
const GOLD := Color(1.0, 0.62, 0.22)
const PALE := Color(1.0, 0.9, 0.66)
const GIFT := &"rice_ball"
const STAND_OFF := 0.95
const TAKE_OUT := 0.22
const GLOW_SECONDS := 1.6
const BRIGHT := 1.5
const LEFT_GLOW := 0.35

@export var statue_id: StringName = &""
@export var interact_prompt: String = "Press {key} to leave a rice ball"
@export var place_sound: AudioStream
@export var clap_sound: AudioStream
@export var glow_sound: AudioStream

@onready var _rice_ball: Node3D = $RiceBall
@onready var _light: OmniLight3D = $Light
@onready var _rest: Transform3D = _rice_ball.transform

var _player: Player
var _act: Act
var _carried := false
var _given := false


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.offerings_loaded.connect(_show_offering)
	_show_offering()


func is_interactable() -> bool:
	return _act == null and _player != null and not _player.has_offered_at(statue_id)


func start_dialogue(player: Player) -> void:
	if not Inventory.has(GIFT):
		Missions.notify("", "The little dish is empty. A rice ball would fit in it.")
		return
	var out := global_basis.z.normalized()
	_given = false
	_act = Act.start(self, player, &"bow", global_position + out * STAND_OFF, -out, 62.0, 1.75, 0.5, Vector3(0.0, 0.42, -0.45))
	_act.after(&"down", -TAKE_OUT, _take_out)
	_act.at(&"set", _set_down)
	_act.at(&"clap", Act.sound.bind(self, clap_sound, global_position + out * STAND_OFF))
	_act.at(&"bow", _glow)
	_act.ended.connect(_on_ended)


func _take_out() -> void:
	_carried = true
	_rice_ball.top_level = true
	_rice_ball.show()


func _set_down() -> void:
	if not Inventory.remove(GIFT, 1):
		_act.stop()
		return
	_given = true
	_let_go_of_it()
	_player.leave_offering(statue_id)
	Act.sound(self, place_sound, _rice_ball.global_position)


func _process(_delta: float) -> void:
	if _carried and _act != null:
		_rice_ball.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y + _rest.basis.get_euler().y).scaled(_rest.basis.get_scale()), _act.hand().lerp(_act.hand(true), 0.5) + Vector3.DOWN * 0.03)


func _let_go_of_it() -> void:
	_carried = false
	_rice_ball.top_level = false
	_rice_ball.transform = _rest


func _on_ended(whole: bool) -> void:
	_act = null
	if _carried:
		_let_go_of_it()
	if not _given:
		_show_offering()
	elif not whole and _light.light_energy < LEFT_GLOW:
		_glow()


func _show_offering() -> void:
	var given := _player != null and _player.has_offered_at(statue_id)
	_rice_ball.visible = given
	_light.light_energy = LEFT_GLOW if given else 0.0


func _glow() -> void:
	Act.sound(self, glow_sound, global_position + Vector3.UP)
	get_tree().call_group(&"hud", &"announce", "Max health +%d" % roundi(Player.OFFERING_HEALTH))
	_rise()
	var tween := create_tween()
	tween.tween_property(_light, ^"light_energy", BRIGHT, GLOW_SECONDS * 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_light, ^"light_energy", LEFT_GLOW, GLOW_SECONDS).set_trans(Tween.TRANS_SINE)


func _rise() -> void:
	var motes: GPUParticles3D = Fx.wisps(34, 2.2, 0.075, 0.3)
	var fade: Gradient = ((motes.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient
	fade.set_color(0, Color(PALE, 0.8))
	fade.set_color(1, Color(GOLD, 0.6))
	fade.set_color(2, Color(GOLD, 0.0))
	motes.one_shot = true
	motes.explosiveness = 0.5
	motes.position = _rest.origin
	motes.finished.connect(motes.queue_free)
	add_child(motes)

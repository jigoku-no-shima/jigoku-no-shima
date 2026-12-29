extends StaticBody3D

const Act := preload("res://levels/map/mallet_act.gd")
const LiftPose := preload("res://characters/player/lift_pose.gd")
const WaterFx := preload("res://systems/combat/water_fx.gd")
const Dirt := preload("res://levels/map/secrets/dirt.gd")
const WOOD := preload("res://assets/sfx/secrets/wood_hit.tres")
const CLOTH := preload("res://assets/sfx/life/cloth.tres")
const MISSION := &"foul_water"
const FULL_TEXT := "Your inventory is full. Make room for the %s, then come back."
const FROM_HANDLE := 0.275
const DRUM := 0.475
const FLOOR := 0.67
const BOARDS := Color(0.5, 0.4, 0.3)
const HAND_OVER := 0.12
const GOLD := Color(1.0, 0.86, 0.5)

@export var spot_id: StringName = &"wooden_mallet"
@export var takeable_from: int = 2
@export var interact_prompt: String = "Press {key} to take the mallet"

@export_group("Sound")
@export var tug_sound: AudioStream
@export var lift_sound: AudioStream

@onready var _model: Node3D = $Model
@onready var _rest: Transform3D = _model.transform

var _act: Act
var _put_away: Array[StringName] = []
var _taken := false
var _busy := false


func _ready() -> void:
	add_to_group(&"mission_spot")
	Save.register("bathhouse_mallet", self)
	Missions.changed.connect(_show)
	Inventory.changed.connect(_show)
	_show()


func is_interactable() -> bool:
	return _is_here() and not _busy and Missions.step_number(MISSION) >= takeable_from


func start_dialogue(player: Player) -> void:
	if not Inventory.can_add(spot_id, 1):
		Missions.notify("", FULL_TEXT % Items.get_item(spot_id).display_name)
		return
	_busy = true
	_put_away.clear()
	for slot: StringName in [&"right_hand", &"left_hand", &"both_hands"]:
		var held := player.equipment.get_equipped(slot)
		if held != null:
			_put_away.append(held.id)
	player.free_hands()
	_model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := -_model.global_basis.y
	_act = Act.lift(self, player, _model, atan2(out.x, out.z), _model.to_global(Vector3.UP * LiftPose.MIDDLE), FROM_HANDLE, _floor().y)
	_act.ended.connect(_on_ended.bind(player))
	for plant in LiftPose.STEPS_OUT + LiftPose.STEPS_BACK:
		_act.beat(plant.y, player.play_plant_sound)
	_act.beat(1.0, _strain.bind(0.25))
	_act.beat(1.82, _strain.bind(0.4))
	_act.beat(2.62, _strain.bind(0.5))
	_act.beat(LiftPose.LOOSE, _come_loose.bind(player))
	_act.beat(LiftPose.THUD, _thud)
	_act.beat(LiftPose.SHOULDERED, _land.bind(player))


func _strain(strength: float) -> void:
	Act.sound(self, tug_sound, _drum())
	Dirt.puff(self, _floor(), 0.12, strength, BOARDS, 0.16)
	_act.kick(strength * 0.5)


func _come_loose(player: Player) -> void:
	if not Inventory.add(spot_id, 1):
		_act.stop()
		return
	_taken = true
	hold(player, spot_id)
	_act._show_held(false)
	Act.sound(self, lift_sound, _drum())
	Dirt.puff(self, _floor(), 0.14, 1.0, BOARDS, 0.24)
	_act.kick(0.6)


func _thud() -> void:
	Act.sound(self, WOOD, _drum(), 0.7)
	Dirt.puff(self, _floor(), 0.12, 0.5, BOARDS, 0.2)
	_act.kick(0.4)


func _land(player: Player) -> void:
	Act.sound(self, CLOTH, _model.global_position)
	Act.sound(self, WOOD, _model.global_position, 0.85)
	_act.kick(0.3)
	_shine(player)


func _drum() -> Vector3:
	return _model.to_global(Vector3.UP * DRUM)


func _floor() -> Vector3:
	return Vector3(_drum().x, global_position.y - FLOOR, _drum().z)


func _shine(player: Player) -> void:
	var shine := WaterFx.glints(Vector3(0.4, 0.3, 0.4), 22, GOLD, 0.09)
	player.add_child(shine)
	shine.position = Vector3.UP * 1.45
	shine.finished.connect(shine.queue_free)
	shine.restart()


func _on_ended(_whole: bool, player: Player) -> void:
	_busy = false
	_act = null
	var last := _model.global_transform
	if not _taken or Inventory.count(spot_id) == 0:
		create_tween().tween_property(_model, ^"transform", _rest, HAND_OVER)
		for id in _put_away:
			hold(player, id)
		return
	var held := player.equipment.weapon_model()
	if held != null:
		held.global_transform = last
		held.create_tween().tween_property(held, ^"transform", Transform3D.IDENTITY, HAND_OVER)
	_model.transform = _rest
	_show()
	Missions.obtained(Items.get_item(spot_id))


static func hold(player: Player, id: StringName) -> void:
	if player.is_holding():
		player.drop_held_item()
	if player.equipment.is_equipped(Items.get_item(id) as EquipmentData):
		return
	for i in Inventory.capacity():
		if Inventory.slot(i).get("id") == id:
			Inventory.mark_equipped(i)
			break
	player.equip(id)


func _is_here() -> bool:
	if Inventory.count(spot_id) > 0:
		return false
	return MISSION in Missions.active() or (Missions.is_done(MISSION) and not _taken)


func _show() -> void:
	visible = _is_here() or _busy


func save_state() -> Dictionary:
	return {"taken": _taken}


func load_state(data: Dictionary) -> void:
	_taken = data.get("taken", false) == true
	_show()

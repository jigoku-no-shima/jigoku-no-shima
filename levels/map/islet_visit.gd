extends Area3D

const MISSION := &"the_boat"
const ARRIVED_STEP := 3
const GIFT_STEP := 4
const TOY_BOAT := &"toy_boat"

@export var fisherman: NPC
@export var fisherman_spot: Marker3D
@export var toy_boat: Node3D

var _home: Transform3D

func _ready() -> void:
	_home = fisherman.global_transform
	body_exited.connect(_on_body_exited, CONNECT_DEFERRED)
	Missions.changed.connect(_match_mission, CONNECT_DEFERRED)
	_match_mission.call_deferred()

func _match_mission() -> void:
	var step := Missions.step_number(MISSION)
	toy_boat.visible = step > GIFT_STEP
	if step >= ARRIVED_STEP and not Missions.is_done(MISSION):
		_move_fisherman(fisherman_spot.global_transform)
	if step == GIFT_STEP and Inventory.count(TOY_BOAT) == 0:
		Inventory.add(TOY_BOAT, 1)
		Missions.obtained(Items.get_item(TOY_BOAT))

func _on_body_exited(body: Node3D) -> void:
	if body is Player and is_inside_tree() and Missions.is_done(MISSION):
		_move_fisherman(_home)

func _move_fisherman(to: Transform3D) -> void:
	if fisherman.home_position.is_equal_approx(to.origin):
		return
	fisherman.global_transform = to
	fisherman.home_position = to.origin
	fisherman.home_yaw = to.basis.get_euler().y
	fisherman.velocity = Vector3.ZERO
	fisherman.state_machine.change_state(&"Idle")

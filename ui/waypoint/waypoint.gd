extends CanvasLayer

const SafeZone := preload("res://characters/enemies/safe_zone.gd")

const NEAR := 4.0
const FADE := 2.0
const ALPHA := 0.85
const EDGE := 32.0
const RADIUS := 7.0
const ARROW := 10.0
const LIFT := 0.6
const FALLBACK_LIFT := 2.0
const LABEL_GAP := 20.0
const REPICK_TIME := 1.0
const SPOT_GROUP := &"mission_spot"

@onready var _marker: Control = $Marker
@onready var _distance: Label = $Distance

var _player: Player
var _target: Node3D
var _anchor: Node3D
var _lift := 0.0
var _alpha := 0.0
var _on_screen := false
var _spot := Vector2.ZERO
var _angle := 0.0
var _repick_wait := REPICK_TIME

func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_marker.draw.connect(_draw_marker)
	Missions.changed.connect(_resolve, CONNECT_DEFERRED)
	Missions.tracked_changed.connect(_resolve, CONNECT_DEFERRED)
	_resolve.call_deferred()

func target() -> Node3D:
	return _target if is_instance_valid(_target) else null

func shows_marker() -> bool:
	return _marker.visible and _on_screen

func shows_arrow() -> bool:
	return _marker.visible and not _on_screen

func find_target(step: MissionStep) -> Node3D:
	if step == null:
		return null
	match step.kind:
		MissionStep.Kind.TALK:
			if not step.everyone.is_empty():
				return _nearest(get_tree().get_nodes_in_group(NPC.GROUP).filter(func(node: Node) -> bool:
					return node.npc_id in step.everyone and Missions.waits_for(node.npc_id) != &""))
			var npc := _npc(step.target)
			if npc != null:
				return npc
			var enemy := _enemy(&"enemy_id", step.target)
			return enemy if enemy != null else _open_spot(step.target)
		MissionStep.Kind.GIVE:
			return _npc(step.target)
		MissionStep.Kind.DEFEAT:
			return _enemy(&"enemy_id", step.target)
		MissionStep.Kind.GO_TO:
			return _area(step.target)
		MissionStep.Kind.ESCORT:
			if step.destination != &"":
				return _area(step.destination)
			return get_tree().get_first_node_in_group(SafeZone.GROUP) as Node3D
		MissionStep.Kind.PICK_UP:
			var item := _carry_item(step.target)
			if item != null:
				return item
			var dropper := _enemy(&"drop_item_id", step.target)
			return dropper if dropper != null else _open_spot(step.target)
	return null

func _resolve() -> void:
	_repick_wait = REPICK_TIME
	_target = find_target(Missions.current_step(Missions.tracked()))
	_anchor = _target
	_lift = FALLBACK_LIFT
	if _target == null:
		return
	for child in _target.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape != null:
			_anchor = shape
			_lift = 0.0 if _target is Area3D else shape.shape.get_debug_mesh().get_aabb().end.y * shape.global_basis.get_scale().y + LIFT
			return

func _npc(id: StringName) -> NPC:
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		if (node as NPC).npc_id == id:
			return node
	return null

func _enemy(property: StringName, id: StringName) -> Node3D:
	return _nearest(get_tree().get_nodes_in_group(LockOnComponent.GROUP).filter(func(node: Node) -> bool:
		return node.get(property) == id and node.has_method(&"is_alive") and node.is_alive()))

func _open_spot(id: StringName) -> Node3D:
	return _nearest(get_tree().get_nodes_in_group(SPOT_GROUP).filter(func(node: Node) -> bool:
		return node.get(&"spot_id") == id and node.is_interactable()))

func _nearest(nodes: Array[Node]) -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for node: Node3D in nodes:
		var distance := _player.global_position.distance_squared_to(node.global_position) if _player != null else 0.0
		if distance < best_distance:
			best = node
			best_distance = distance
	return best

func _area(id: StringName) -> MissionArea:
	for node in get_tree().get_nodes_in_group(MissionArea.GROUP):
		if (node as MissionArea).area_id == id:
			return node
	return null

func _carry_item(id: StringName) -> CarryItem:
	for node in get_tree().get_nodes_in_group(CarryItem.GROUP):
		var item := node as CarryItem
		if item.item_id == id and not item.is_held:
			return item
	return null

func _process(delta: float) -> void:
	_repick_wait -= delta
	if _repick_wait <= 0.0:
		_resolve()
	var camera := get_viewport().get_camera_3d()
	_alpha = 0.0
	if _can_show(camera):
		var metres := _player.global_position.distance_to(_anchor.global_position)
		_alpha = ALPHA * clampf((metres - NEAR) / FADE, 0.0, 1.0)
		_place(camera, _anchor.global_position + Vector3.UP * _lift, metres)
	_marker.visible = _alpha > 0.0
	_distance.visible = _marker.visible
	_marker.queue_redraw()

func _can_show(camera: Camera3D) -> bool:
	return Settings.get_waypoint() and is_instance_valid(_target) and is_instance_valid(_anchor) \
		and _player != null and camera == _player.camera and _player.is_alive() \
		and not get_tree().paused and not Dialogue.active

func _place(camera: Camera3D, point: Vector3, metres: float) -> void:
	var rect := Rect2(Vector2.ZERO, _marker.size).grow(-EDGE)
	_spot = camera.unproject_position(point)
	_on_screen = not camera.is_position_behind(point) and rect.has_point(_spot)
	_distance.text = "%d m" % roundi(metres)
	_distance.modulate.a = _alpha
	if _on_screen:
		_distance.position = _spot + Vector2(0, -LABEL_GAP if _target is Enemy else LABEL_GAP) - _distance.size / 2.0
		return
	var local := camera.global_transform.affine_inverse() * point
	var dir := Vector2(local.x, -local.y)
	if dir.length_squared() < 0.0001:
		dir = Vector2.DOWN
	var half := rect.size / 2.0
	_spot = rect.get_center() + dir * minf(half.x / maxf(absf(dir.x), 0.0001), half.y / maxf(absf(dir.y), 0.0001))
	_angle = dir.angle()
	_distance.position = _spot - dir.normalized() * LABEL_GAP - _distance.size / 2.0

func _draw_marker() -> void:
	var tint := Color(1, 1, 1, _alpha)
	var shade := Color(TrackerMark.SHADOW, TrackerMark.SHADOW.a * _alpha)
	if _on_screen:
		_marker.draw_colored_polygon(StepMarker.diamond(_spot + Vector2(0, 1), RADIUS + 1.5), shade)
		_marker.draw_polyline(StepMarker.diamond(_spot, RADIUS), tint, 1.25, true)
		return
	var arrow := PackedVector2Array([Vector2(ARROW, 0), Vector2(-ARROW * 0.6, ARROW * 0.7), Vector2(-ARROW * 0.6, -ARROW * 0.7)])
	_marker.draw_colored_polygon(Transform2D(_angle, Vector2(1.25, 1.25), 0.0, _spot + Vector2(0, 1)) * arrow, shade)
	_marker.draw_colored_polygon(Transform2D(_angle, _spot) * arrow, tint)

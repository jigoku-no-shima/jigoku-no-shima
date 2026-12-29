## The Gate Seal on the hero's back, from the moment he has it until it sits in the gate
extends BoneAttachment3D

const SEAL := preload("res://assets/summit/gate_seal_hung.tscn")
const ITEM := &"gate_seal"
const SIZE := 0.64
const THIN := 0.65
const PLACE := Vector3(0.0, 0.19, -0.14)
const ON_ARMOR := Vector3(0.0, 0.0, -0.004)
const TASSEL_IN := Vector3(-0.09, 0.0, 0.013)
const STRAP: Array[Vector3] = [Vector3(0.125, 0.1172, -0.0016), Vector3(0.1297, 0.1719, -0.0109), Vector3(0.1203, 0.2266, -0.0203), Vector3(0.1, 0.2687, -0.0422), Vector3(0.0781, 0.3016, -0.0797), Vector3(0.0625, 0.3234, -0.1406)]
const STRAP_WIDE := 0.0095
const STRAP_PARTS := 3

var disc: Node3D
## 0 when it is tucked away
var cord := 1.0: set = _set_cord
## Keeps the scarf flat while the seal is drawn out from under it
var still_under := false: set = _set_still_under


func _init() -> void:
	name = &"WornSeal"
	bone_name = "body"


func _ready() -> void:
	var seal := SEAL.instantiate() as Node3D
	add_child(seal)
	seal.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SIZE), PLACE)
	disc = seal.get_node(^"Seal")
	disc.scale.z = THIN
	for part: Node3D in [seal.get_node(^"Knot"), seal.get_node(^"Cord"), seal.get_node(^"Band"), seal.get_node(^"Tassel")]:
		part.position += TASSEL_IN
	_hang(seal)
	disc.visibility_changed.connect(_press_scarf)
	Inventory.changed.connect(_show)
	(get_node(^"../../../EquipmentComponent") as EquipmentComponent).equipment_changed.connect(_make_room)
	_show()
	_press_scarf()


func _hang(seal: Node3D) -> void:
	var tool := SurfaceTool.new()
	for side: float in [-1.0, 1.0]:
		var spots: Array[Vector3] = []
		var last := STRAP.size() - 1
		for i in last * STRAP_PARTS + 1:
			var part := float(i) / STRAP_PARTS
			var stop := mini(floori(part), last - 1)
			var spot := STRAP[stop].cubic_interpolate(STRAP[stop + 1], STRAP[maxi(stop - 1, 0)], STRAP[mini(stop + 2, last)], part - stop)
			spots.append(spot * Vector3(side, 1.0, 1.0))
		for i in spots.size() - 1:
			var way := spots[i + 1] - spots[i]
			var shape := CapsuleMesh.new()
			shape.radius = STRAP_WIDE
			shape.height = way.length() + STRAP_WIDE * 2.0
			shape.radial_segments = 10
			shape.rings = 3
			tool.append_from(shape, 0, Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), (spots[i] + spots[i + 1]) * 0.5))
	var straps := MeshInstance3D.new()
	straps.mesh = tool.commit()
	straps.material_override = ((seal.get_node(^"Loop") as MeshInstance3D).mesh as PrimitiveMesh).material
	seal.add_child(straps)


func _set_cord(amount: float) -> void:
	cord = amount
	for part: Node3D in disc.get_parent().get_children():
		if part != disc:
			part.scale = Vector3.ONE * maxf(amount, 0.001)
			part.visible = amount > 0.0


func _set_still_under(on: bool) -> void:
	still_under = on
	_press_scarf()


func _show() -> void:
	visible = Inventory.count(ITEM) > 0


func _make_room(slot: StringName, item: EquipmentData) -> void:
	if slot == &"chest":
		(disc.get_parent() as Node3D).position = PLACE + (ON_ARMOR if item != null else Vector3.ZERO)


func _press_scarf() -> void:
	(get_node(^"../Scarf") as Scarf).pressed = still_under or disc.is_visible_in_tree()

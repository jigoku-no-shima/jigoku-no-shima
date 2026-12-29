## The hero as he stands in the inventory: his own body and moves, but no controls, no sounds and no save
extends Player

const BODY := "res://characters/player/character_1.tscn"
const TURN := 0.35
const AT_REST: Array[NodePath] = [^"StateMachine", ^"SpringArmPivot", ^"StatsComponent", ^"HurtboxComponent", ^"InteractionArea", ^"HitFlashComponent", ^"LockOnComponent", ^"FootDust", ^"Guard", ^"Mending"]
const CLOTH: Array[NodePath] = [^"Armature/Skeleton3D/Scarf", ^"Armature/Skeleton3D/LeafHair"]


static func make() -> Player:
	var figure := (load(BODY) as PackedScene).instantiate()
	figure.remove_from_group(&"player")
	var tree := figure.get_node(^"AnimationTree") as AnimationTree
	tree.tree_root = tree.tree_root.duplicate(true)
	var skin := figure.get_node(^"Armature/Skeleton3D/Cube") as MeshInstance3D
	skin.set_surface_override_material(0, skin.get_surface_override_material(0).duplicate())
	for part in AT_REST:
		figure.get_node(part).process_mode = Node.PROCESS_MODE_DISABLED
	for part in CLOTH:
		figure.get_node(part).process_mode = Node.PROCESS_MODE_INHERIT
	figure.set_script(load("res://ui/inventory/hero_figure.gd"))
	return figure


func _ready() -> void:
	_base_attack = [attack_duration, attack_hit_start, attack_hit_end]
	$Armature/Skeleton3D.add_child(WornSeal.new())
	equipment.equipment_changed.connect(_on_equipment_changed)
	_order_reset_tracks()
	_apply_weapon_profile()
	armature.rotation.y = PI + TURN
	spring_arm_pivot.rotation.y = PI


func _process(_delta: float) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func _unhandled_input(_event: InputEvent) -> void:
	pass


func dress_like(gear: EquipmentComponent) -> void:
	for slot in EquipmentComponent.SLOTS:
		var item := gear.get_equipped(slot)
		if item == null:
			equipment.unequip(slot)
		elif not equipment.is_equipped(item):
			equipment.equip(item)

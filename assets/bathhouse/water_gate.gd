extends StaticBody3D

@export var open: bool = false:
	set(value):
		open = value
		if is_node_ready():
			_swing()


func _ready() -> void:
	_swing()


func _swing() -> void:
	($Shut as Node3D).visible = not open
	($Wedge as Node3D).visible = not open
	($Broken as Node3D).visible = open
	($WedgeRest as Node3D).visible = open
	for shape: CollisionShape3D in [$Boards, $WedgeBody]:
		shape.set_deferred(&"disabled", open)
	for shape: CollisionShape3D in [$Stub1, $Stub2, $Stub3, $Stub4, $Plank, $Plank2, $Log, $WedgeRestBody]:
		shape.set_deferred(&"disabled", not open)

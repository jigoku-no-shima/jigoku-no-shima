extends StaticBody3D

@onready var _shape: CollisionShape3D = $Shape


func _physics_process(_delta: float) -> void:
	var hero := get_tree().get_first_node_in_group(&"player") as Player
	_shape.disabled = not is_visible_in_tree() or (hero != null and hero.is_talking)

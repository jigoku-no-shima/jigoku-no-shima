@tool
extends StaticBody3D

@export_multiline var text: String = "":
	set(value):
		text = value
		if is_node_ready():
			_label.text = value

@onready var _label: Label3D = $Text

func _ready() -> void:
	_label.text = text

extends StaticBody3D

@export var spot_id: StringName = &""
@export var interact_prompt: String = "Press {key} to look"
@export_multiline var text: String = ""
@export var button: String = "Leave"
@export var gives_item: StringName = &""

func _ready() -> void:
	add_to_group(&"mission_spot")

func is_interactable() -> bool:
	for id in Missions.active():
		var step := Missions.current_step(id)
		if step.kind == MissionStep.Kind.TALK and step.target == spot_id:
			return true
	return false

func start_dialogue(_player: Player) -> void:
	Dialogue.choice_made.connect(_on_choice_made, CONNECT_ONE_SHOT)
	Dialogue.show_dialogue(text, [button])

func _on_choice_made(_index: int) -> void:
	if gives_item != &"":
		Inventory.add(gives_item, 1)
		Missions.obtained(Items.get_item(gives_item))
	Missions.talked_to(spot_id)

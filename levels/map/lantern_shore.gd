extends StaticBody3D

const MISSION := &"lantern_night"

var spot_id: StringName = &"lantern_shore"
var interact_prompt := "Press {key} to set the lanterns on the water"


func _ready() -> void:
	add_to_group(&"mission_spot")


func is_interactable() -> bool:
	var step := Missions.current_step(MISSION)
	return step != null and step.target == spot_id


func start_dialogue(player: Player) -> void:
	get_tree().call_group(&"ending", &"start_lanterns", player)

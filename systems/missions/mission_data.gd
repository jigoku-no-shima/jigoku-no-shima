class_name MissionData
extends Resource

@export var id: StringName = &""
@export var title: String = "Mission"
@export_multiline var description: String = ""

@export var steps: Array[MissionStep] = []

@export_multiline var complete_text: String = ""

@export var reward_item: StringName = &""
@export var next_mission: StringName = &""

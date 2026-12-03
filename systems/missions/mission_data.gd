class_name MissionData
extends Resource

@export var id: StringName = &""
@export var title: String = "Mission"
@export_multiline var description: String = ""
## Text on the New Mission popup. Empty uses description, which the mission screen always shows
@export_multiline var start_text: String = ""
## Shown on its own right after the New Mission popup, such as an item handed over. Empty shows nothing
@export_multiline var start_notice: String = ""
## Items put in the bag when the mission starts, one of each, each with its own "Obtained" popup
@export var start_items: Array[StringName] = []

@export var steps: Array[MissionStep] = []
## While this mission is active, every villager without a mission talk of their own says this
## instead of their usual talk. Merchants keep their shop. Empty changes nothing
@export_multiline var everyone_line: String = ""

@export_multiline var complete_text: String = ""
## Plays when the Mission Complete popup shows
@export var complete_sound: AudioStream
## Shown on its own after the Mission Complete popup, before any next mission. Empty shows nothing
@export_multiline var complete_notice: String = ""

@export var reward_item: StringName = &""
## Coins paid when the mission is complete
@export var reward_money: int = 0
@export var next_mission: StringName = &""

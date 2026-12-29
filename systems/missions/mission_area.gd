class_name MissionArea
extends Area3D

const GROUP := &"mission_area"

@export var area_id: StringName = &""

func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_body_entered)
	Missions.changed.connect(_check_player_inside, CONNECT_DEFERRED)

func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		Missions.reached(area_id)
	elif body is NPC and body.npc_id != &"":
		Missions.escort_arrived(body.npc_id, area_id)

func _check_player_inside() -> void:
	for body in get_overlapping_bodies():
		if body is Player:
			Missions.reached(area_id)
		elif body is NPC and body.npc_id != &"":
			Missions.escort_arrived(body.npc_id, area_id)

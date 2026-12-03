class_name MissionStep
extends Resource

enum Kind { TALK, GO_TO, PICK_UP, GIVE, ESCORT, DEFEAT }

@export var kind: Kind = Kind.TALK
@export var target: StringName = &""
@export var item: StringName = &""
@export_multiline var line: String = ""
@export var text: String = ""
@export var destination: StringName = &""

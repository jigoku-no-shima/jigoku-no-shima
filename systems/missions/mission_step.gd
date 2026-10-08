class_name MissionStep
extends Resource

enum Kind { TALK, GO_TO, PICK_UP }

@export var kind: Kind = Kind.TALK
@export var target: StringName = &""
@export var text: String = ""

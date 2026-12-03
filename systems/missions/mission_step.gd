class_name MissionStep
extends Resource

enum Kind { TALK, GO_TO, PICK_UP, GIVE, ESCORT, DEFEAT }

@export var kind: Kind = Kind.TALK
@export var target: StringName = &""
## GIVE: the item to hand over. TALK: a mission item handed over in the talk, taken from the bag
@export var item: StringName = &""
@export_multiline var line: String = ""
## Pages said after line, in the same conversation
@export var more_lines: Array[String] = []
## Said instead of line (and more_lines) when a failed escort sends the player back to this talk,
## for a line that no longer fits the second time (like asking for a doll already handed over)
@export_multiline var retry_line: String = ""
## Button on the last page of this talk. Empty shows "Goodbye"
@export var reply: String = ""
@export var text: String = ""
@export var destination: StringName = &""

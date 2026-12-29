class_name MissionStep
extends Resource

enum Kind { TALK, GO_TO, PICK_UP, GIVE, ESCORT, DEFEAT }

@export var kind: Kind = Kind.TALK
@export var target: StringName = &""
@export var amount: int = 1
## GIVE: the item to hand over. TALK: handed over in the talk, amount of it taken from the bag
@export var item: StringName = &""
## TALK: what the NPC says. GIVE: what the NPC says when handed the item (empty uses its own thanks)
@export_multiline var line: String = ""
## Pages said after line, in the same conversation
@export var more_lines: Array[String] = []
## Said instead of line (and more_lines) when a failed escort sends the player back to this talk,
## for a line that no longer fits the second time (like asking for a doll already handed over)
@export_multiline var retry_line: String = ""
## Button on the last page of this talk (or under a GIVE step's line). Empty shows "Goodbye"
@export var reply: String = ""
@export var text: String = ""
@export var destination: StringName = &""
@export var everyone: Array[StringName] = []
@export var each_gives: StringName = &""

func times() -> int:
	if not everyone.is_empty():
		return everyone.size()
	return 1 if item != &"" else amount

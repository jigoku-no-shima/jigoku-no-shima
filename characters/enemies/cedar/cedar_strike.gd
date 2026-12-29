class_name CedarStrike
extends RefCounted

enum Kind { DISC, RING, STRIP }

var kind: Kind
var at: float
var place: Transform3D
var size: Vector2
var damage: float
var on_ground: bool = true
## Its mark hunts the player until then, and stays where it is from there on
var hunts_until: float = 0.0
var lead: float = 0.0
var marker: Node3D

func holds(point: Vector3, slack: float = 0.0) -> bool:
	var local := place.affine_inverse() * point
	var away := Vector2(local.x, local.z).length()
	match kind:
		Kind.DISC:
			return away <= size.x + slack
		Kind.RING:
			return away >= size.x - slack and away <= size.y + slack
	return absf(local.x) <= size.x / 2.0 + slack and local.z <= slack and local.z >= -size.y - slack

extends Node3D

const PALM_SIDE := Vector3(-0.0189, 0.0382, 0.0026)
const PALM_FACES := Vector3(-0.9615, -0.2747, 0.0)
const AHEAD := Vector3(0.49, 0.61, 0.62)
const PALM := Vector3(-0.0195, 0.0328, 0.0026)
const HALF := 0.068
const HELD_AT := 0.045
const LEAN := 0.7


func _process(_delta: float) -> void:
	var hand := (get_parent() as Node3D).global_basis.orthonormalized()
	var eating := smoothstep(0.55, 0.85, hand.y.y)
	var ahead := hand * AHEAD
	ahead.y = 0.0
	if ahead.length() < 0.05:
		return
	ahead = ahead.normalized()
	var up := (Vector3.UP + ahead * LEAN * eating).normalized()
	var side := up.cross(ahead).normalized()
	var to_hand := hand.inverse()
	var away := ((hand * PALM_FACES).slide(up)).normalized()
	var at_mouth := PALM_SIDE + to_hand * (away * HALF - up * HELD_AT)
	transform = Transform3D(to_hand * Basis(side, up, side.cross(up)), PALM.lerp(at_mouth, eating))

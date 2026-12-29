## One boss attack: its clip, timing, damage and the ground area it hits.
## The boss shapes its hitbox from these numbers and the danger marker draws the same area,
## so what the player sees is what hits them.
class_name BossAttack
extends Resource

const HALF_STEPS := 12

enum Area {
	## Rectangle straight ahead, from near_edge out to near_edge + length
	STRIP,
	## Disc whose centre sits center_ahead in front of the boss
	CIRCLE,
	## Front half of a disc round the boss itself
	HALF,
}

@export var anim: StringName = &"attackScratch"
## Seconds the attack takes before the boss can act again (before attack_cooldown)
@export var duration: float = 1.0
## Seconds into the clip when the hitbox switches on
@export var hit_start: float = 0.4
## Seconds into the clip when the hitbox switches off
@export var hit_end: float = 0.6
@export var damage: float = 20.0
## Health at or below which this attack joins the cycle. INF means it is always available
@export var unlock_health: float = INF
## Seconds the boss keeps turning toward the player, then its aim is locked. Below 0 turns until hit_start
@export var turn_until: float = -1.0
## Clip playback speed. Every time above is in clip seconds and gets divided by this
@export var speed: float = 1.0
## Ignores blocking and can't be parried: the player has to get out of the way
@export var unblockable: bool = false
## Metres the boss steps toward the player during the wind-up, so backing off isn't enough
@export var lunge: float = 0.0
@export var turn_rate: float = 120.0
@export var lies_ahead: float = 0.0
@export var stun_after: float = 0.0

@export_group("Use")
## The boss picks this attack only when the player is between these distances
@export var min_distance: float = 0.0
@export var max_distance: float = 99.0
@export var from_chase: bool = false
## Extra chance to pick it when the player is beside or behind the boss (for spins and sweeps)
@export var flank_bonus: float = 0.0

@export_group("Area")
@export var area: Area = Area.STRIP
## STRIP: side to side size in metres
@export var width: float = 1.0
## STRIP: metres from the boss's centre to the edge nearest him
@export var near_edge: float = 0.0
## STRIP: metres the strip reaches out from near_edge
@export var length: float = 1.5
## CIRCLE: metres in front of the boss the disc is centred on
@export var center_ahead: float = 0.0
## CIRCLE: disc radius in metres
@export var radius: float = 1.0
@export var beside: float = 0.0
## Height of the hitbox above the boss's feet
@export var hit_bottom: float = 0.0
@export var hit_height: float = 2.0

## Seconds the boss turns toward the player before the strike locks in
func turn_time() -> float:
	return hit_start if turn_until < 0.0 else turn_until

## Hitbox shape and its position in the boss's local space, matching the marker
func make_shape() -> Shape3D:
	if area == Area.CIRCLE:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = radius
		cylinder.height = hit_height
		return cylinder
	if area == Area.HALF:
		var points := PackedVector3Array()
		for i in HALF_STEPS + 1:
			var out := Vector3.RIGHT.rotated(Vector3.UP, PI * i / HALF_STEPS) * radius
			points.append(out + Vector3.UP * hit_height / 2.0)
			points.append(out - Vector3.UP * hit_height / 2.0)
		var half := ConvexPolygonShape3D.new()
		half.points = points
		return half
	var box := BoxShape3D.new()
	box.size = Vector3(width, hit_height, length)
	return box

func shape_position() -> Vector3:
	var ahead := center_ahead if area != Area.STRIP else near_edge + length / 2.0
	# Bosses face -Z
	return Vector3(0.0, hit_bottom + hit_height / 2.0, -ahead).rotated(Vector3.UP, deg_to_rad(beside))

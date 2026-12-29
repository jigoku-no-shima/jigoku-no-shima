## Gozu's last scene: his knees go, the fire on his horns dies, the Gate Seal tears off his belt
extends BossEnding

const SEAL := preload("res://assets/summit/gate_seal_hung.tscn")
const THUD := preload("res://assets/sfx/secrets/chest_settle.wav")
const FIRE_OUT := preload("res://assets/sfx/world/fire_out.wav")
const TEAR := preload("res://assets/sfx/seal/snap.wav")
const WHOOSH := preload("res://assets/sfx/enemies/heavy_swing.wav")
const FALL := &"death"
const KNEES_AT := 0.95
const KNEEL := 1.42
const FALL_PACE := 1.15
const SEAL_SIZE := 0.72
const BELT_SIZE := 0.875
const STRAIGHTEN := 0.35
const PAST_HIS_FACE := 0.95

var _belt: Node3D
var _belt_light: OmniLight3D
var _worn: Node3D
var _hung := Quaternion.IDENTITY


func _prepare() -> void:
	_worn = player.get_node(^"Armature/Skeleton3D/WornSeal")
	_worn.hide()
	_belt = (boss.get_node(^"Model") as Node3D).find_child("GateSeal", true, false)
	_belt_light = OmniLight3D.new()
	_belt_light.light_color = glow
	_belt_light.omni_range = 3.0
	_belt_light.light_energy = 0.0
	add_child(_belt_light)
	boss.play_anim(FALL, 0.12, FALL_PACE)
	at(KNEES_AT / FALL_PACE, _knees)
	at(0.55, sound.bind(FIRE_OUT, _head(), 2.0))
	at(rip_at, _tear)
	at(1.05, lower_wall)


func _show(moment: float) -> void:
	_belt_light.global_position = _belt.global_position + way * 0.35 + Vector3.UP * 0.1
	_belt_light.light_energy = 0.4 * smoothstep(0.7, rip_at - 0.1, moment)
	_belt_light.visible = moment < rip_at
	if boss.anim_player.current_animation_position >= KNEEL and boss.anim_player.is_playing():
		boss.anim_player.pause()


func _head() -> Vector3:
	return boss.global_position + Vector3.UP * 2.2


func _knees() -> void:
	sound(THUD, boss.global_position, 3.0)
	cutscene.shake(0.12, 0.5)
	(boss as GozuBoss)._show_dust(boss.global_position + way * 0.3, 1.0, 1.1)


func _tear() -> void:
	sound(TEAR, _belt.global_position, 2.0)
	sound(WHOOSH, _belt.global_position, -2.0, 1.5)
	_hung = (Basis(Vector3.UP, player.armature.global_rotation.y) * _spin(rip_at)).get_rotation_quaternion().inverse() * _belt.global_basis.get_rotation_quaternion()
	_belt.hide()


func _make_item() -> Node3D:
	var seal: Node3D = SEAL.instantiate()
	var holder := Node3D.new()
	holder.add_child(seal)
	seal.scale = Vector3.ONE * SEAL_SIZE
	return holder


func _item_start() -> Vector3:
	return _belt.global_position


## Out in front of him first, then up, so it passes his bowed head
func item_place(moment: float) -> Vector3:
	var place := super(moment)
	if moment >= top_at:
		return place
	var up := clampf((moment - rip_at) / (top_at - rip_at), 0.0, 1.0)
	var late := _item_start().y - place.y
	return place + way * PAST_HIS_FACE * sin(PI * pow(up, 0.45)) + Vector3.UP * late * (1.0 - smoothstep(0.0, 0.3, up))


func _item_sole() -> Vector3:
	return Vector3.FORWARD


func _lie() -> Basis:
	return super() * Basis(Vector3.BACK, PI)


func _item_turn(moment: float) -> Basis:
	var hung := _hung.slerp(Quaternion.IDENTITY, smoothstep(rip_at, rip_at + STRAIGHTEN, moment))
	return Basis(Vector3.UP, PI * (1.0 - smoothstep(cut_at - 0.3, cut_at, moment))) * _spin(moment) * Basis(hung)


func _spin(moment: float) -> Basis:
	var left := clampf((catch_at - moment) / (catch_at - rip_at), 0.0, 1.0)
	return Basis(Vector3.RIGHT, -TAU * 3.0 * left * left)


func _item_size(moment: float) -> float:
	return super(moment) * lerpf(BELT_SIZE, 1.0, smoothstep(rip_at, top_at, moment))


func _boss_view(moment: float) -> Transform3D:
	var here := boss.global_position
	var out := way.rotated(Vector3.UP, _side)
	var k := smoothstep(0.0, cut_at, moment)
	var eye := here + out * lerpf(4.6, 3.8, k) + Vector3.UP * lerpf(0.9, 0.7, k)
	var aim := here + Vector3.UP * lerpf(1.45, 1.05, smoothstep(0.3, 1.1, moment))
	if moment > rip_at:
		aim = aim.lerp(item_place(moment), smoothstep(rip_at, rip_at + 0.45, moment) * 0.9)
	return Transform3D(Basis.IDENTITY, eye).looking_at(aim)


func _boss_lens(moment: float) -> float:
	return lerpf(46.0, 34.0, smoothstep(rip_at + 0.1, cut_at, moment))


func _end_pose() -> void:
	(boss as GozuBoss).look.put_out(0.0)
	_belt.hide()
	boss.play_anim(FALL, 0.0)
	boss.anim_player.seek(KNEEL, true)
	boss.anim_player.pause()


func _let_go() -> void:
	if is_instance_valid(_worn):
		_worn._show()
	boss.play_anim(FALL, 0.0)
	boss.anim_player.seek(KNEEL, true)

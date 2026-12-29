class_name TonicData
extends FoodData

@export var heal_share: float = 0.0
@export var stamina_regen: float = 0.0
@export var power: float = 0.0
@export var seconds: float = 0.0
@export var wait: float = 2.0
@export var color: Color = Color.WHITE
@export var sound: AudioStream

func rows() -> Array:
	var out := []
	if heal_share > 0.0:
		out.append(["%d%%" % roundi(heal_share * 100.0), "Health over %d s" % roundi(seconds)])
	if stamina > 0.0:
		out.append(["Full", "Stamina at once"])
	if stamina_regen > 0.0:
		out.append(["Faster", "Stamina for %d s" % roundi(seconds)])
	if power > 0.0:
		out.append(["+%d%%" % roundi(power * 100.0), "Attack for %d s" % roundi(seconds)])
	return out

## Finger poses shared by the hero and the villagers, written for a left hand; the right one is mirrored
extends RefCounted

const FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]
const FAN: Array[float] = [5.0, 1.5, -1.5, -6.0]
const FIST := 0.0

## Curls are degrees for three joints of index, middle, ring and pinky, thumb turns are for its three bones
const SHAPES: Dictionary[StringName, Dictionary] = {
	&"relaxed": {"wrist": 0.0, "fan": 0.70, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [16.0, 26.0, 16.0, 22.0, 32.0, 20.0, 28.0, 38.0, 24.0, 34.0, 42.0, 26.0], "thumb": [Quaternion(0.3037, -0.0689, -0.2396, 0.9196), Quaternion(-0.2155, 0.0311, 0.0434, 0.9750), Quaternion(-0.1409, 0.0067, 0.0167, 0.9899)]},
	&"flat": {"wrist": 0.0, "fan": 0.25, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [1.0, 2.0, 1.0, 1.0, 2.0, 1.0, 1.0, 2.0, 1.0, 1.0, 2.0, 1.0], "thumb": [Quaternion(0.4620, -0.0807, -0.0796, 0.8796), Quaternion(-0.2775, 0.0298, 0.0562, 0.9586), Quaternion(-0.2424, 0.0049, 0.0173, 0.9700)]},
	&"rim": {"wrist": 0.0, "fan": 0.25, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [84.0, 8.0, 4.0, 86.0, 8.0, 4.0, 86.0, 8.0, 4.0, 84.0, 8.0, 4.0], "thumb": [Quaternion(0.4620, -0.0807, -0.0796, 0.8796), Quaternion(-0.2775, 0.0298, 0.0562, 0.9586), Quaternion(-0.2424, 0.0049, 0.0173, 0.9700)]},
	&"cup": {"wrist": 0.0, "fan": 0.80, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [16.0, 22.0, 14.0, 17.0, 24.0, 15.0, 17.0, 24.0, 15.0, 18.0, 24.0, 16.0], "thumb": [Quaternion(0.5816, -0.1082, -0.2077, 0.7790), Quaternion(-0.2838, 0.0284, 0.0491, 0.9572), Quaternion(-0.3095, 0.0037, 0.0176, 0.9507)]},
	&"plate": {"wrist": 0.0, "fan": 0.30, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [19.0, 14.0, 8.0, 21.0, 15.0, 9.0, 20.0, 14.0, 8.0, 17.0, 13.0, 8.0], "thumb": [Quaternion(0.2881, 0.3644, -0.6373, 0.6149), Quaternion(-0.1547, -0.0961, 0.0567, 0.9816), Quaternion(-0.3649, 0.1145, 0.3450, 0.8572)]},
	&"plate_open": {"wrist": 0.0, "fan": 0.50, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [8.0, 8.0, 5.0, 8.0, 9.0, 5.0, 8.0, 9.0, 5.0, 8.0, 9.0, 5.0], "thumb": [Quaternion(0.6743, 0.0783, -0.6036, 0.4181), Quaternion(-0.2155, 0.0311, 0.0434, 0.9750), Quaternion(-0.1409, 0.0067, 0.0167, 0.9899)]},
	&"haft": {"wrist": 33.0, "fan": 0.15, "shift": Vector3(-0.0001, -0.0026, 0.0), "curls": [57.1, 31.4, 30.7, 64.3, 30.4, 33.3, 60.9, 29.5, 31.9, 49.9, 29.1, 27.8], "thumb": [Quaternion(0.6181, 0.3327, -0.4882, 0.5186), Quaternion(-0.4281, 0.0761, -0.1411, 0.8894), Quaternion(-0.3722, -0.0111, -0.0805, 0.9246)]},
	&"pinch": {"wrist": 8.0, "fan": 0.40, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [48.0, 48.0, 24.0, 56.0, 56.0, 30.0, 62.0, 62.0, 34.0, 66.0, 66.0, 36.0], "thumb": [Quaternion(0.3215, 0.2998, -0.4594, 0.7718), Quaternion(-0.0251, 0.0421, 0.0550, 0.9973), Quaternion(-0.1859, 0.0059, 0.0169, 0.9824)]},
}

## Hands closed round a bar, by its radius in metres. The first is an empty fist
const HERO_GRIPS: Array[Dictionary] = [
	{"radius": 0.0085, "wrist": 15.0, "fan": 0.15, "shift": Vector3(0.0000, -0.0007, 0.0), "curls": [70.8, 57.2, 47.3, 78.2, 56.4, 50.7, 74.3, 55.5, 49.1, 61.8, 54.4, 43.7], "thumb": [Quaternion(0.3897, -0.1503, -0.4409, 0.7944), Quaternion(-0.0450, -0.0626, 0.0710, 0.9945), Quaternion(-0.3490, 0.0173, 0.5232, 0.7773)]},
	{"radius": 0.0120, "wrist": 21.0, "fan": 0.15, "shift": Vector3(-0.0008, 0.0009, 0.0), "curls": [69.5, 43.3, 40.1, 76.5, 42.3, 43.2, 73.0, 41.5, 41.6, 61.8, 40.9, 36.7], "thumb": [Quaternion(0.2772, 0.0465, -0.5964, 0.7519), Quaternion(0.1348, 0.1452, 0.3264, 0.9242), Quaternion(-0.4099, 0.0253, 0.2412, 0.8793)]},
	{"radius": 0.0155, "wrist": 36.0, "fan": 0.15, "shift": Vector3(-0.0001, -0.0002, 0.0), "curls": [71.3, 23.2, 34.8, 77.1, 22.7, 37.6, 74.5, 21.4, 36.1, 65.8, 19.7, 31.6], "thumb": [Quaternion(0.7117, 0.5572, -0.3380, 0.2623), Quaternion(-0.4512, 0.0130, -0.0287, 0.8919), Quaternion(-0.2845, 0.0023, -0.0257, 0.9583)]},
	{"radius": 0.0190, "wrist": 33.0, "fan": 0.15, "shift": Vector3(-0.0001, -0.0026, 0.0), "curls": [57.1, 31.4, 30.7, 64.3, 30.4, 33.3, 60.9, 29.5, 31.9, 49.9, 29.1, 27.8], "thumb": [Quaternion(-0.4611, -0.1884, 0.6489, -0.5752), Quaternion(-0.2940, 0.0453, 0.2185, 0.9294), Quaternion(-0.4346, 0.0007, -0.0053, 0.9006)]},
	{"radius": 0.0245, "wrist": 36.0, "fan": 0.15, "shift": Vector3(-0.0027, -0.0058, 0.0), "curls": [50.1, 25.3, 25.9, 57.3, 24.3, 28.1, 54.1, 23.4, 26.9, 43.6, 23.2, 23.2], "thumb": [Quaternion(-0.5692, -0.1272, 0.6423, -0.4974), Quaternion(-0.3770, 0.0177, 0.0200, 0.9258), Quaternion(-0.3228, 0.0027, 0.0042, 0.9465)]},
	{"radius": 0.0320, "wrist": 36.0, "fan": 0.15, "shift": Vector3(-0.0072, -0.0083, 0.0), "curls": [43.2, 19.6, 21.2, 50.0, 18.5, 23.2, 47.2, 17.7, 22.1, 37.3, 17.8, 19.0], "thumb": [Quaternion(0.6743, 0.0783, -0.6036, 0.4181), Quaternion(-0.3666, 0.0025, -0.1585, 0.9168), Quaternion(-0.2432, 0.0016, -0.0302, 0.9695)]},
	{"radius": 0.0420, "wrist": 36.0, "fan": 0.15, "shift": Vector3(-0.0080, -0.0076, 0.0), "curls": [36.7, 14.6, 17.2, 43.1, 13.3, 18.8, 40.6, 12.5, 17.9, 31.6, 13.0, 15.3], "thumb": [Quaternion(0.7600, 0.0338, -0.5485, 0.3471), Quaternion(-0.3006, -0.0115, -0.2704, 0.9145), Quaternion(-0.1748, -0.0017, -0.0694, 0.9822)]},
]
const VILLAGER_GRIPS: Array[Dictionary] = [
	{"radius": 0.0060, "wrist": 24.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [75.5, 31.7, 54.2, 74.8, 44.4, 59.0, 74.9, 37.6, 56.1, 77.7, 14.1, 47.6], "thumb": [Quaternion(0.1152, -0.0352, -0.4458, 0.8870), Quaternion(0.2818, -0.0925, -0.1011, 0.9496), Quaternion(-0.2779, 0.0368, 0.4614, 0.8417)]},
	{"radius": 0.0085, "wrist": 27.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [70.7, 21.5, 45.2, 69.6, 33.0, 49.5, 69.9, 27.0, 47.0, 73.4, 5.6, 39.5], "thumb": [Quaternion(0.4507, 0.5054, -0.2868, 0.6776), Quaternion(0.1516, 0.3642, -0.3440, 0.8521), Quaternion(0.6661, -0.0469, -0.3977, -0.6292)]},
	{"radius": 0.0105, "wrist": 30.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [67.5, 15.4, 39.8, 66.1, 26.2, 43.8, 66.6, 20.6, 41.5, 70.6, 0.6, 34.8], "thumb": [Quaternion(0.2864, 0.2870, -0.5156, 0.7549), Quaternion(-0.1732, 0.0472, -0.1357, 0.9744), Quaternion(-0.0140, 0.0973, 0.5723, 0.8141)]},
	{"radius": 0.0130, "wrist": 27.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [53.4, 24.3, 34.7, 53.2, 32.5, 38.2, 53.0, 28.2, 36.2, 54.2, 13.6, 30.2], "thumb": [Quaternion(0.1360, 0.1371, -0.5789, 0.7922), Quaternion(0.0338, -0.0345, 0.0561, 0.9973), Quaternion(-0.2855, 0.0267, 0.2738, 0.9181)]},
	{"radius": 0.0170, "wrist": 36.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [60.0, 2.8, 28.7, 58.0, 11.8, 31.7, 58.8, 7.2, 30.0, 59.9, 0.0, 24.0], "thumb": [Quaternion(0.1722, 0.1284, -0.6787, 0.7023), Quaternion(-0.0066, -0.0188, 0.0428, 0.9989), Quaternion(-0.2102, 0.0301, 0.2449, 0.9460)]},
	{"radius": 0.0230, "wrist": 36.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [43.6, 9.1, 22.8, 42.8, 15.5, 25.2, 43.0, 12.2, 23.9, 45.4, 0.7, 19.7], "thumb": [Quaternion(0.0486, 0.0926, 0.7519, -0.6509), Quaternion(0.0201, 0.0112, 0.0525, 0.9984), Quaternion(-0.0721, 0.0433, 0.2674, 0.9599)]},
	{"radius": 0.0300, "wrist": 36.0, "fan": 0.15, "shift": Vector3(0.0000, 0.0000, 0.0), "curls": [39.6, 3.5, 18.3, 38.5, 9.1, 20.4, 38.9, 6.3, 19.2, 39.9, 0.0, 15.7], "thumb": [Quaternion(0.7097, 0.4538, -0.4152, 0.3434), Quaternion(-0.0485, -0.0331, -0.0449, 0.9973), Quaternion(-0.1656, -0.0182, -0.1630, 0.9725)]},
]


static func pose(shape: StringName) -> Array:
	return _turns(SHAPES[shape])


static func grip(grips: Array[Dictionary], radius: float) -> Array:
	var next := 1
	while next < grips.size() - 1 and radius > (grips[next]["radius"] as float):
		next += 1
	var low: float = grips[next - 1]["radius"]
	var share := clampf(inverse_lerp(low, grips[next]["radius"], radius), 0.0, 1.0)
	var a := _turns(grips[next - 1])
	var b := _turns(grips[next])
	for i in a.size() - 1:
		a[i] = (a[i] as Quaternion).slerp(b[i], share)
	a[-1] = (a[-1] as Vector3).lerp(b[-1], share)
	return a


## Turns for the hand, the thumb and the fingers, then how far the hand slides on the wrist
static func _turns(pose: Dictionary) -> Array:
	var out: Array = [Quaternion(Vector3.BACK, deg_to_rad(pose["wrist"]))]
	out.append_array(pose["thumb"])
	for finger in 4:
		for joint in 3:
			var turn := Quaternion(Vector3.BACK, -deg_to_rad(pose["curls"][finger * 3 + joint]))
			if joint == 0:
				turn = Quaternion(Vector3.RIGHT, deg_to_rad(FAN[finger] * (pose["fan"] as float))) * turn
			out.append(turn)
	out.append(pose["shift"])
	return out


static func mirrored(turns: Array) -> Array:
	var out: Array = []
	for turn: Variant in turns:
		out.append(Quaternion(turn.x, -turn.y, -turn.z, turn.w) if turn is Quaternion else turn * Vector3(-1.0, 1.0, 1.0))
	return out


static func bones(side: String) -> Array[String]:
	var out: Array[String] = ["hand." + side, "thumb1." + side, "thumb2." + side, "thumb3." + side]
	for finger in FINGERS:
		for joint in 3:
			out.append("%s%d.%s" % [finger, joint + 1, side])
	return out

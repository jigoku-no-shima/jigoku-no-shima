extends RefCounted

const LONG := 0.5
const STICKS := 0.045
const STEP := 1.0 / 60.0
const LEAN := 0.16
const NOD := 0.2
const TREMBLE := 0.09
const FAST := 150.0
const LEGS: Array[String] = ["upperleg.l", "upperleg.r"]
const ARMS: Array[String] = ["upperarm.l", "lowerarm.l", "upperarm.r", "lowerarm.r"]

static func make(swing: Animation, contact: float, heft: float) -> Animation:
	var clip := Animation.new()
	clip.length = LONG
	var thrown := 0.1 + 0.05 * heft
	var back := contact * clampf(0.45 + 0.2 * heft, 0.5, 0.85)
	var lean := LEAN * clampf(0.5 + 0.4 * heft, 0.6, 1.4)
	for track in swing.get_track_count():
		var kind := swing.track_get_type(track)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var added := clip.add_track(kind)
		var path := swing.track_get_path(track)
		var bone := path.get_concatenated_subnames()
		clip.track_set_path(added, path)
		for i in roundi(LONG / STEP) + 1:
			var t := i * STEP
			var since := maxf(t - STICKS, 0.0)
			var flung := 1.0 - pow(1.0 - clampf(since / thrown, 0.0, 1.0), 2.5)
			var sinks := 0.45 * smoothstep(thrown, LONG - STICKS, since)
			var from := contact - back * (flung - sinks)
			if kind == Animation.TYPE_POSITION_3D:
				clip.position_track_insert_key(added, t, swing.position_track_interpolate(track, from))
				continue
			var turn := swing.rotation_track_interpolate(track, from)
			var tilt := Quaternion(Vector3.RIGHT, -lean * flung * (1.0 - smoothstep(thrown, LONG - STICKS, since)))
			var rings := TREMBLE / maxf(heft, 0.7) * exp(-9.0 * since) * sin(since * FAST)
			if bone == "body":
				turn = turn * tilt
			elif bone in LEGS:
				turn = tilt.inverse() * turn
			elif bone == "head":
				turn = turn * Quaternion(Vector3.RIGHT, NOD * sin(PI * clampf(since / 0.22, 0.0, 1.0)))
			elif bone in ARMS or bone == "":
				turn = turn * Quaternion(Vector3.BACK, rings)
			clip.rotation_track_insert_key(added, t, turn)
	return clip

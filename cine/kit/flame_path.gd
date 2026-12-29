extends RefCounted

var _times: PackedFloat64Array
var _places: PackedVector3Array
var _bends: PackedVector3Array


func _init(keys: Array[Vector4], leave := Vector3.ZERO, arrive := Vector3.ZERO) -> void:
	for key in keys:
		_times.append(key.w)
		_places.append(Vector3(key.x, key.y, key.z))
	var last := keys.size() - 1
	_bends.resize(keys.size())
	var shares: Array[float] = []
	for index in keys.size():
		var before := _times[index] - _times[index - 1] if index > 0 else 0.0
		var after := _times[index + 1] - _times[index] if index < last else 0.0
		var pace_in := (_places[index] - _places[index - 1]) / before if index > 0 else leave
		var pace_out := (_places[index + 1] - _places[index]) / after if index < last else arrive
		var whole := 2.0 * (before + after) - (before * shares[index - 1] if index > 0 else 0.0)
		shares.append(after / whole)
		_bends[index] = (6.0 * (pace_out - pace_in) - (before * _bends[index - 1] if index > 0 else Vector3.ZERO)) / whole
	for index in range(last - 1, -1, -1):
		_bends[index] -= shares[index] * _bends[index + 1]


func at(t: float) -> Vector3:
	var next := clampi(_times.bsearch(t), 1, _times.size() - 1)
	var span := _times[next] - _times[next - 1]
	var b := clampf((t - _times[next - 1]) / span, 0.0, 1.0)
	var a := 1.0 - b
	var curve := (a * a * a - a) * _bends[next - 1] + (b * b * b - b) * _bends[next]
	return a * _places[next - 1] + b * _places[next] + curve * span * span / 6.0

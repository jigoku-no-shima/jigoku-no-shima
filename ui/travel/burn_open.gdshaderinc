uniform float open : hint_range(0.0, 1.0) = 1.0;

const float FRONT = 26.0;

float opened(vec2 p, vec2 from, vec2 size, out float heat) {
	heat = 0.0;
	if (open >= 1.0) {
		return 1.0;
	}
	float reach = max(max(distance(from, vec2(0.0)), distance(from, size)), max(distance(from, vec2(size.x, 0.0)), distance(from, vec2(0.0, size.y)))) + FRONT * 3.0;
	float rough = noise(p * 0.035) * 44.0 + noise(p * 0.11 + 40.0) * 18.0 + noise(p * 0.32 + 90.0) * 6.0;
	float inside = open * reach - distance(p, from) - rough + 34.0 * (1.0 - open);
	heat = smoothstep(-FRONT * 0.55, 0.0, inside) * (1.0 - smoothstep(0.0, FRONT, inside));
	heat *= 0.55 + 0.45 * noise(p * vec2(0.09, 0.06) + vec2(0.0, TIME * 3.0));
	return smoothstep(-1.5, 1.5, inside);
}

const float HALF_SPAN = 4.35;

float swing_angle(vec2 rest, float loose) {
	float t = max(loose - abs(rest.x) * 0.05, 0.0);
	float reach = max(HALF_SPAN - abs(rest.x), 0.0) / HALF_SPAN;
	float angle = 1.57 * (1.0 - exp(-1.3 * t) * cos(2.6 * t)) + reach * 0.9 * sin(7.5 * t - reach * 2.5) * exp(-1.7 * t) * smoothstep(0.0, 0.2, t);
	return rest.x < 0.0 ? -angle : angle;
}

vec3 swing(vec3 rest, float anchor_height, float loose) {
	if (loose <= 0.0) {
		return rest;
	}
	vec2 anchor = vec2(rest.x < 0.0 ? -HALF_SPAN : HALF_SPAN, anchor_height);
	float angle = swing_angle(rest.xy, loose);
	vec2 arm = rest.xy - anchor;
	vec2 spot = anchor + vec2(arm.x * cos(angle) - arm.y * sin(angle), arm.x * sin(angle) + arm.y * cos(angle));
	float reach = max(HALF_SPAN - abs(rest.x), 0.0) / HALF_SPAN;
	return vec3(spot.x, max(spot.y, -0.3), rest.z + reach * 1.6 * sin(min(loose * 2.2, 3.1416)));
}

float anchor_height(float kind) {
	return kind < 0.5 ? 4.45 : (kind < 1.5 ? 1.14 : 0.62);
}

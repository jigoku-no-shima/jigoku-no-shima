const int KNOTS = 48;

uniform vec2 curve[49];
uniform vec3 origin;
uniform vec3 along = vec3(0.0, 0.0, -1.0);
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec3 across_hand = vec3(1.0, 0.0, 0.0);
uniform float aside = 0.0;
uniform float drop = 4.0;
uniform float shown = 0.1;
uniform float wide = 1.7;
uniform float wave = 1.0;
uniform float jerk = -1.0;
uniform float hump_high = 0.42;
uniform float hump_long = 1.3;
uniform float hangs = 2.5;
uniform float burnt = 0.0;
uniform vec3 hero = vec3(-100.0, 0.0, 0.0);
uniform float hero_side = 1.0;
uniform float room = 0.42;
uniform float desk_at = 0.0;

vec2 middle(float s) {
	if (s >= drop) {
		return curve[KNOTS] + vec2(s - drop, 0.0);
	}
	float k = max(s, 0.0) / drop * float(KNOTS);
	int i = min(int(k), KNOTS - 1);
	float f = k - float(i);
	vec2 a = curve[max(i - 1, 0)];
	vec2 b = curve[i];
	vec2 c = curve[i + 1];
	vec2 d = c + (c - b);
	if (i + 2 <= KNOTS) {
		d = curve[i + 2];
	}
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - 3.0 * c + d - a) * f * f * f);
}

vec2 way_at(float s) {
	return normalize(middle(s + 0.06) - middle(max(s - 0.06, 0.0)));
}

vec3 placed(vec2 at, float u, float s) {
	float joins = smoothstep(0.0, 1.3, s);
	vec3 side = normalize(mix(across_hand, across, joins));
	return origin + along * at.x + vec3(0.0, at.y, 0.0) + across * aside * (1.0 - joins) + side * u * wide * 0.5;
}

float past(float a, float b) {
	return 0.5 * (a + b + sqrt((a - b) * (a - b) + 0.012));
}

float gives_way(vec2 at, float beside, float s) {
	float high = at.y - curve[KNOTS].y;
	float near_him = smoothstep(0.02, 0.3, high) * (1.0 - smoothstep(1.2, 1.9, high)) * (1.0 - smoothstep(0.3, 0.85, abs(beside - hero.y)));
	float before = past(at.x, hero.x + room);
	float behind = max(-past(-at.x, room - hero.x), desk_at + 0.03);
	return mix(at.x, mix(behind, before, hero_side * 0.5 + 0.5), near_him * hero.z * (1.0 - smoothstep(drop - 0.5, drop - 0.15, s)));
}

vec3 sheet_point(float s, float u) {
	vec2 at = middle(s);
	vec2 way = way_at(s);
	float in_air = 1.0 - smoothstep(drop - 0.9, drop - 0.1, s);
	float ends = smoothstep(0.0, 1.0, s) * smoothstep(0.0, 0.8, shown - s);
	float sway = (sin(s * 2.1 - TIME * 9.0) * 0.07 + sin(s * 3.7 - TIME * 13.0 + u) * 0.03) * mix(0.25, 1.0, wave) * in_air;
	float ripple = (0.5 + 0.5 * sin(s * 2.6 - TIME * 14.0)) * 0.07 * exp(-(shown - s) * 0.45) * wave * (1.0 - in_air);
	float hump = jerk < 0.0 ? 0.0 : exp(-pow((s - jerk) / hump_long, 2.0)) * hump_high * smoothstep(0.3, 2.0, s);
	float rim = pow(abs(u), 5.0) * (0.012 + 0.05 * noise2(vec2(s * 0.8, u + 3.0)));
	float crisp = burnt * noise2(vec2(s * 1.3, u * 2.0)) * 0.4;
	at += vec2(-way.y, way.x) * (sway + ripple + hump + rim) * ends;
	at.y = max(at.y, curve[KNOTS].y) + crisp * ends;
	at.x = gives_way(at, u * wide * 0.5, s);
	return placed(at, u * (1.0 - 0.08 * crisp), s);
}

float paper_left(vec2 sheet) {
	float n = noise2(sheet * vec2(3.2, 2.6)) * 0.6 + noise2(sheet * vec2(9.0, 8.0)) * 0.4;
	float from_hand = smoothstep(0.0, 0.5, burnt);
	float gone = from_hand * (1.0 - smoothstep(0.0, 1.0, sheet.y - from_hand * hangs));
	return n + 0.22 * (1.0 - abs(sheet.x)) + 0.12 - burnt * 1.42 - gone * 1.3;
}

uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D sea_field : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(512.0, 512.0);

group_uniforms waves;
uniform float wave_height : hint_range(0.0, 4.0, 0.05) = 1.8;
uniform float wave_speed : hint_range(0.1, 2.0, 0.05) = 1.0;
uniform float wind_angle : hint_range(-180.0, 180.0, 1.0) = -78.0;
uniform float wave_lean : hint_range(0.0, 2.0, 0.05) = 1.0;
uniform float gusts : hint_range(0.0, 1.0, 0.05) = 0.8;

group_uniforms beach;
uniform float breaker_height : hint_range(0.0, 2.0, 0.05) = 0.95;
uniform float breaker_seconds : hint_range(4.0, 15.0, 0.1) = 7.2;
uniform float wash_height : hint_range(0.0, 0.5, 0.01) = 0.28;

group_uniforms;

const float HOUR = 3600.0;
const float SLOW = 1.5;
const float QUICKEN = 0.09;
const float FULL_SPEED = 8.5;
const vec2 MIDDLE = vec2(256.0, 256.0);
const float FIELD_HALF = 1022.0;
const int SWELLS = 7;
const vec3 SWELL[7] = {
	vec3(37.0, 23.0, 0.3), vec3(24.0, -24.0, 0.22), vec3(15.1, 72.0, 0.13),
	vec3(9.9, -37.0, 0.085), vec3(6.8, -168.0, 0.055), vec3(4.7, 201.0, 0.036), vec3(3.2, -297.0, 0.022)
};

struct Water {
	float height;
	vec2 slope;
	vec2 push;
	float crest;
	vec2 foam;
};

float hash(ivec2 p) {
	uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float(n >> 8u) / 16777215.0;
}

vec2 turned(vec2 v, float angle) {
	return vec2(v.x * cos(angle) - v.y * sin(angle), v.x * sin(angle) + v.y * cos(angle));
}

float turns(float hz, float t) {
	return fract(round(hz * HOUR) / HOUR * t);
}

vec2 drift(vec2 speed, float tile, float t) {
	return fract(round(speed * HOUR / tile) / HOUR * t);
}

vec2 wind() {
	return vec2(cos(radians(wind_angle)), sin(radians(wind_angle)));
}

vec4 shore_at(vec2 p) {
	vec4 shore = textureLod(shore_map, p / map_size, 0.0);
	vec2 past = max(max(-p, p - map_size), 0.0);
	float away = length(past);
	shore.g += away;
	shore.r = mix(shore.r, -0.9, clamp(away * 0.1, 0.0, 1.0));
	return shore;
}

vec2 to_shore(vec2 p) {
	vec2 slope = vec2(shore_at(p + vec2(3.0, 0.0)).g - shore_at(p - vec2(3.0, 0.0)).g, shore_at(p + vec2(0.0, 3.0)).g - shore_at(p - vec2(0.0, 3.0)).g) / 6.0;
	return -slope;
}

float wave_size(int count, vec2 p) {
	int beats = int(round(HOUR / breaker_seconds));
	int beat = ((count % beats) + beats) % beats;
	vec2 pick = vec2(hash(ivec2(beat, 3)), hash(ivec2(beat, 17)));
	return min(mix(0.7, 1.1, hash(ivec2(beat, 29))) * mix(0.45, 1.3, textureLod(sea_noise, p / 610.0 + pick, 0.0).b), 1.15);
}

float speed(float away) {
	return min(SLOW + QUICKEN * max(away, 0.0), FULL_SPEED);
}

float shore_turn(vec2 p, float away, float t) {
	vec2 bend = textureLod(sea_noise, turned(p, 0.7) / 830.0, 0.0).ba;
	return round(HOUR / breaker_seconds) / HOUR * t + ((bend.x - 0.5) * 0.9 + (bend.y - 0.5) * 0.25) * SLOW / speed(away);
}

float seaward(vec2 p, float away) {
	vec2 past = max(-p, p - map_size);
	return max(smoothstep(24.0, 60.0, away), smoothstep(-22.0, -3.0, max(past.x, past.y)));
}

float travel(float away) {
	float full = (FULL_SPEED - SLOW) / QUICKEN;
	return (log(1.0 + QUICKEN * clamp(away, 0.0, full) / SLOW) / QUICKEN + max(away - full, 0.0) / FULL_SPEED) / breaker_seconds;
}

float swell_size(float at, vec2 p) {
	int count = int(floor(at));
	return mix(wave_size(count, p), wave_size(count + 1, p), smoothstep(0.5, 0.8, fract(at)));
}

vec3 field_at(vec2 p) {
	vec2 inside = clamp(p, MIDDLE - FIELD_HALF, MIDDLE + FIELD_HALF);
	vec3 field = textureLod(sea_field, (inside - MIDDLE) / 2048.0 + 0.5, 0.0).rgb;
	field.r += length(p - inside);
	return field;
}

float rise(float swell) {
	return 1.25 * pow(clamp(0.5 + 0.5 * swell, 0.0, 1.0), 1.7) - 0.12;
}

float breaker(float s, float width) {
	return max(smoothstep(1.0 - width, 1.0, s), exp(-s * 5.5) * (1.0 - smoothstep(0.6, 0.9, s)));
}

Water water(vec2 p, float d, vec2 away, float turn, vec4 power, float gust, float bed, float face, float fine, float t) {
	Water w;
	w.height = 0.0;
	w.slope = vec2(0.0);
	w.push = vec2(0.0);
	w.crest = 0.0;
	w.foam = vec2(0.0);
	float at = turn + travel(d);
	float s = fract(at);
	float size = swell_size(at, p);
	float pace = 1.0 / (speed(d) * breaker_seconds);
	float open = smoothstep(9.0, 46.0, d);
	if (open > 0.0) {
		vec2 arm = p - MIDDLE;
		float around = atan(arm.y, arm.x) / TAU;
		vec2 across = vec2(-arm.y, arm.x) / (dot(arm, arm) * TAU);
		float keep = 1.0 - smoothstep(9.0, 22.0, fine);
		float strength = size * 1.25;
		float part = 0.3 * strength * mix(1.0, gust, 0.5) * keep;
		float sum = part * cos(TAU * at);
		vec2 lean = -away * part * sin(TAU * at) * 0.8;
		vec2 slope = -part * TAU * sin(TAU * at) * pace * away;
		float behind = s;
		float breaks = smoothstep(0.7, 1.25, strength * gust) * keep;
		w.foam.x = breaks * (exp(-behind * 11.0) + smoothstep(0.95, 1.0, behind));
		w.foam.y = breaks * exp(-behind * 3.0) * (1.0 - behind);
		for (int i = 0; i < SWELLS; i++) {
			vec3 wave = SWELL[i];
			keep = 1.0 - smoothstep(wave.x * 0.13, wave.x * 0.3, fine);
			if (keep <= 0.0) {
				break;
			}
			float beat = d / wave.x + around * wave.y + (power[(i + 1) % 4] - 0.5) * 5.0 / wave.x + turns(wave_speed * 0.8 * sqrt(9.81 / (TAU * wave.x)), t);
			vec2 rate = away / wave.x + across * wave.y;
			strength = mix(0.4, 1.5, power[i % 4]);
			part = wave.z * strength * mix(1.0, gust, i < 2 ? 0.6 : 1.0) * keep;
			float high = cos(TAU * beat);
			float low = sin(TAU * beat);
			sum += part * high;
			slope -= part * TAU * low * rate;
			lean -= normalize(rate) * part * low * (i < 3 ? 0.8 : 0.5);
			if (i < 1) {
				behind = fract(beat);
				breaks = smoothstep(0.75, 1.35, strength * gust) * keep;
				w.foam.x = max(w.foam.x, breaks * (exp(-behind * 9.0) + smoothstep(0.93, 1.0, behind)));
				w.foam.y = max(w.foam.y, breaks * exp(-behind * 2.4) * (1.0 - behind));
			}
		}
		w.foam *= (smoothstep(-0.1, 0.55, sum) * 0.6 + 0.4) * open;
		w.crest = clamp(rise(sum), 0.0, 1.0) * open;
		w.height = rise(sum) * wave_height * open;
		w.slope = slope * 1.0625 * pow(clamp(0.5 + 0.5 * sum, 0.0, 1.0), 0.7) * wave_height * open;
		w.push = (lean - away * w.crest * w.crest * 0.3) * wave_height * wave_lean * open;
	}
	float beach = smoothstep(74.0, 24.0, d) * (1.0 - smoothstep(6.0, 12.0, fine));
	if (beach > 0.0) {
		float width = max(mix(0.09, 0.16, smoothstep(10.0, 40.0, d)), min(fine * pace * 1.5, 0.4));
		float strong = size * face;
		float deep = clamp(bed, 0.0, 1.4);
		float room = min(0.06 + 0.4 * deep + 0.5 * deep * deep, 1.0) * breaker_height;
		float tall = strong * smoothstep(74.0, 17.0, d) * room * beach;
		float lift = breaker(s, width) * tall;
		float step_at = 0.012;
		float tilt = (breaker(fract(at + step_at), width) - breaker(fract(at - step_at), width)) / (2.0 * step_at);
		tilt = clamp(tilt, -5.0, 5.0);
		float broken = smoothstep(21.0, 12.0, d + (strong - 0.7) * -14.0) * smoothstep(0.3, 0.6, strong);
		float spill = max(smoothstep(1.0 - width * 0.75, 1.0 - width * 0.2, s), exp(-s * 18.0));
		w.foam.x = max(w.foam.x, broken * spill);
		w.foam.y = max(w.foam.y, broken * exp(-s * 2.2) * (1.0 - smoothstep(0.7, 1.0, s)));
		w.crest = max(w.crest, clamp(lift * 1.25, 0.0, 1.0));
		w.height += lift;
		w.slope += tilt * tall * pace * away;
		w.push -= away * lift * 0.8 * wave_lean;
	}
	return w;
}

float wash_shape(float s) {
	return smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.24, 0.92, s));
}

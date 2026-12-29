shader_type spatial;
render_mode shadows_disabled, cull_disabled, depth_prepass_alpha;

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 foam : source_color = vec3(0.8, 0.86, 0.82);
uniform vec3 shade : source_color = vec3(0.46, 0.62, 0.62);
uniform vec3 water : source_color = vec3(0.2, 0.42, 0.43);
uniform float half_width = 2.0;
instance uniform float power : hint_range(0.0, 1.5) = 0.0;
instance uniform float along = 0.0;

const vec2 SIDE[8] = vec2[8](vec2(-2.1, 0.02), vec2(-1.45, 0.17), vec2(-0.85, 0.34), vec2(-0.35, 0.56), vec2(0.06, 0.66), vec2(0.4, 0.5), vec2(0.44, 0.2), vec2(0.2, -0.2));

varying float wide;
varying float turn;
varying float lump;

float finger(float w) {
	return 0.3 * w * w + 0.3 * sin(w * 2.7 + TIME * 1.3 + along * 0.13) + 0.17 * sin(w * 6.1 - TIME * 2.9) + 0.08 * sin(w * 12.0 + TIME * 4.1);
}

vec2 side_at(float v) {
	float at = clamp(v, 0.0, 0.9999) * 7.0;
	int i = int(at);
	float t = at - float(i);
	vec2 a = SIDE[max(i - 1, 0)];
	vec2 b = SIDE[i];
	vec2 c = SIDE[i + 1];
	vec2 d = SIDE[min(i + 2, 7)];
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - 3.0 * c + d - a) * t * t * t);
}

float lump_at(float w, float v) {
	float big = textureLod(sea_noise, vec2(w * 0.31 + 0.2, v * 0.55 - TIME * 0.62), 1.0).g;
	float small = textureLod(sea_noise, vec2(w * 0.8, v * 1.3 - TIME * 1.1 + 0.4), 1.0).g;
	return big * 0.65 + small * 0.35;
}

vec3 place(float w, float v) {
	vec2 side = side_at(v);
	float ends = pow(max(1.0 - pow(abs(w), 3.5), 0.0), 0.8);
	float heave = 1.0 + 0.15 * sin(w * 3.7 + TIME * 4.2) + 0.07 * sin(w * 8.3 - TIME * 6.0);
	float high = side.y * ends * mix(1.0, heave, smoothstep(0.2, 0.55, v)) * power;
	float push = (lump_at(w, v) - 0.42) * 0.46 * smoothstep(0.18, 0.6, v) * min(power, 1.0) * mix(0.25, 1.0, ends);
	vec2 out_way = normalize(vec2(side.x + 0.25, side.y - 0.12) + vec2(0.0001));
	return vec3(w * half_width * (0.86 + 0.05 * power), high + push * max(out_way.y, 0.15), finger(w) - side.x * mix(0.7, 1.0, ends) - push * out_way.x - 0.15);
}

void vertex() {
	wide = UV.x;
	turn = UV.y;
	lump = lump_at(wide, turn);
	vec3 here = place(wide, turn);
	vec3 right = place(wide + 0.03, turn) - here;
	vec3 onward = place(wide, min(turn + 0.02, 1.0)) - place(wide, turn - 0.02);
	VERTEX = here;
	NORMAL = normalize(cross(right, onward));
}

void fragment() {
	float strands = texture(sea_noise, vec2(wide * 0.62, turn * 0.7 - TIME * 0.62)).g;
	float fine = texture(sea_noise, vec2(wide * 1.7 + 0.3, turn * 2.0 - TIME * 1.15)).g;
	float mixed = strands * 0.6 + fine * 0.4;
	float tail = smoothstep(0.1, 0.34, turn + (mixed - 0.5) * 0.5);
	float rim = smoothstep(1.0, 0.84, abs(wide) + (fine - 0.5) * 0.3);
	if (power < 0.02) {
		discard;
	}
	ALPHA = tail * rim;
	float white = max(smoothstep(0.5, 0.62, mixed + (turn - 0.4) * 1.0), smoothstep(0.045, 0.02, abs(strands - 0.47)) * smoothstep(0.05, 0.3, turn) * 0.75);
	float low = smoothstep(0.3, 0.52, lump * 0.7 + fine * 0.3);
	vec3 froth = mix(shade, foam, low);
	ALBEDO = mix(water * (0.8 + 0.6 * strands), froth, white);
	BACKLIGHT = vec3(0.2, 0.24, 0.22) * white;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
}

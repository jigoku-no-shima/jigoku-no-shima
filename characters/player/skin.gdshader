shader_type spatial;

const float TILE = 0.125;

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform sampler2D hands : source_color, filter_linear_mipmap;
uniform float glow = 0.9;
uniform vec2 look = vec2(0.0);
uniform vec3 gourd_out = vec3(0.0);
uniform vec3 gourd_swing = vec3(0.0);
uniform bool hide_cords = false;
uniform bool hide_feet = false;
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float mouth : hint_range(0.0, 1.0) = 0.0;
uniform mat4 to_head = mat4(1.0);

varying vec3 spot;

vec3 eye(vec2 at, float side, float rim) {
	vec3 ink = vec3(0.004, 0.008, 0.014);
	vec3 col = vec3(0.104, 0.47, 0.528);
	float closed = 0.4 * at.x * at.x - 0.5;
	float lid = mix(0.5 + 0.3 * at.x, closed, blink);
	float lower = mix(-1.2, closed, blink);
	float above = smoothstep(lower - rim, lower + rim, at.y);
	float open_part = (1.0 - smoothstep(lid - rim, lid + rim, at.y)) * above;
	float ball = length(at / vec2(0.92, 0.9));
	float thick = mix(0.24, 0.15, blink);
	float lash = (1.0 - smoothstep(lid + thick - rim, lid + thick + rim, at.y)) * above;
	col = mix(col, ink, (1.0 - smoothstep(1.0 - rim, 1.0 + rim, ball)) * lash);
	float white = (1.0 - smoothstep(0.86 - rim, 0.86 + rim, ball)) * open_part;
	vec2 iris = at + vec2(0.1, 0.02) - vec2(look.x * side, look.y);
	float ring = length(iris / vec2(0.92, 1.0));
	vec3 inside = vec3(0.9, 0.84, 0.67);
	inside = mix(inside, vec3(0.1, 0.02, 0.003), 1.0 - smoothstep(0.6 - rim, 0.6 + rim, ring));
	inside = mix(inside, mix(vec3(0.93, 0.46, 0.025), vec3(0.58, 0.12, 0.006), smoothstep(-0.45, 0.45, iris.y)), 1.0 - smoothstep(0.53 - rim, 0.53 + rim, ring));
	inside = mix(inside, ink, 1.0 - smoothstep(0.34 - rim, 0.34 + rim, length(iris / vec2(0.6, 1.0))));
	inside = mix(inside, vec3(1.0), 1.0 - smoothstep(0.13 - rim, 0.13 + rim, length(iris - vec2(0.17, 0.2))));
	inside *= 1.0 - 0.45 * smoothstep(lid - 0.2, lid - 0.12, at.y);
	return mix(col, inside, white);
}

float stroke(vec2 at, float reach, float bend, float thick) {
	float part = at.x / reach;
	float wide = thick * sqrt(max(1.0 - part * part, 0.0));
	float soft = clamp(fwidth(at.y), 0.0001, 0.004);
	float seen = min(thick / soft, 1.0);
	return (1.0 - smoothstep(wide - soft, wide + soft, abs(at.y - bend * part * part))) * step(abs(part), 1.0) * seen;
}

vec2 leaning(vec2 at, vec2 middle) {
	vec2 off = at - middle;
	return vec2(off.x + off.y * 0.35, off.y - off.x * 0.35) * 0.944;
}

void vertex() {
	spot = VERTEX;
	int part = int(UV2.x * 4.0 + 0.5);
	if (part == 1) {
		VERTEX += gourd_out + gourd_swing * UV2.y;
	} else if ((part == 2 && hide_cords) || (part == 3 && hide_feet)) {
		VERTEX = vec3(0.0, 0.4, 0.0);
	}
}

void fragment() {
	vec4 paint = texture(skin, UV);
	ALBEDO = paint.rgb;
	ROUGHNESS = 0.95;
	vec2 tile = vec2(UV.x, 1.0 - UV.y) / TILE;
	if (UV.y >= 0.0 && tile.x < 2.0 && tile.y < 1.0) {
		vec2 at = fract(tile) * 2.0 - 1.0;
		float rim = clamp(length(fwidth(tile)) * 2.0, 0.01, 0.5);
		ALBEDO = eye(at, tile.x < 1.0 ? 1.0 : -1.0, rim);
		ROUGHNESS = mix(0.35, 0.95, blink);
	} else if (UV.y < 0.0) {
		ALBEDO = texture(hands, UV + vec2(0.0, 1.0)).rgb;
	} else {
		EMISSION = paint.rgb * smoothstep(0.02, 0.4, 1.0 - paint.a) * glow;
	}
	if (UV2.y > 0.5) {
		vec2 at = vec2(UV2.x * 2.0, 0.77 + (UV2.y - 1.0) * 0.2);
		vec2 side = vec2(abs(at.x), at.y);
		float marks = max(stroke(leaning(side, vec2(0.0925, 0.8425)), 0.021, 0.0016, 0.0026), stroke(leaning(side, vec2(0.0925, 0.8290)), 0.016, 0.0014, 0.0023));
		vec3 pale = vec3(0.397, 0.814, 0.738);
		ALBEDO = mix(ALBEDO, pale, marks);
		EMISSION = pale * marks * glow;
		float closed = 1.0 - smoothstep(0.0, 0.25, mouth);
		ALBEDO *= 1.0 - 0.22 * stroke(at - vec2(0.001, 0.8105), 0.009, 0.0008, 0.0016) * closed;
		ALBEDO = mix(ALBEDO, vec3(0.006, 0.045, 0.075), stroke(at - vec2(0.001, 0.8178 + at.x * 0.05), 0.0195, 0.0026, 0.0019) * closed);
	}
	if (mouth > 0.0) {
		vec3 face = (to_head * vec4(spot, 1.0)).xyz;
		vec2 lips = (face.xy - vec2(0.0, 0.818)) / vec2(mix(0.02, 0.0165, mouth), 0.017 * mouth + 0.0005);
		float ring = length(lips);
		float soft = clamp(fwidth(ring), 0.02, 0.6);
		float front = step(0.05, face.z);
		ALBEDO = mix(ALBEDO, vec3(0.02, 0.2, 0.28), (1.0 - smoothstep(1.3 - soft, 1.3 + soft, ring)) * front);
		ALBEDO = mix(ALBEDO, mix(vec3(0.03, 0.006, 0.012), vec3(0.3, 0.05, 0.06), smoothstep(0.1, -0.9, lips.y)), (1.0 - smoothstep(1.0 - soft, 1.0 + soft, ring)) * front);
	}
}

shader_type spatial;
render_mode cull_disabled;

const float WIDE = 2.36;
const float TALL = 2.4;

uniform vec3 color : source_color = vec3(0.92, 0.88, 0.8);
uniform float t = 0.0;
uniform float wind = 0.0;
uniform float torn = 0.0;
uniform float away = 0.0;
uniform mat4 boom = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, -2.4, 0.0, 1.0));
uniform vec3 down = vec3(0.0, -1.0, 0.0);
uniform vec3 blow = vec3(0.0, 0.0, -1.0);
uniform int cut = 0;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 dirt : source_color = vec3(0.66, 0.55, 0.4);
uniform vec4 patch = vec4(0.3, 0.2, 0.2, 0.15);

varying vec2 flat_place;

vec3 held(float x, float v) {
	float across = sin(3.14159 * clamp(x / WIDE + 0.5, 0.0, 1.0));
	float belly = 0.62 * wind * 4.0 * v * (1.0 - v) * (0.3 + 0.7 * across);
	float ripple = (0.012 + 0.03 * wind) * sin(x * 5.0 + t * (3.0 + 5.0 * wind) + v * 6.0) * sin(3.14159 * v);
	ripple += 0.035 * wind * sin(t * 13.0 - v * 9.0 + x * 2.0) * pow(1.0 - across, 2.0) * sin(3.14159 * v);
	vec3 low = (boom * vec4(x, 0.0, 0.0, 1.0)).xyz;
	vec3 at = mix(vec3(x, 0.0, 0.0), low, v);
	at.x *= 1.0 - 0.05 * wind * sin(3.14159 * v);
	at.z -= belly + ripple;
	return at;
}

vec3 strip(vec3 from, float along, float across, float seed) {
	vec3 at = from;
	float phase = seed * 6.283;
	for (int i = 0; i < 6; i++) {
		float s = (float(i) + 0.5) / 6.0 * along;
		float lean = wind * (0.95 + 0.45 * seed) + 0.06;
		lean += (0.05 + 0.5 * wind) * sin(t * (6.0 + 5.0 * wind) - s * 5.5 + phase + across * 1.2) * min(s * 1.6, 1.0);
		float sway = (0.04 + 0.22 * wind) * sin(t * (4.1 + 2.0 * seed) - s * 3.0 + phase * 1.7) * min(s * 1.5, 1.0);
		vec3 dir = down * cos(lean) + blow * sin(lean) + vec3(sway, 0.0, 0.0);
		at += normalize(dir) * along / 6.0;
	}
	return at;
}

void vertex() {
	flat_place = cut == 2 ? vec2(VERTEX.z, -VERTEX.y) / WIDE + vec2(0.4, 0.0) : vec2(VERTEX.x / WIDE + 0.5, -VERTEX.y / TALL);
	if (cut == 0) {
		VERTEX = held(VERTEX.x, -VERTEX.y / TALL);
	} else if (cut == 1) {
		float x = VERTEX.x;
		vec3 whole = held(x, -VERTEX.y / TALL);
		float open = COLOR.r;
		float kind = COLOR.g;
		float middle = (COLOR.b - 0.5) * WIDE;
		float seed = UV2.y;
		float across = (x - middle) * 6.0;
		float k = smoothstep(open, open + 0.16, torn);
		vec3 loose;
		if (kind < 0.25) {
			loose = strip(vec3(x, 0.0, 0.0), UV2.x, across, seed);
		} else if (kind > 0.75) {
			loose = strip(held(x, 1.0), UV2.x, across, seed);
		} else {
			float fly = max(torn - open, 0.0) * 2.4 + away * 2.0;
			float turn = fly * (5.0 + 4.0 * seed) + t * 1.5 * step(0.001, fly);
			vec3 centre = vec3(middle, -COLOR.a * TALL, -0.4) + blow * fly * (6.0 + 3.0 * seed) - down * (1.6 * fly - 1.1 * fly * fly) + vec3((seed - 0.5) * 2.0 * fly, 0.0, 0.0);
			float size = 1.0 - smoothstep(0.75, 1.05, fly);
			vec2 local = vec2(x - middle, 0.5 - UV2.x) * size;
			local.y += 0.12 * sin(local.x * 9.0 + t * 12.0) * size;
			loose = centre + vec3(local.x * cos(turn * 0.7), local.y * cos(turn), local.y * sin(turn) + local.x * sin(turn * 0.7));
			k = smoothstep(open, open + 0.07, torn);
		}
		VERTEX = mix(whole, loose, k);
	} else {
		float low = clamp(-VERTEX.y / 1.1, 0.0, 1.0);
		float wave = sin(t * (5.0 + 5.0 * wind) + VERTEX.z * 5.0 + VERTEX.y * 4.0);
		VERTEX += blow * wind * low * (0.35 + 0.2 * wave) - down * wind * low * low * 0.16;
	}
}

void fragment() {
	float broad = texture(blots, flat_place * 0.55).r;
	float brush = texture(blots, flat_place * vec2(2.6, 0.7) + 0.37).r;
	vec2 off = abs(flat_place - patch.xy) - patch.zw * 0.5;
	float out_of = max(off.x, off.y);
	vec3 paint = mix(color, dirt, (1.0 - smoothstep(-0.004, 0.004, out_of)) * 0.6);
	paint *= 1.0 - 0.45 * (1.0 - smoothstep(0.004, 0.012, abs(out_of + 0.012)));
	paint = mix(paint, dirt * 0.8, smoothstep(0.84, 1.0, flat_place.y + (broad - 0.5) * 0.12) * 0.6);
	paint *= mix(0.84, 1.16, smoothstep(0.2, 0.8, broad)) * mix(0.9, 1.08, brush);
	paint *= mix(vec3(1.0), texture(weave, flat_place / 0.3).rgb * 4.0, 0.35);
	ALBEDO = paint;
	ROUGHNESS = 0.95;
	BACKLIGHT = paint * 0.55;
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}

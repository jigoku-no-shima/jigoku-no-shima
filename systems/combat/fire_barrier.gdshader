shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.3, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.85, 0.4);
uniform float height = 6.0;
uniform float rise = 1.0;
uniform float strength = 1.0;
uniform float period = 60.0;
uniform float near_start = 2.5;
uniform float near_end = 7.0;
uniform float seed = 0.0;
uniform float speed = 1.0;
uniform float layer = 1.0;
uniform float mesh_h = 6.0;
uniform vec4 flare_a = vec4(0.0);
uniform vec4 flare_s = vec4(0.0);
uniform float flare_w = 0.03;

varying vec3 wpos;
varying float y01;
varying vec3 lpos;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) * (1.0 / 16777215.0);
}

float vnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(vec2(mod(i.x, per), i.y));
	float b = hash(vec2(mod(i.x + 1.0, per), i.y));
	float c = hash(vec2(mod(i.x, per), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, per), i.y + 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p, float per) {
	float v = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 3; k++) {
		v += vnoise(p, per) * amp;
		p *= 2.0;
		per *= 2.0;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	y01 = (VERTEX.y + mesh_h * 0.5) / height;
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * speed;
	vec2 p = vec2(UV.x * period + seed, y01 * height * 0.5 - t * 2.2);
	float warp = fbm(p * vec2(0.5, 0.7) + vec2(seed, -t * 0.6), period * 0.5);
	p.x += (warp - 0.5) * 2.4;
	float n = fbm(p * vec2(1.0, 0.55), period);
	float lick = fbm(p * vec2(3.0, 0.8) + vec2(0.0, -t * 1.3), period * 3.0);
	float ang = atan(lpos.x, lpos.z) / 6.2831853;
	float boost = 0.0;
	for (int k = 0; k < 4; k++) {
		float dd = abs(fract(ang - flare_a[k] + 0.5) - 0.5);
		boost += flare_s[k] * exp(-(dd * dd) / (flare_w * flare_w));
	}
	float h = y01 / max(rise * (1.0 + 0.75 * boost), 0.001);
	float f = n * 0.75 + lick * 0.45 - h * 1.05 + 0.18 + (1.0 - smoothstep(0.0, 0.18, h)) * 0.3 + boost * 0.1;
	f -= smoothstep(0.78, 1.0, h) * 0.6;
	float fold = 1.0 - smoothstep(0.0, 0.3, abs(vnoise(p * vec2(4.0, 1.1) + vec2(0.0, -t * 0.8), period * 4.0) - 0.5) * 2.0);
	f -= fold * 0.08 * smoothstep(0.0, 0.2, f);
	float outer = smoothstep(0.0, 0.11, f);
	float mid = smoothstep(0.05, 0.27, f);
	float core = smoothstep(0.24, 0.52, f);
	vec3 col = color * mix(0.35, 0.8, smoothstep(0.0, 0.16, f));
	col = mix(col, mix(color, hot, 0.4) * 1.1, mid);
	col = mix(col, hot * 1.15, core);
	float a = outer * (0.4 + 0.35 * mid) * layer;
	float d = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	a *= smoothstep(near_start, near_end, d);
	ALBEDO = col * a * strength;
	ALPHA = a * 0.6 * min(strength, 1.0);
}

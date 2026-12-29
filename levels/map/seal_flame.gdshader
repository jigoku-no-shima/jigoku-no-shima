shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://levels/map/seal_swing.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.3, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.85, 0.4);
uniform float fire = 0.0;
uniform float burn_length = 3.0;
uniform vec3 snapped = vec3(-1.0);
uniform float eat_speed = 2.9;

varying flat float kind;
varying float side;

void vertex() {
	kind = floor(UV2.y + 0.5);
	side = abs(VERTEX.x);
	if (kind < 2.5) {
		vec3 base = VERTEX - vec3(0.0, COLOR.r * 2.0, 0.0);
		VERTEX = swing(base, anchor_height(kind), snapped[int(kind)]) + vec3(0.0, COLOR.r * 2.0, 0.0);
	}
}

void fragment() {
	float lit = fire - UV2.x;
	float grow = smoothstep(0.0, 0.45, lit) * (1.0 - 0.55 * smoothstep(0.8, 2.4, lit));
	if (kind > 2.5) {
		grow *= 1.0 - smoothstep(burn_length - 0.7, burn_length + 0.2, lit);
	} else {
		float cut = snapped[int(kind)];
		grow = cut > 0.0 ? grow * 1.3 * smoothstep(0.0, 0.35, side - cut * eat_speed) : grow;
	}
	float high = 1.0 - UV.y;
	vec2 p = vec2(UV.x * 2.6 + kind * 7.0, high * 1.7 - TIME * 2.6);
	p.x += (layered_noise(p * 0.6 + 9.0) - 0.5) * 1.3;
	float n = layered_noise(p);
	float lick = layered_noise(p * vec2(2.1, 1.2) + vec2(4.0, -TIME * 1.4));
	float h = high / max(grow * (0.55 + 0.75 * noise2(vec2(UV.x * 1.9 + kind * 3.0, TIME * 2.2))), 0.001);
	float f = n * 0.75 + lick * 0.45 - h * 1.05 + 0.2 + (1.0 - smoothstep(0.0, 0.25, h)) * 0.25;
	f -= smoothstep(0.75, 1.0, high) * 2.0;
	float outer = smoothstep(0.0, 0.05, f);
	float mid = smoothstep(0.2, 0.25, f);
	float core = smoothstep(0.42, 0.47, f);
	vec3 col = mix(color * 0.7, mix(color, hot, 0.5) * 1.1, mid);
	col = mix(col, hot * 1.3, core);
	ALBEDO = grow > 0.01 ? col * outer * (0.45 + 0.35 * mid) : vec3(0.0);
}

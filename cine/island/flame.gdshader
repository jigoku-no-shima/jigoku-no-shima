shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

instance uniform float strength = 1.0;
instance uniform float clock = 0.0;

varying float rise;
varying float seed;

void vertex() {
	seed = float(INSTANCE_ID) * 3.7 + NODE_POSITION_WORLD.x;
	rise = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	vec2 way = length(VERTEX.xz) > 0.001 ? normalize(VERTEX.xz) : vec2(0.0);
	float girth = sqrt(rise) * pow(1.0 - rise, 0.8) * 1.75;
	float lick = noise(vec2(way.x * 2.0 + way.y * 1.3 + seed, rise * 3.0 - clock * 2.6)) - 0.45;
	VERTEX.xz = way * 0.5 * girth * (1.0 + lick * 1.5 * rise);
	VERTEX.x += (noise(vec2(rise * 2.2 - clock * 1.7, seed)) - 0.5) * rise * 0.9;
	VERTEX.z += (noise(vec2(rise * 2.2 - clock * 1.5, seed + 9.0)) - 0.5) * rise * 0.9;
	VERTEX.y = rise * (0.75 + 0.35 * noise(vec2(clock * 2.2, seed))) * min(strength, 1.6);
	VERTEX.xz *= min(strength, 1.3);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float facing = clamp(abs(dot(n, VIEW)), 0.0, 1.0);
	float heat = pow(facing, 1.6) * (1.15 - rise * 0.95);
	float stepped = floor(heat * 5.0 + 0.5) / 5.0;
	heat = mix(heat, stepped, 0.7);
	ALBEDO = spirit_fire(heat) * (0.75 + 0.35 * strength) * smoothstep(0.0, 0.1, rise);
}

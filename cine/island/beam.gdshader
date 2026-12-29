shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float width = 13.0;
instance uniform float strength = 1.0;
instance uniform float clock = 0.0;
instance uniform float height = 30.0;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	float far = length(to);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x));
	float k = VERTEX.y + 0.5;
	vec3 at = NODE_POSITION_WORLD + side * VERTEX.x * width * max(1.0, far / 350.0) + vec3(0.0, k * height, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float k = 1.0 - UV.y;
	float across = abs(UV.x * 2.0 - 1.0);
	float sway = (noise(vec2(k * height * 0.12 - clock * 1.3, NODE_POSITION_WORLD.x)) - 0.5) * 0.5 * k;
	float core_line = max(1.0 - abs(UV.x * 2.0 - 1.0 + sway) * 2.6, 0.0);
	float veil = pow(max(1.0 - across, 0.0), 2.0);
	float streak = noise(vec2(UV.x * 7.0, k * height * 0.16 - clock * 2.4));
	float heat = (veil * 0.35 + core_line * core_line * 0.75) * (0.45 + 0.8 * streak) * pow(1.0 - k, 1.4) * smoothstep(0.0, 0.05, k);
	ALBEDO = spirit_fire(heat) * strength * 1.2 * smoothstep(1.0, 0.75, across);
}

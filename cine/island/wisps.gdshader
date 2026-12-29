shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float count = 14.0;
uniform float radius = 7.0;
uniform float rise = 34.0;
uniform float speed = 0.09;
uniform float size = 0.55;
uniform float lean = 0.0;
uniform vec3 tint : source_color = vec3(0.35, 0.8, 1.0);
instance uniform float strength = 1.0;
instance uniform float clock = 0.0;

varying float life;

void vertex() {
	int id = INSTANCE_ID;
	float a = hash(ivec2(id, 11));
	float b = hash(ivec2(id, 23));
	life = fract(float(id) / count + clock * speed * (0.7 + 0.6 * b));
	float turn = a * 6.2831 + life * (3.0 + 3.0 * b);
	float wide = radius * (0.35 + 0.65 * b) * (1.0 - 0.45 * life);
	vec3 at = NODE_POSITION_WORLD + vec3(cos(turn) * wide + lean * life * life, life * rise, sin(turn) * wide);
	float far = length(CAMERA_POSITION_WORLD - at);
	float big = size * (0.6 + 0.8 * a) * smoothstep(0.0, 0.12, life) * (1.0 - life) * max(1.0, far / 220.0) * min(strength, 1.4);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + VERTEX * big * vec3(1.0, 1.9, 1.0), 1.0);
}

void fragment() {
	ALBEDO = tint * 1.8 * strength;
}

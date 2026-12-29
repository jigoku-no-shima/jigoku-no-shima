shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float strength = 0.4;
uniform vec3 tint : source_color = vec3(0.25, 0.6, 0.75);

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 right = normalize(cross(up, CAMERA_POSITION_WORLD - origin));
	vec3 at = origin + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + MODEL_MATRIX[1].xyz * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float shape = smoothstep(0.0, 0.7, across) * smoothstep(0.0, 0.2, UV.y) * pow(1.0 - UV.y, 1.4);
	float wave = 0.55 + 0.45 * noise(vec2(UV.x * 3.0 + clock * 0.3, clock * 0.5));
	ALBEDO = tint * strength;
	ALPHA = shape * wave;
}

shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/cloth_push.gdshaderinc"

uniform float hangs_from = 0.0;
uniform float rope_half = 0.0;
instance uniform vec2 bow = vec2(0.0);

vec3 hung(vec3 spot, mat4 model, float slack, float rise) {
	float along = rope_half > 0.0 ? min(abs(spot.x) / rope_half, 1.0) : 1.0;
	return shoved(spot, model, slack, rise) + vec3(0.0, bow.y, bow.x) * (1.0 - along * along);
}

#define shoved hung
#define KIT_HANGS
#include "res://assets/paint/kit.gdshaderinc"

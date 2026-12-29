shader_type spatial;

#include "res://assets/terrain/moss.gdshaderinc"

uniform sampler2D side_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float size = 4.0;
uniform float wet_line = 1.15;

varying vec3 place;
varying vec3 facing;
varying float high;
varying flat vec2 patch;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	high = VERTEX.y / (0.8 * length(VERTEX.xz) + VERTEX.y + 0.05);
	patch = fract(MODEL_MATRIX[3].xz * vec2(0.373, 0.619));
}

void fragment() {
	vec3 way = normalize(facing);
	vec3 share = pow(abs(way), vec3(5.0));
	share /= share.x + share.y + share.z;
	vec3 at = place / size;
	vec3 paint = texture(side_paint, vec2(at.z, -at.y) + patch).rgb * share.x
			+ texture(side_paint, vec2(at.x, -at.y) + patch.yx).rgb * share.z
			+ texture(top_paint, at.xz + patch).rgb * 1.55 * share.y;
	float brush = clamp(paint.g * 3.2, 0.0, 1.0);
	paint *= tint * mix(0.88, 1.12, smoothstep(-0.6, 0.8, way.y));
	paint = mossy(paint, place, way.y, high, brush);
	float wet = smoothstep(0.35, -0.1, place.y - wet_line + (brush - 0.6) * 0.5);
	ALBEDO = paint * mix(1.0, 0.5, wet);
	ROUGHNESS = mix(0.95, 0.5, wet);
	SPECULAR = 0.3;
}

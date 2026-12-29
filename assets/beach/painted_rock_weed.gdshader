shader_type spatial;

uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.12, 0.17, 0.08);
uniform vec3 light : source_color = vec3(0.33, 0.4, 0.17);
uniform sampler2D side_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float size = 4.0;
uniform float wet_line = 1.15;

varying vec3 place;
varying vec3 facing;
varying flat vec2 patch;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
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
	vec2 hang = vec2(place.x + place.z, place.y * 0.28);
	float broad = texture(blots, hang * 0.45).r;
	float strand = texture(blots, hang * vec2(1.7, 1.0) + 0.3).r;
	float cover = UV.x * 1.7 - 0.25 + (broad - 0.5) * 0.9 + (strand - 0.5) * 0.7;
	paint = mix(paint, paint * vec3(0.62, 0.7, 0.5), smoothstep(-0.25, 0.0, cover));
	paint = mix(paint, mix(dark, light, clamp((strand - 0.5) * 1.8 + 0.45, 0.0, 1.0)), smoothstep(0.0, 0.12, cover));
	float wet = smoothstep(0.35, -0.1, place.y - wet_line + (brush - 0.6) * 0.5);
	ALBEDO = paint * mix(1.0, 0.5, wet);
	ROUGHNESS = mix(0.95, 0.5, wet);
	SPECULAR = 0.3;
}

shader_type spatial;

uniform sampler2D side_paint : filter_linear_mipmap, repeat_enable;
uniform sampler2D top_paint : filter_linear_mipmap, repeat_enable;
uniform float side_size = 6.5;
uniform float top_size = 7.0;
uniform vec3 dark : source_color = vec3(0.07, 0.07, 0.08);
uniform vec3 middle : source_color = vec3(0.155, 0.155, 0.17);
uniform vec3 light : source_color = vec3(0.27, 0.265, 0.27);
uniform vec3 moss : source_color = vec3(0.15, 0.24, 0.1);
uniform float ink : hint_range(0.0, 1.0) = 0.75;
uniform float wetness : hint_range(0.0, 1.0) = 0.35;
uniform vec4 area_spots[10];
uniform vec4 area_tints[10];

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 share = pow(abs(normalize(facing)), vec3(6.0));
	share /= share.x + share.y + share.z;
	vec3 side = texture(side_paint, vec2(place.z, -place.y) / side_size).rgb * share.x + texture(side_paint, vec2(place.x, -place.y) / side_size).rgb * share.z;
	vec3 top = texture(top_paint, place.xz / top_size).rgb;
	float tone = side.r + top.r * share.y;
	float line = side.g + top.g * share.y;
	float wet = side.b;
	vec4 tint = vec4(0.25, 0.25, 0.25, 0.0);
	float sum = 0.25;
	for (int i = 0; i < 10; i++) {
		vec2 off = (place.xz - area_spots[i].xy) / area_spots[i].z;
		float near = max(1.0 - dot(off, off), 0.0);
		near *= near;
		tint += area_tints[i] * near;
		sum += near;
	}
	tint /= sum;
	vec3 color = mix(mix(dark, middle, smoothstep(0.1, 0.5, tone)), light, smoothstep(0.5, 0.95, tone)) * tint.rgb;
	float green = clamp(top.b * 1.4 * smoothstep(-0.2, 0.7, normalize(facing).y) + side.b * share.x * 0.6 + side.b * share.z * 0.6, 0.0, 1.0) * tint.a;
	color = mix(color, moss * (0.45 + tone * 0.75), green);
	color = mix(color, color * 0.72 + vec3(0.0, 0.002, 0.004), wet * wetness);
	ALBEDO = color * (1.0 - line * ink) * COLOR.rgb;
	ROUGHNESS = mix(0.95, 0.38, wet * wetness);
	SPECULAR = mix(0.25, 0.55, wet * wetness);
}

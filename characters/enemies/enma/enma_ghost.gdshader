shader_type spatial;
render_mode depth_prepass_alpha, cull_back, shadows_disabled, specular_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.05, 0.2, 0.42);
uniform vec3 pale : source_color = vec3(0.62, 0.92, 1.0);
uniform float shown : hint_range(0.0, 1.0) = 0.0;
uniform float foot = 0.0;
uniform float tall = 7.0;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float high = clamp((place.y - foot) / tall, 0.0, 1.0);
	float smoke = noise3(place * 1.3 + vec3(0.0, -TIME * 1.6, 0.0)) * 0.6 + noise3(place * 3.1 + vec3(0.0, -TIME * 2.4, 0.0)) * 0.4;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.7);
	float body = smoothstep(0.0, 0.42, high) * smoothstep(0.15, 0.6, shown * 1.25 - smoke * 0.55 + high * 0.1);
	ALBEDO = vec3(0.0);
	EMISSION = mix(deep, pale, clamp(rim * 1.15 + smoke * 0.18, 0.0, 1.0)) * (0.7 + rim * 1.5);
	ALPHA = clamp(body * (0.42 + rim * 0.55), 0.0, 1.0) * smoothstep(0.0, 0.25, shown);
	FOG = vec4(0.0);
}

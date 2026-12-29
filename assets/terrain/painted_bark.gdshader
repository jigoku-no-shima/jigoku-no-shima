shader_type spatial;

#include "res://assets/terrain/moss.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.2, 0.1, 0.07);
uniform vec3 light : source_color = vec3(0.42, 0.25, 0.18);
uniform vec3 grain = vec3(0.0, 1.0, 0.0);

varying vec3 place;
varying vec3 facing;
varying vec3 spot;
varying vec3 side;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	spot = VERTEX;
	side = NORMAL;
}

void fragment() {
	vec3 away = abs(side) * (1.0 - grain);
	vec3 across = (1.0 - grain) * step(away, vec3(max(away.x, max(away.y, away.z)) - 0.0001));
	vec2 at = vec2(dot(spot, across), dot(spot, grain) * 0.7) / 1.7 + fract(MODEL_MATRIX[3].xz * 0.37);
	vec3 paint = texture(strokes, at).rgb;
	vec3 color = mix(dark, light, smoothstep(0.1, 0.9, paint.r)) * (1.0 - paint.g * 0.55);
	ALBEDO = mossy(color, place, normalize(facing).y, 0.5, paint.r);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}

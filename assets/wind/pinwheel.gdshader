shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"

varying vec3 paint;

void vertex() {
	paint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	vec2 spot = MODEL_MATRIX[3].xz;
	float side = dot(spot, vec2(-WIND_WAY.y, WIND_WAY.x));
	float beat = (TIME - dot(spot, WIND_WAY) / GUST_SPEED + 0.5 * sin(side * 0.13)) / GUST_EVERY + 100.0;
	float turns = floor(3.0 + 6.0 * wind_chance(int(floor(beat))));
	float angle = TAU * (turns * smoothstep(0.2, 7.0, fract(beat) * GUST_EVERY) + 0.12 * TIME + fract(spot.x * 0.37));
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	VERTEX.xy = turn * VERTEX.xy;
	NORMAL.xy = turn * NORMAL.xy;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.95;
}

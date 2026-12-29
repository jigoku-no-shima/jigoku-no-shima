shader_type spatial;
render_mode specular_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"

const float SEA = 0.543;

uniform vec4 lamps[5];
uniform float crater = 0.0;
uniform float clock = 0.0;
uniform float windows = 0.0;
uniform vec3 crater_place = vec3(313.0, 74.0, 73.0);
uniform vec3 crater_color : source_color = vec3(1.0, 0.22, 0.07);
uniform vec3 foam_color : source_color = vec3(0.62, 0.72, 0.8);
uniform float lamp_reach = 62.0;
uniform float crater_reach = 95.0;

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

float shine(vec3 to, vec3 n, float reach) {
	float far = length(to);
	float fall = max(1.0 - far / reach, 0.0);
	return fall * fall * clamp(dot(n, to / far) * 0.75 + 0.25, 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 paint = COLOR.rgb;
	if (UV.y > 0.5) {
		float cliff = smoothstep(0.72, 0.6, n.y);
		float bend = noise(place.xz * 0.03) * 5.0 + place.y * 0.42;
		float layer = noise(vec2(floor(bend) * 7.3, 3.0));
		float seam = smoothstep(0.82, 0.98, fract(bend));
		paint *= mix(1.0, (0.62 + 0.72 * layer) * (1.0 - 0.45 * seam), cliff);
		float shore = UV.x * 64.0;
		float reach = 2.2 + 1.8 * sin(clock * 0.7 + noise(place.xz * 0.05) * 14.0);
		float lace = noise(place.xz * 0.45 + vec2(clock * 0.3, 0.0)) * 1.6;
		float wet = smoothstep(9.0, 2.0, shore) * step(place.y, SEA + 4.0);
		paint *= 1.0 - 0.35 * wet;
		float foam = step(shore + lace, reach) * step(place.y, SEA + 3.0);
		paint = mix(paint, foam_color, foam * 0.8);
	}
	vec3 light = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		if (lamps[i].w > 0.0) {
			light += mix(flame, fringe, 0.3) * 1.1 * lamps[i].w * shine(lamps[i].xyz - place, n, lamp_reach);
		}
	}
	light += crater_color * crater * 3.0 * shine(crater_place - place, n, crater_reach);
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	EMISSION = (paint * 2.2 + 0.05) * light;
	EMISSION = mix(COLOR.rgb * 2.4 * windows, EMISSION, COLOR.a);
}

shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

#include "res://ui/travel/spirit_fire.gdshaderinc"

uniform float clock = 0.0;
uniform float edge = 0.0;
uniform float fade = 1.0;
uniform vec3 water : source_color = vec3(0.4, 0.62, 0.68);
uniform vec3 foam : source_color = vec3(1.0, 0.95, 0.88);

uniform float deep = 0.055;
uniform vec4 head = vec4(-0.03, -0.44, 0.2, 0.0);
uniform vec4 trunk = vec4(-0.36, 0.0, 0.17, 0.0);
uniform vec4 legs = vec4(0.0, 0.66, 0.17, 0.0);

varying vec2 spot;

float layered(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.3 + 11.0) * 0.4;
}

float torn(float x) {
	return (layered(vec2(x * 0.55, 3.0)) - 0.5) * 1.6 + (layered(vec2(x * 2.4, 9.0)) - 0.5) * 0.35;
}

float from_line(vec2 p, vec4 line) {
	return length(vec2(p.x, p.y - clamp(p.y, line.x, line.y))) - line.z;
}

float from_body(vec2 p) {
	return min(length(p - head.xy) - head.z, min(from_line(p, trunk), from_line(p, legs)));
}

float reached(vec2 p) {
	return p.y + torn(p.x) - edge - 0.3 * (1.0 - smoothstep(0.0, 0.5, from_body(p)));
}

void vertex() {
	spot = VERTEX.xz;
	VERTEX.y += deep * smoothstep(0.0, 1.6, reached(spot)) * smoothstep(0.25, 1.3, from_body(spot)) - 0.012 * (1.0 - smoothstep(0.0, 0.4, from_body(spot)));
}

void fragment() {
	float inside = reached(spot);
	float gap = from_body(spot);
	float lace = layered(spot * 3.2 + vec2(0.0, clock * 0.35));
	float rim = smoothstep(0.0, 0.03, inside) * (1.0 - smoothstep(0.07, 0.1 + lace * 0.3, inside));
	float web = smoothstep(0.54, 0.58, lace) * (1.0 - smoothstep(0.6, 3.6, inside)) * step(0.0, inside);
	float collar = smoothstep(0.0, 0.03, inside) * (1.0 - smoothstep(0.03, 0.05 + lace * 0.16, gap));
	float white = clamp(max(rim, collar) + web * 0.8, 0.0, 1.0);
	float film = smoothstep(0.0, 0.05, inside);
	ALBEDO = mix(water, foam, white);
	ALPHA = max(film * 0.58, white * 0.95) * fade * smoothstep(0.0, 0.8, 5.5 - abs(spot.x)) * smoothstep(-0.02, 0.02, gap);
	ROUGHNESS = mix(0.38, 0.95, white);
	SPECULAR = 0.25 * (1.0 - white);
	EMISSION = foam * white * 0.22;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((noise(spot * 5.0 + clock) - 0.5) * 0.25 * film, 1.0, (noise(spot * 5.0 - clock + 8.0) - 0.5) * 0.25 * film)), 0.0)).xyz);
}

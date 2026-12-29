shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"
#include "res://ui/travel/burn_open.gdshaderinc"

const float ROLLER = 8.0;

uniform vec2 size = vec2(980.0, 612.0);
uniform vec2 from = vec2(300.0, 200.0);
uniform vec3 deep : source_color = vec3(0.055, 0.075, 0.1);
uniform vec3 mist : source_color = vec3(0.13, 0.18, 0.225);
uniform vec3 wood : source_color = vec3(0.1, 0.075, 0.08);
uniform vec3 cap : source_color = vec3(0.62, 0.7, 0.74);

float cloud(vec2 p) {
	return noise(p * vec2(0.006, 0.013)) * 0.5 + noise(p * vec2(0.017, 0.034) + 30.0) * 0.3 + noise(p * vec2(0.05, 0.09) + 70.0) * 0.2;
}

void fragment() {
	vec2 p = UV * size;
	vec2 at = p - size * 0.5;
	vec2 half_box = size * 0.5 - PAD;
	float pixel = fwidth(p.y);

	float torn = (noise(vec2(p.x * 0.021, sign(at.y) * 9.0 + 20.0)) - 0.5) * 6.0 + (noise(vec2(p.x * 0.13, sign(at.y) * 5.0 + 40.0)) - 0.5) * 3.0;
	float sheet = max(abs(at.y) - half_box.y - torn, abs(at.x) - half_box.x);
	float fibre = noise(vec2(p.x * 0.02, p.y * 0.7)) * 0.5 + noise(vec2(p.x * 0.4, p.y * 0.05)) * 0.5;
	float wash = smoothstep(0.25, 0.8, cloud(p));
	vec3 paper = mix(deep, mist, wash * 0.75 + fibre * 0.16);
	float rim = smoothstep(-46.0, 0.0, sheet);
	paper *= 1.0 - rim * 0.55;

	vec4 color = vec4(0.0, 0.0, 0.0, 1.0) * smoothstep(20.0, 0.0, sheet) * 0.4;
	color = over(color, paper, cover_of(sheet, pixel) * 0.97);
	color = over(color, vec3(0.75, 0.88, 0.95), cover_of(abs(sheet + 5.0) - 0.45, pixel) * 0.2 * smoothstep(0.3, 0.7, noise(p * 0.05)));

	float tall = half_box.y + 11.0;
	float side = abs(at.x) - half_box.x;
	float across = side / ROLLER * sign(at.x);
	float rod = max(abs(side) - ROLLER, abs(at.y) - tall);
	float shine = 0.4 + 0.9 * pow(max(1.0 - abs(across + 0.3), 0.0), 1.4);
	float ends = max(smoothstep(tall - 12.0, tall - 11.0, abs(at.y)), smoothstep(1.6, 0.6, abs(abs(at.y) - tall + 18.0)));
	color = over(color, vec3(0.0), smoothstep(9.0, 0.0, rod) * 0.35);
	color = over(color, mix(wood, cap, ends) * shine, cover_of(rod, pixel));

	float edge;
	float shown = opened(p, from, size, edge);
	edge *= smoothstep(12.0, 0.0, min(sheet, rod));
	COLOR = vec4(color.rgb * shown + spirit_fire(edge), max(color.a * shown, smoothstep(0.0, 0.5, edge))) * COLOR.a;
}

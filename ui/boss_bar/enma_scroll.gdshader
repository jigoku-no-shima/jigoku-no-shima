shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://ui/hud/ink.gdshaderinc"

const float ROLLER = 5.0;

uniform vec3 lacquer : source_color = vec3(0.045, 0.035, 0.04);
uniform vec3 cloth : source_color = vec3(0.56, 0.035, 0.045);
uniform vec3 gold : source_color = vec3(0.93, 0.69, 0.27);

instance uniform vec2 box = vec2(620.0, 34.0);
instance uniform float drawn : hint_range(0.0, 1.0) = 1.0;
instance uniform float fire : hint_range(0.0, 1.0) = 0.0;
instance uniform float iron : hint_range(0.0, 1.0) = 0.0;

float burn_at(float part, float rough) {
	return part * box.x + rough + 40.0 * smoothstep(0.99, 1.0, part) - 30.0 * smoothstep(0.02, 0.0, part);
}

vec4 roller(vec4 below, vec2 p, float at, float pixel) {
	float half_tall = box.y * 0.5 + 5.0;
	float across = (p.x - at) / ROLLER;
	float away = max(abs(p.x - at) - ROLLER, abs(p.y) - half_tall);
	float shine = 0.45 + 0.75 * pow(max(1.0 - abs(across + 0.25), 0.0), 1.5);
	vec3 wood = mix(lacquer * 2.2, gold, smoothstep(half_tall - 6.5, half_tall - 5.5, abs(p.y))) * shine;
	return over(below, wood, cover_of(away, pixel));
}

void fragment() {
	float hurt = COLOR.b;
	vec2 p = UV * (box + PAD * 2.0) - PAD - vec2(0.0, box.y * 0.5);
	float pixel = fwidth(p.y);
	float half_tall = box.y * 0.5;
	float reach = mix(ROLLER * 2.5, box.x, drawn);
	float rough = (noise(p * 0.11) - 0.5) * 15.0 + (noise(p * 0.4) - 0.5) * 5.0;
	float edge = burn_at(COLOR.r, rough);
	float lag = burn_at(max(COLOR.g, COLOR.r), rough);
	float started = smoothstep(1.0, 0.985, COLOR.r) * smoothstep(0.0, 0.004, max(COLOR.r, COLOR.g));

	float torn = (noise(vec2(p.x * 0.07, sign(p.y) * 9.0 + 20.0)) - 0.5) * 2.0 + (noise(vec2(p.x * 0.5, 3.0)) - 0.5);
	float sheet = max(abs(p.y) - half_tall - torn, max(-p.x, p.x - reach));
	float ash = max(abs(p.y) - half_tall * 0.72 - torn * 2.5, max(-p.x, p.x - reach + 3.0 + rough));
	vec4 color = vec4(vec3(1.0, 0.85, 0.6), 1.0) * smoothstep(2.6, 0.4, sheet) * 0.22 * step(p.x, edge);
	color = over(color, vec3(0.03, 0.025, 0.028), cover_of(ash, pixel) * 0.68);

	float band = half_tall - 7.0;
	vec3 paper = lacquer;
	float weave = noise(vec2(p.x * 0.03, p.y * 0.3)) * 0.45 + 0.75;
	float column = floor(p.x / 11.0);
	vec2 cell = vec2(p.x / 11.0, (p.y + band) / 5.2 + hash(ivec2(int(column), 41)));
	float row = hash(ivec2(int(column), int(floor(cell.y))));
	float mark = step(0.4, row) * smoothstep(0.1 + 0.2 * row, 0.02, abs(fract(cell.x) - 0.5 - 0.1 * (noise(p * 0.8) - 0.5))) * smoothstep(0.45, 0.15, abs(fract(cell.y) - 0.5));
	vec3 red = cloth * weave * (1.0 + 0.35 * smoothstep(band, -band, p.y)) * (1.0 - 0.45 * mark);
	red *= 1.0 + fire * (0.35 + 0.35 * noise(vec2(p.x * 0.02 - TIME * 0.7, p.y * 0.1)));
	paper = mix(paper, red, cover_of(abs(p.y) - band, pixel));
	float trim = cover_of(abs(abs(p.y) - band - 2.2) - 0.95, pixel);
	float glint = 0.75 + 0.45 * noise(vec2(p.x * 0.06 + TIME * 0.5, p.y));
	paper = mix(paper, gold * glint + flame * fire * 0.35, trim);
	paper = mix(paper, vec3(1.0, 0.8, 0.55), hurt * 0.45);
	float char_dark = smoothstep(13.0, 2.0, edge - p.x) * started;
	paper *= 1.0 - char_dark * 0.92;

	float whole = cover_of(sheet, pixel);
	color = over(color, paper, whole * cover_of(p.x - edge, pixel));
	vec4 rolled = roller(color, p, reach - ROLLER, pixel);
	color = mix(color, rolled, cover_of(p.x - edge, pixel));

	float smoulder = whole * step(edge, p.x) * smoothstep(0.0, 3.0, lag - p.x);
	float crack = smoothstep(0.42, 0.75, noise(p * vec2(0.2, 0.3) + vec2(0.0, TIME * 0.9)) * 0.7 + noise(p * 0.55) * 0.4);
	color = over(color, vec3(0.05, 0.02, 0.015), smoulder);
	color.rgb += spirit_fire(0.18 + 0.72 * crack) * smoulder;

	float line = whole * smoothstep(3.6, 0.0, abs(p.x - edge)) * started;
	color.rgb += spirit_fire(line * (0.75 + 0.25 * noise(vec2(p.y * 0.3, TIME * 4.0)))) * line;

	float here = smoothstep(-13.0, 0.0, p.x - edge) * smoothstep(9.0, 0.0, p.x - max(edge, lag)) * started;
	float along = fire * smoothstep(0.0, 14.0, p.x) * smoothstep(4.0, -6.0, p.x - min(edge, reach));
	float up = max(-p.y - half_tall + 3.0, 0.0);
	float heat = max(tongues(p.x, up + max(p.y + half_tall - 3.0, 0.0) * 0.45, 25.0) * here * smoothstep(half_tall - 1.0, half_tall - 9.0, p.y), tongues(p.x + 90.0, up, 19.0 * fire) * along * step(p.y, 3.0 - half_tall));
	color = vec4(color.rgb * (1.0 - smoothstep(0.1, 0.7, heat) * 0.6) + spirit_fire(heat), max(color.a, smoothstep(0.0, 0.7, heat) * 0.85));
	float halo = exp(-dot((p - vec2(edge, 0.0)) * vec2(0.055, 0.075), (p - vec2(edge, 0.0)) * vec2(0.055, 0.075))) * started * (0.3 + hurt * 0.5);
	halo *= smoothstep(PAD, PAD * 0.4, abs(p.y) - half_tall) * smoothstep(PAD, PAD * 0.4, max(-p.x, p.x - box.x));
	color.rgb += flame * halo * 0.6;

	for (int i = 0; i < 9; i++) {
		float life = fract(TIME * (0.35 + 0.3 * hash(ivec2(i, 3))) + hash(ivec2(i, 5)));
		float from = mix(edge, hash(ivec2(i, 7)) * min(edge, reach), fire * step(0.5, hash(ivec2(i, 9))));
		vec2 at = vec2(from + (hash(ivec2(i, 13)) - 0.3) * 34.0 * life + sin(TIME * 2.0 + float(i) * 2.4) * 3.0, half_tall * 0.5 - life * (half_tall * 1.5 + 24.0));
		float spark = clamp((1.9 * (1.0 - life * 0.6) - length(p - at)) / 1.2 + 0.5, 0.0, 1.0) * smoothstep(0.0, 0.15, life) * smoothstep(1.0, 0.6, life);
		color.rgb += mix(flame, core, 0.45) * spark * max(started, fire);
	}
	color = strapped(color, p + vec2(0.0, half_tall), box, iron, pixel);
	COLOR = color * COLOR.a;
}

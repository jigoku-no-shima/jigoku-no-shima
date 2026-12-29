shader_type spatial;
render_mode cull_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://characters/enemies/enma/enma_sheet.gdshaderinc"

uniform sampler2D ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D order : filter_nearest, repeat_disable;
uniform vec2 ends = vec2(-0.5, 1.0);
uniform float bend = 0.42;
uniform float height = 1.854;
uniform float back = 1.985;
uniform float deep = 0.765;
uniform float pitch = 0.29;
uniform float column_x = -0.16;
uniform float columns = 9.0;
uniform float seconds = 15.0;
uniform float name_seconds = 7.2;
uniform vec3 roll = vec3(1.16, 2.32, 1.22);
uniform vec3 roll_way = vec3(0.06, 0.08, 1.0);
uniform float held = 1.0;
uniform float moved = 0.0;
uniform float column = 0.0;
uniform float named = -1.0;
uniform float now = 0.0;
uniform float rested = 0.0;
uniform float cut = -1.0;
uniform float cut_at = 0.0;
uniform float heat = 0.0;
uniform vec2 heat_from = vec2(-0.14, 1.6);
uniform float heat_reach = 0.0;
uniform float soaks = 1.5;
uniform float thick = 0.012;
uniform float wraps_at = 0.098;
uniform float rises = 0.6;
uniform bool rolled = false;
uniform float starts = 0.0;

varying vec2 sheet;
varying vec2 cut_side;

vec3 hangs(float k, float v, float away) {
	vec3 turn = normalize(vec3(cos(rises), sin(rises), 0.0) - roll_way * dot(vec3(cos(rises), sin(rises), 0.0), roll_way));
	vec3 a = vec3(bend, height, away);
	vec3 d = roll + cross(turn, roll_way) * wraps_at + roll_way * v;
	vec3 b = a + vec3(0.36, 0.0, 0.0);
	vec3 c = d - turn * 0.28;
	vec3 at = mix(mix(mix(a, b, k), mix(b, c, k), k), mix(mix(b, c, k), mix(c, d, k), k), k);
	float middle = 1.0 - 4.0 * v * v / (deep * deep);
	return at - cross(roll_way, turn) * middle * 0.022 * sin(3.1416 * k);
}

float along_to(float k) {
	float gone = 0.0;
	vec3 last = hangs(0.0, 0.0, back - deep * 0.5);
	for (int i = 1; i <= 12; i++) {
		vec3 next = hangs(k * float(i) / 12.0, 0.0, back - deep * 0.5);
		gone += distance(last, next);
		last = next;
	}
	return gone;
}

float paper_at(float s) {
	return s < bend ? s : bend + along_to((s - bend) / (ends.y - bend));
}

float lifts(float s, float v) {
	float rim = deep * 0.5 - abs(v);
	float edge = 1.0 - smoothstep(0.0, 0.085, rim);
	float free = smoothstep(ends.x + 0.02, ends.x + 0.2, s) * (1.0 - smoothstep(bend - 0.3, bend, s));
	float wavy = 0.7 + 0.3 * sin(s * 11.0 + sign(v) * 1.7);
	return edge * edge * 0.026 * free * wavy;
}

vec3 lies(float s, float v) {
	float k = max(s - bend, 0.0) / (ends.y - bend);
	vec3 low = vec3(s < bend || held < 1.0 ? paper_at(s) : 0.0, height + lifts(s, v), back - deep * 0.5 + v);
	vec3 up = hangs(k, v, low.z);
	float curl = pow(k, 3.0) * 0.07 * (1.0 - held);
	return s < bend ? low : mix(low + vec3(0.0, curl, 0.0), up, held);
}

void vertex() {
	cut_side = UV2;
	if (rolled) {
		sheet = vec2(starts + UV.x, back - deep * 0.5 + UV.y);
	} else {
		float s = mix(ends.x, ends.y, UV.x);
		float v = (UV.y - 0.5) * deep;
		vec3 along = normalize(lies(s + 0.01, v) - lies(s - 0.01, v));
		vec3 across = normalize(lies(s, v + 0.01) - lies(s, v - 0.01));
		vec3 up = normalize(cross(across, along));
		VERTEX = lies(s, v) - up * thick * UV2.x;
		NORMAL = UV2.y > 1.5 ? along : (UV2.y > 0.5 ? across * sign(v) : (UV2.x > 0.5 ? -up : up));
		sheet = vec2(paper_at(s), back - deep * 0.5 + v);
	}
}

void fragment() {
	float u = (column_x - sheet.x) / pitch + moved + 0.5;
	float line = floor(u);
	bool is_name = abs(line - named) < 0.5;
	float picture = is_name ? columns - 1.0 : mod(line, columns - 1.0);
	vec2 spot = vec2((picture + fract(u)) / columns, (back - sheet.y) / deep);
	vec2 step_x = vec2(dFdx(u) / columns, -dFdx(sheet.y) / deep);
	vec2 step_y = vec2(dFdy(u) / columns, -dFdy(sheet.y) / deep);
	float covered = textureGrad(ink, spot, step_x, step_y).r;
	float order_here = textureLod(order, spot, 0.0).r;
	float reached = step(0.001, order_here);
	float written = order_here * (is_name ? name_seconds : seconds);
	float age = line < column - 0.5 ? 99.0 : (line > column + 0.5 ? -1.0 : now - written + (now >= written ? rested : 0.0));
	if (abs(line - cut) < 0.5) {
		age = cut_at >= written ? 99.0 : -1.0;
	}
	if (line < -0.5) {
		age = -1.0;
	}
	vec2 weave = vec2(u * pitch + 40.0, sheet.y);
	float fibre = paper_fibre(weave);
	bool front = cut_side.y < 0.5 && cut_side.x < 0.5;
	float soaked = smoothstep(0.0, soaks, age);
	float blurred = textureLod(ink, spot, 2.3).r;
	float edge = mix(0.6, 0.3, soaked) + (fibre - 0.5) * 0.5 * (1.0 - soaked * 0.6);
	float spreads = max(smoothstep(edge, edge + 0.16, blurred), smoothstep(0.35, 0.62, covered));
	float inked = front ? reached * spreads * smoothstep(0.0, 0.05, age) : 0.0;
	float wet = inked * (1.0 - smoothstep(0.7, 2.8, age));
	float dry = inked * (1.0 - wet);
	float rim = min(spot.y, 1.0 - spot.y) * deep;
	vec3 paper = paper_paint(weave, fibre, rim, front ? paper_rule(u, pitch) : 0.0);
	float damp = smoothstep(mix(0.4, 0.04, soaked), mix(0.6, 0.3, soaked), textureLod(ink, spot, 3.2).r + (fibre - 0.5) * 0.12) * reached * smoothstep(0.05, 0.28, textureLod(ink, spot, 1.7).r) * smoothstep(0.0, 0.1, age) * (1.0 - inked) * (front ? 1.0 : 0.0);
	paper *= mix(1.0, mix(0.6, 0.86, smoothstep(soaks, soaks * 2.6, age)), damp);
	if (cut_side.y > 0.5) {
		paper = paper_cut(fibre, cut_side.x);
	} else if (!front) {
		paper *= vec3(0.9, 0.86, 0.8);
	}
	vec3 black = paper_ink(dry, fibre);
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
	ALBEDO = mix(paper, black, inked);
	float far = distance(sheet, heat_from);
	float glow = heat * inked * (1.0 - smoothstep(heat_reach - 0.15, heat_reach, far));
	EMISSION = ALBEDO * 0.16 + vec3(1.0, 0.3, 0.05) * glow * 2.4;
	ROUGHNESS = mix(0.92, 0.38, wet);
	SPECULAR = mix(0.2, 0.3, wet);
}

shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"
#include "res://characters/enemies/enma/enma_sheet.gdshaderinc"
#include "res://characters/enemies/enma/enma_sheet_shape.gdshaderinc"

const float HAND_PART = 0.15;
const float END_PART = 0.25;

uniform sampler2D script_picture : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec2 hand_roll = vec2(0.11, 0.072);
uniform vec2 end_roll = vec2(0.125, 0.05);
uniform vec2 layers = vec2(0.0165, 0.025);
uniform float hand_shown = 1.0;
uniform float size = 2.222;
uniform float deep = 0.765;
uniform float pitch = 0.29;
uniform float columns = 9.0;
uniform float thick = 0.014;
uniform float heat = 0.0;
uniform vec3 hero_at;
uniform vec3 seen_from;
uniform float hides = 0.0;

varying vec2 sheet;
varying vec2 cut_side;
varying vec3 place;

void vertex() {
	cut_side = UV2;
	float u = UV.y * 2.0 - 1.0;
	float s;
	vec3 at;
	vec3 front;
	if (UV.x < HAND_PART) {
		float turns = (hand_roll.x - hand_roll.y) / layers.x;
		float turned = (HAND_PART - UV.x) / HAND_PART * turns * TAU;
		float r = hand_roll.x - layers.x * turned / TAU;
		vec2 way = way_at(0.0);
		vec2 up = vec2(-way.y, way.x);
		vec2 out_ = cos(turned) * up - sin(turned) * way;
		s = -(hand_roll.x + r) * 0.5 * turned - 0.0001;
		at = placed(middle(0.0) - up * hand_roll.x + out_ * r, u, 0.0);
		front = along * out_.x + vec3(0.0, out_.y, 0.0);
	} else if (UV.x > 1.0 - END_PART) {
		float turns = (end_roll.x - end_roll.y) / layers.y;
		float turned = (UV.x - 1.0 + END_PART) / END_PART * turns * TAU;
		float r = end_roll.x - layers.y * turned / TAU;
		vec2 way = way_at(shown);
		vec2 up = vec2(-way.y, way.x);
		vec2 out_ = sin(turned) * way - cos(turned) * up;
		s = shown + (end_roll.x + r) * 0.5 * turned;
		at = placed(middle(shown) + up * end_roll.x + out_ * r, u, shown);
		front = -(along * out_.x + vec3(0.0, out_.y, 0.0));
	} else {
		float k = (UV.x - HAND_PART) / (1.0 - HAND_PART - END_PART);
		s = shown <= drop ? shown * k : (k < 0.5 ? drop * k * 2.0 : drop + (shown - drop) * (k * 2.0 - 1.0));
		at = sheet_point(s, u);
		vec3 ahead = sheet_point(min(s + 0.05, shown), u) - sheet_point(max(s - 0.05, 0.0), u);
		vec3 beside = sheet_point(s, u + 0.03) - sheet_point(s, u - 0.03);
		front = normalize(cross(beside, ahead));
		vec2 way = way_at(s);
		if (dot(front, along * -way.y + vec3(0.0, way.x, 0.0)) < 0.0) {
			front = -front;
		}
	}
	VERTEX = at - front * thick * UV2.x;
	place = VERTEX;
	NORMAL = UV2.y > 0.5 ? across * sign(u) : (UV2.x > 0.5 ? -front : front);
	sheet = vec2(u, s);
}

void fragment() {
	float u = sheet.y / (pitch * size) + 0.02;
	vec2 spot = vec2((mod(floor(u), columns - 1.0) + fract(u)) / columns, 0.5 - sheet.x * 0.5);
	vec2 step_x = vec2(dFdx(u) / columns, -dFdx(sheet.x) * 0.5);
	vec2 step_y = vec2(dFdy(u) / columns, -dFdy(sheet.x) * 0.5);
	vec2 weave = vec2(u * pitch + 40.0, spot.y * deep);
	float fibre = paper_fibre(weave);
	bool front = cut_side.y < 0.5 && cut_side.x < 0.5;
	float ink = front && sheet.y >= 0.0 ? smoothstep(0.35, 0.62, textureGrad(script_picture, spot, step_x, step_y).r) : 0.0;
	float rim = min(spot.y, 1.0 - spot.y) * deep;
	vec3 paint = paper_paint(weave, fibre, rim, front && sheet.y >= 0.0 ? paper_rule(u, pitch) : 0.0);
	if (cut_side.y > 0.5) {
		paint = paper_cut(fibre, cut_side.x);
	} else {
		paint *= mix(vec3(0.9, 0.86, 0.8), vec3(1.0), front ? smoothstep(-0.05, 0.25, sheet.y) : 0.0);
	}
	paint = mix(paint, paper_ink(1.0, fibre), ink);
	float left = paper_left(sheet);
	if (left < 0.0 || (hand_shown < 0.5 && sheet.y < 0.0)) {
		discard;
	}
	vec3 look = hero_at - seen_from;
	float ahead = dot(place - seen_from, look) / dot(look, look);
	float off = distance(place, seen_from + look * clamp(ahead, 0.0, 1.0));
	float hole = hides * (1.0 - smoothstep(0.5, 1.05, off)) * smoothstep(0.05, 0.3, place.y - origin.y);
	float opens = (1.0 - abs(hero_side)) * hero.z * (1.0 - smoothstep(0.35, 0.8, distance(place, hero_at)));
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (grain < max(hole, opens)) {
		discard;
	}
	float char_ = 1.0 - smoothstep(0.02, 0.3, left + (1.0 - step(0.001, burnt)));
	float edge = (1.0 - smoothstep(0.0, 0.07, left)) * step(0.001, burnt);
	paint = mix(paint, vec3(0.045, 0.03, 0.028), char_);
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
	ALBEDO = paint;
	EMISSION = paint * 0.16 + vec3(1.0, 0.3, 0.05) * ink * heat * 1.9 * (1.0 - char_) + mix(vec3(1.0, 0.24, 0.04), vec3(1.0, 0.55, 0.16), edge) * edge * 1.3;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}

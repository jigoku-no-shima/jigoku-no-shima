shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(1.0, 0.68, 0.35);
uniform float strength = 0.0;
uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform float swing = 0.0;
uniform sampler2D paper : filter_linear_mipmap, repeat_enable;
uniform float paper_depth = 0.0;
uniform float face : hint_range(0.0, 1.0) = 0.0;
uniform bool painted = false;
uniform float glaze : hint_range(0.0, 1.0) = 0.0;
instance uniform float hang = -0.4;

varying vec3 spot;
varying vec3 side;
varying vec3 way;
varying vec2 glazed;
varying flat int mood;

void vertex() {
	spot = VERTEX;
	side = abs(NORMAL);
	way = NORMAL;
	glazed = UV;
	ivec2 place = ivec2(floor(MODEL_MATRIX[3].xz * 1.6));
	mood = (place.x + place.y * 2 + 3000) % 3;
	if (swing > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz;
		float phase = dot(root, vec2(0.71, 1.13));
		float push = swing * wind_force(root, TIME);
		vec3 along = wind_along(MODEL_MATRIX);
		vec3 lean = along * push * (0.5 + 0.7 * sin(TIME * 2.6 + phase));
		lean += cross(along, vec3(0.0, 1.0, 0.0)) * push * 0.45 * sin(TIME * 1.9 + phase * 1.7);
		VERTEX += lean * -VERTEX.y;
	}
}

float drawn(float edge, float soft) {
	return 1.0 - smoothstep(0.0, 0.004 + soft, edge);
}

float open_eye(vec2 at, vec2 look, float soft) {
	float ring = drawn(abs(length(at * vec2(1.0, 0.86)) - 0.030) - 0.005, soft);
	return max(ring, drawn(length(at - look) - 0.013, soft));
}

float bow(vec2 at, float bend, float wide, float thick, float soft) {
	return drawn(max(abs(at.y + at.x * at.x * bend) - thick, abs(at.x) - wide), soft);
}

float wink(vec2 at, float soft) {
	float ink = open_eye(at - vec2(0.05, 0.022), vec2(-0.006, -0.004), soft);
	ink = max(ink, bow(at - vec2(-0.052, 0.016), 14.0, 0.028, 0.0055, soft));
	vec2 lip = at - vec2(-0.004, -0.062);
	float bend = lip.y - lip.x * 0.22 - lip.x * lip.x * 5.0 - 0.004 * sin(lip.x * 90.0);
	ink = max(ink, drawn(max(abs(bend) - 0.0055, abs(lip.x) - 0.062), soft));
	return max(ink, drawn(max(abs(lip.x - 0.026) * 1.7 + (0.004 - bend) - 0.021, bend - 0.004), soft));
}

float asleep(vec2 at, float soft) {
	float ink = max(bow(at - vec2(0.054, 0.004), -13.0, 0.032, 0.006, soft), bow(at - vec2(-0.052, 0.010), -13.0, 0.030, 0.006, soft));
	ink = max(ink, max(bow(at - vec2(0.056, 0.052), 5.0, 0.022, 0.004, soft), bow(at - vec2(-0.054, 0.058), 5.0, 0.022, 0.004, soft)));
	return max(ink, drawn(length((at - vec2(0.006, -0.062)) * vec2(1.0, 0.8)) - 0.015, soft));
}

float grin(vec2 at, float soft) {
	float ink = max(open_eye(at - vec2(0.050, 0.030), vec2(0.010, 0.006), soft), open_eye(at - vec2(-0.050, 0.026), vec2(0.010, 0.006), soft));
	vec2 lip = at - vec2(0.0, -0.052);
	float upper = lip.y - lip.x * lip.x * 4.0;
	float lower = lip.y + 0.034 - lip.x * lip.x * 13.0;
	float mouth = drawn(max(max(upper, -lower), abs(lip.x) - 0.062), soft);
	float fang = drawn(max(abs(lip.x - 0.028) * 1.6 - upper - 0.021, -lip.y - 0.016), soft);
	return max(ink, mouth * (1.0 - fang));
}

float face_ink(vec3 at, float soft) {
	float to_back = at.z < 0.0 ? -1.0 : 1.0;
	vec2 spot_on = vec2(atan(at.x * to_back, abs(at.z)) * 0.14, at.y - hang);
	return mood == 0 ? wink(spot_on, soft) : (mood == 1 ? asleep(spot_on, soft) : grin(spot_on, soft));
}

void fragment() {
	float tone = 1.0;
	vec3 stain = vec3(1.0);
	if (paper_depth > 0.0) {
		vec3 share = pow(abs(side), vec3(6.0));
		share /= share.x + share.y + share.z;
		float strands = dot(share, vec3(texture(paper, spot.zy * vec2(0.9, 1.3)).g, texture(paper, spot.xz * vec2(0.9, 1.3)).g, texture(paper, spot.xy * vec2(0.9, 1.3)).g));
		float age = dot(share, vec3(texture(paper, spot.zy * 0.31 + 0.43).g, texture(paper, spot.xz * 0.31 + 0.43).g, texture(paper, spot.xy * 0.31 + 0.43).g));
		tone = mix(1.0, 0.42 + 0.75 * strands + 0.45 * age, paper_depth);
		stain = mix(vec3(1.0), vec3(1.0, 0.9, 0.74), clamp(1.5 - 2.2 * age, 0.0, 1.0) * paper_depth);
	}
	if (face > 0.0) {
		tone *= 0.86 + 0.14 * smoothstep(0.0, 0.35, abs(fract((spot.y - hang) * 22.0) - 0.5) * 2.0);
		tone *= mix(1.0, 0.07, face_ink(spot, max(length(dFdx(spot)), length(dFdy(spot)))) * face);
	}
	float shine = 0.0;
	if (glaze > 0.0 && glazed.x > 0.5) {
		vec3 out_way = normalize(way);
		tone *= mix(1.0, mix(0.5, 1.15, smoothstep(0.0, 0.8, glazed.y)), glaze);
		shine = glaze * (0.42 * smoothstep(0.972, 0.99, dot(out_way, vec3(-0.44, 0.3, 0.846))) + 0.12 * smoothstep(0.93, 0.98, dot(out_way, vec3(0.62, 0.1, 0.778))));
	}
	ALBEDO = mix(albedo * (painted ? COLOR.rgb : vec3(1.0)) * tone * stain, vec3(0.95, 0.93, 0.85), shine);
	ROUGHNESS = mix(0.95, 0.35, glaze * step(0.5, glazed.x));
	EMISSION = glow * strength * lit * tone * stain;
}

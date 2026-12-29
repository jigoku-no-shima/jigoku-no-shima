shader_type spatial;

#include "res://assets/rice/sky_mirror.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.035, 0.04);
uniform vec3 roof : source_color = vec3(0.09, 0.06, 0.045);
uniform vec3 thins = vec3(9.0, 4.6, 4.2);
uniform float mirror : hint_range(0.0, 1.0) = 0.8;
uniform vec4 box = vec4(1.13, 1.13, 1.97, 1.47);
uniform vec2 dip = vec2(1.33, 1.25);
uniform float dip_age = 99.0;

varying vec3 spot;

vec2 ring(vec2 at, vec2 from, float power) {
	vec2 way = at - from;
	float gap = length(way);
	float front = dip_age * 0.42;
	float band = smoothstep(front + 0.03, front - 0.02, gap) * exp(-max(front - gap, 0.0) * 1.6);
	return way / (gap + 0.01) * cos((gap - front) * 70.0) * band * power;
}

vec2 calm(vec2 at) {
	return textureLod(sea_noise, at, 2.5).ba - 0.5;
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 at = spot.xz;
	vec2 slope = (calm(at * 0.55 + vec2(TIME * 0.014, -TIME * 0.01)) + calm(at.yx * 1.1 - vec2(TIME * 0.018, TIME * 0.013))) * 0.09;
	float foam = 0.0;
	if (dip_age < 7.0) {
		float power = 0.34 * exp(-dip_age * 0.75) * smoothstep(7.0, 5.0, dip_age);
		slope += ring(at, dip, power);
		slope += ring(at, vec2(2.0 * box.x - dip.x, dip.y), power * 0.6) + ring(at, vec2(2.0 * box.z - dip.x, dip.y), power * 0.6);
		slope += ring(at, vec2(dip.x, 2.0 * box.y - dip.y), power * 0.6) + ring(at, vec2(dip.x, 2.0 * box.w - dip.y), power * 0.6);
		float boil = smoothstep(0.0, 0.12, dip_age) * smoothstep(2.6, 0.7, dip_age);
		float near = exp(-pow(length((at - dip) * vec2(0.55, 1.4)) * 8.5, 2.0));
		vec2 churn = textureLod(sea_noise, at * 1.5 + vec2(TIME * 0.17, -TIME * 0.23), 3.5).ba + textureLod(sea_noise, at.yx * 2.1 - vec2(TIME * 0.2, TIME * 0.15), 3.5).ba - 1.0;
		slope += churn * near * boil * 1.2;
		foam = smoothstep(0.05, 0.75, churn.x * 1.4 + near * 0.55) * near * boil * 0.6;
	}
	vec2 to_wall = min(at - box.xy, box.zw - at);
	vec2 side = sign(at - (box.xy + box.zw) * 0.5);
	slope -= side * smoothstep(0.012, 0.0, to_wall) * 0.55;
	vec3 world_up = normalize(MODEL_NORMAL_MATRIX * vec3(-slope.x, 1.0, -slope.y));
	vec3 flat_up = normalize(MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0));
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec2 bend = (VIEW_MATRIX * vec4(world_up - flat_up, 0.0)).xy * 0.12 / max(-VERTEX.z, 0.4);
	vec2 look = SCREEN_UV - bend;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(look * 2.0 - 1.0, texture(depth_texture, look).r, 1.0);
	float through = -seen.z / seen.w + VERTEX.z;
	if (through < 0.0) {
		look = SCREEN_UV;
		seen = INV_PROJECTION_MATRIX * vec4(look * 2.0 - 1.0, texture(depth_texture, look).r, 1.0);
		through = -seen.z / seen.w + VERTEX.z;
	}
	through = max(through, 0.0) * length(VERTEX) / max(-VERTEX.z, 0.01);
	vec3 clear = exp(-thins * through);
	vec3 below = textureLod(screen_texture, look, clamp(through * 5.0, 0.0, 2.0)).rgb * clear;
	vec3 back = reflect(-view, world_up);
	back.y = abs(back.y);
	float grazing = 1.0 - clamp(dot(view, world_up), 0.0, 1.0);
	float shine = mirror * (0.04 + 0.8 * pow(grazing, 5.0));
	vec3 mirrored_air = mix(mirrored(back), roof * air_energy * dot(air_low, vec3(0.33)), smoothstep(0.42, 0.72, back.y));
	ALBEDO = mix(deep * (1.0 - clear.g), vec3(0.62, 0.7, 0.72), foam) * (1.0 - shine);
	EMISSION = below * (1.0 - foam) * (1.0 - shine) + mirrored_air * shine * (1.0 - foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_up, 0.0)).xyz);
	ROUGHNESS = mix(0.2, 0.8, foam);
	SPECULAR = 0.5;
}

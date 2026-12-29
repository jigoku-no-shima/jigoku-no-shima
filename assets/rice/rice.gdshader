shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/wind.gdshaderinc"

uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform vec3 dark : source_color = vec3(0.11, 0.17, 0.07);
uniform vec3 mid : source_color = vec3(0.26, 0.37, 0.15);
uniform vec3 light : source_color = vec3(0.48, 0.55, 0.26);
uniform vec3 ear : source_color = vec3(0.52, 0.47, 0.25);
uniform vec3 dry_dark : source_color = vec3(0.21, 0.16, 0.1);
uniform vec3 dry_mid : source_color = vec3(0.44, 0.35, 0.21);
uniform vec3 dry_light : source_color = vec3(0.66, 0.56, 0.36);
uniform float full_height = 0.8;
uniform float bend = 0.2;
uniform int walk_count = 0;
uniform vec3 walk_area = vec3(0.0);
uniform vec4 walk_spots[24];

instance uniform float spread = 10000.0;
instance uniform vec2 inflow = vec2(0.0);

const float WALK_REACH = 0.95;
const float DRY_REACH = 1.25;
const float DRY_HEIGHT = 0.42;
const float DRY_LEAN = 1.25;
const float SEAM = 0.012;

varying vec4 look;
varying float turned;


void vertex() {
	look = COLOR;
	vec3 root = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xyz;
	turned = 0.0;
	if (spread < 5000.0) {
		float since = spread - distance(root.xz, inflow) - 0.6;
		uvec2 clump = uvec2(ivec2(floor(root.xz * 7.0)));
		float own = float((clump.x * 1597334677u ^ clump.y * 3812015801u) >> 24u) / 255.0;
		float tall = 1.0;
		if (COLOR.g > 0.5) {
			turned = smoothstep(0.0, 3.4, since);
			tall = 1.0 - smoothstep(1.8 + own, 5.6 + own, since);
		} else {
			tall = smoothstep(0.6 + own, 6.0 + own, since);
		}
		VERTEX.y *= tall;
		VERTEX.xz = mix(UV2, VERTEX.xz, tall < 0.02 ? 0.0 : sqrt(tall));
	}
	float dried = COLOR.g > 0.5 ? 1.0 : 0.0;
	float up = clamp(VERTEX.y / mix(full_height, DRY_HEIGHT, dried), 0.0, 1.0);
	float reach = mix(WALK_REACH, DRY_REACH, dried);
	float force = wind_force(root.xz, TIME) * mix(1.0, 0.4, dried);
	float along = dot(root.xz, WIND_WAY);
	float wave = 0.5 + 0.5 * sin(TIME * 1.5 - along * 0.55 + sin(root.z * 0.3) * 1.2);
	vec2 push = WIND_WAY * force * bend * (0.35 + 1.3 * wave) + vec2(-WIND_WAY.y, WIND_WAY.x) * force * bend * 0.4 * sin(TIME * 2.6 + root.x * 1.9 + root.z);
	if (walk_count > 0 && distance(root.xz, walk_area.xy) < walk_area.z) {
		vec2 shove = vec2(0.0);
		for (int i = 0; i < walk_count; i++) {
			vec2 away = root.xz - walk_spots[i].xz;
			float gap = length(away);
			shove += away / (gap + 0.12) * walk_spots[i].w * (1.0 - smoothstep(0.25, reach, gap)) * (1.0 - smoothstep(1.2, 1.9, abs(root.y - walk_spots[i].y)));
		}
		push += shove / max(length(shove), 1.0) * mix(0.42, DRY_LEAN, dried);
	}
	vec3 moved = vec3(push.x, -0.7 * dot(push, push), push.y) * up * up;
	if (dried > 0.5 && dot(push, push) > 0.00001) {
		vec3 stalk = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - root;
		float angle = min(length(push), 1.3) * smoothstep(-0.02, 0.14, stalk.y) * (0.65 + 0.35 * up);
		vec3 way = vec3(push.x, 0.0, push.y) / length(push);
		vec3 hinge = vec3(way.z, 0.0, -way.x);
		moved = stalk * (cos(angle) - 1.0) + cross(hinge, stalk) * sin(angle) + hinge * dot(hinge, stalk) * (1.0 - cos(angle));
	}
	VERTEX += moved * mat3(MODEL_MATRIX) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
}

void fragment() {
	bool solid = look.g > 0.5;
	vec4 leaf = solid ? vec4(0.35 + 0.45 * UV.y, 0.0, 0.0, 1.0) : texture(leaves, UV);
	float tone = clamp(leaf.r * 0.7 + look.r * 0.45 - 0.06, 0.0, 1.0);
	float dryness = look.g * (1.0 - turned);
	vec3 low = mix(dark, dry_dark, dryness);
	vec3 half_way = mix(mid, dry_mid, dryness);
	vec3 high = mix(light, dry_light, dryness);
	vec3 paint = tone < 0.5 ? mix(low, half_way, tone * 2.0) : mix(half_way, high, tone * 2.0 - 1.0);
	paint = mix(paint, ear * (0.35 + 0.75 * leaf.r), step(0.8, leaf.g));
	ALBEDO = paint;
	float beside = fract(UV.x * 2.0);
	float inner = step(SEAM, UV.y * 2.0) * step(SEAM, beside) * step(beside, 1.0 - SEAM);
	ALPHA = solid ? 1.0 : leaf.a * inner * (1.0 + 0.1 * min(textureQueryLod(leaves, UV).x, 2.0));
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	BACKLIGHT = paint * 0.13;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) * 0.6 + (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

shader_type spatial;

uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(0.72, 0.74, 0.7);
uniform vec3 fresh : source_color = vec3(0.74, 0.55, 0.34);
uniform vec3 iron : source_color = vec3(0.17, 0.16, 0.17);
uniform vec3 rust : source_color = vec3(0.36, 0.17, 0.09);
uniform vec3 moss_dark : source_color = vec3(0.13, 0.19, 0.07);
uniform vec3 moss_light : source_color = vec3(0.3, 0.37, 0.13);
instance uniform float wet_height = 0.42;
instance uniform float bend = 0.0;

varying vec3 at;
varying vec3 facing;

void vertex() {
	if (bend != 0.0 && abs(VERTEX.x) < 1.08 && VERTEX.y > -0.55 && VERTEX.y < 1.56 && VERTEX.z > -0.2) {
		float board = floor((VERTEX.x + 1.075) / 0.43);
		float own = 0.75 + 0.5 * float((uint(int(board) + 3) * 2654435761u) >> 24u) / 255.0;
		float belly = 1.0 - pow((VERTEX.y - 0.45) / 1.05, 2.0);
		float hold = 1.0 - pow(abs(VERTEX.x) / 1.08, 4.0);
		VERTEX.z += bend * own * max(belly, 0.0) * hold;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD * vec3(0.0, 1.0, 0.0);
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

vec3 around(vec3 share, float size) {
	return texture(stone, at.zy * size).rgb * share.x + texture(stone, at.xz * size).rgb * share.y + texture(stone, at.xy * size).rgb * share.z;
}

void fragment() {
	vec3 up = normalize(facing);
	vec3 share = pow(abs(up), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec3 patch_a = texture(blots, at.xz * 0.23 + at.y * 0.11).rgb;
	vec3 patch_b = texture(blots, at.zy * 1.1 + at.x * 0.7).rgb;
	float blot = patch_a.g * 0.5 + patch_b.g * 0.5;
	float shade = mix(0.72, 1.3, COLOR.r);
	vec3 color;
	float rough = 0.88;
	float mossy = smoothstep(0.35, 0.95, up.y) * 0.32;
	if (COLOR.g < 0.25) {
		color = mix(texture(wood, UV).rgb * 1.12, fresh * mix(0.75, 1.1, texture(wood, UV * vec2(1.0, 0.5)).g * 2.0), COLOR.b * 0.8);
		NORMAL_MAP = texture(wood_normal, UV).rgb;
		NORMAL_MAP_DEPTH = 1.1;
	} else if (COLOR.g < 0.6) {
		color = mix(iron, rust, smoothstep(0.42, 0.62, blot));
		rough = mix(0.45, 0.85, smoothstep(0.42, 0.62, blot));
		mossy = 0.0;
	} else if (COLOR.g < 0.85) {
		color = mix(moss_dark, moss_light, patch_b.r) * 0.8;
		rough = 0.35;
		mossy = 0.0;
	} else {
		color = around(share, 0.55) * around(share, 0.13) * 3.6 * stone_tint;
		mossy = smoothstep(-0.1, 0.8, up.y) * 0.5 + 0.06;
		color *= 1.0 - COLOR.b;
	}
	color *= shade;
	float grown = smoothstep(0.6, 0.86, blot * 0.62 + mossy) * (1.0 - COLOR.b);
	grown *= step(COLOR.b, 0.9);
	color = mix(color, mix(moss_dark, moss_light, smoothstep(0.35, 0.65, texture(blots, at.xz * 2.7 + at.y).g * 0.7 + patch_a.b * 0.3)), grown * 0.85);
	float wet = 1.0 - smoothstep(wet_height - 0.12, wet_height + 0.1, at.y + (blot - 0.5) * 0.35);
	color *= mix(1.0, 0.5, wet);
	ALBEDO = color;
	ROUGHNESS = mix(rough, 0.32, wet * (1.0 - grown * 0.6));
	SPECULAR = mix(0.25, 0.5, wet) * (1.0 - COLOR.b * step(0.85, COLOR.g));
}

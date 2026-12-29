shader_type spatial;
render_mode cull_disabled;

#include "res://assets/wind/plant.gdshaderinc"

uniform sampler2D paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fibre : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float shine = 1.3;

varying vec3 spot;
varying flat float kind;
varying flat float size;

vec3 aside(vec3 at, vec4 stalk, mat4 model) {
	vec3 root = (model * vec4(stalk.xyz, 1.0)).xyz;
	if (stalk.w < 0.5 || walk_count == 0 || distance(root.xz, walk_area.xy) > walk_area.z) {
		return at;
	}
	vec2 lean = vec2(0.0);
	float most = 0.0;
	for (int i = 0; i < walk_count; i++) {
		vec3 away = root - walk_spots[i].xyz;
		float gap = length(away.xz);
		float press = walk_spots[i].w * (1.0 - smoothstep(0.35, 0.8, gap)) * (1.0 - smoothstep(1.0, 1.6, abs(away.y)));
		lean += (away.xz + 0.2 * vec2(-away.z, away.x)) / max(gap, 0.01) * press;
		most = abs(press) > abs(most) ? press : most;
	}
	float force = length(lean);
	if (force < 0.001) {
		return at;
	}
	vec2 way = lean / force;
	float turn_by = min(abs(most), 1.15) * 0.4;
	vec3 axis = vec3(way.y, 0.0, -way.x);
	vec3 arm = (model * vec4(at, 1.0)).xyz - root;
	arm = arm * cos(turn_by) + cross(axis, arm) * sin(turn_by) + axis * dot(axis, arm) * (1.0 - cos(turn_by));
	return (inverse(model) * vec4(root + arm, 1.0)).xyz;
}

void vertex() {
	spot = VERTEX;
	kind = UV2.x;
	size = UV2.y;
	VERTEX = aside(VERTEX, CUSTOM0, MODEL_MATRIX);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float glow = COLOR.a;
	float out_far = UV.y;
	float turn = UV.x;
	float gaze = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 color = base;
	vec3 shining = base * glow * shine;
	float rough = 0.85;
	vec2 flat_spot = spot.xz / max(size, 0.12);
	float broad = texture(paint, flat_spot * 0.21 + size).r;
	if (kind < 0.5) {
		float rays = round(9.0 + 5.0 * size);
		float strand = texture(fibre, vec2(out_far * 0.35, turn * 2.0)).r;
		float fine = texture(paint, flat_spot * 0.55).r;
		float stain = smoothstep(0.35, 0.65, broad);
		float streak = mix(fine, strand, smoothstep(0.25, 0.6, out_far));
		color *= mix(0.42, 1.15, stain) * mix(0.55, 1.35, streak);
		float fold = 0.5 + 0.5 * cos(turn * 6.283 * rays);
		color *= mix(1.0, 0.8 + 0.2 * fold, smoothstep(0.72, 0.97, out_far));
		float thin = smoothstep(0.6, 1.0, out_far);
		shining += base * thin * thin * thin * (0.4 + 0.2 * fold) * 0.4 + vec3(0.08, 0.3, 0.32) * pow(gaze, 3.0) * 0.35;
		rough = mix(0.5, 0.75, streak);
	} else if (kind < 1.5) {
		float count = round(clamp(26.0 + 46.0 * size, 24.0, 84.0));
		float wide = turn * count;
		float blur = clamp(fwidth(wide) * 1.4, 0.0, 1.0);
		float comb = abs(fract(wide + 0.12 * sin(out_far * 9.0)) - 0.5) * 2.0;
		float blade = mix(smoothstep(0.12, 0.75, comb), 0.55, blur);
		blade = mix(blade, 0.8, smoothstep(0.93, 0.985, out_far));
		float half_blade = smoothstep(0.55, 0.62, out_far) * smoothstep(0.8, 1.0, abs(fract(wide * 2.0) - 0.5) * 2.0) * (1.0 - blur);
		float hollow = mix(0.48, 1.12, blade) * (1.0 - 0.35 * half_blade);
		color *= hollow;
		shining *= hollow * mix(0.72, 1.12, smoothstep(0.25, 0.75, broad)) * mix(0.8, 1.05, smoothstep(0.15, 0.55, out_far));
		rough = 0.9;
	} else if (kind < 2.5) {
		float strand = texture(fibre, vec2(out_far * 0.8 / max(size, 0.2), turn * 1.0)).r;
		float ring = texture(paint, vec2(turn, out_far * 0.9 / max(size, 0.2)) * 0.5).r;
		color *= mix(0.45, 1.5, strand) * mix(0.7, 1.25, ring);
		shining *= mix(0.6, 1.3, strand);
		shining += base * vec3(0.3, 0.8, 0.85) * pow(gaze, 2.5) * 0.22;
	} else if (kind < 3.5) {
		float grain = texture(paint, spot.xz / max(size, 0.02) * 0.12).r;
		color *= mix(0.72, 1.2, grain) * mix(1.0, 0.55, smoothstep(0.75, 1.05, out_far));
		shining *= mix(0.7, 1.2, grain);
	} else if (kind < 4.5) {
		float grain = texture(paint, spot.xz * 0.9).r;
		color *= mix(0.45, 1.7, grain);
	} else {
		float band = texture(paint, vec2(out_far * 0.9 + 0.05 * sin(turn * 21.0), turn * 0.12 + size)).r;
		float rings = 0.5 + 0.5 * sin((out_far + (broad - 0.5) * 0.08) * 34.0);
		color *= mix(0.6, 1.3, band) * mix(0.72, 1.15, rings);
		shining += base * smoothstep(0.8, 1.0, out_far) * 0.25;
		rough = 0.7;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	EMISSION = shining;
}

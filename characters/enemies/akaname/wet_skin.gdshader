shader_type spatial;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.7, 0.2, 0.2, 1.0);
uniform vec4 slime_color : source_color = vec4(0.58, 0.66, 0.24, 1.0);
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float slime : hint_range(0.0, 1.0) = 0.25;
uniform float wetness : hint_range(0.0, 1.0) = 0.8;
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.6;
uniform float drop_size = 0.08;
uniform float drop_height = 0.012;
uniform float run_speed = 0.1;
instance uniform float flare = 0.0;

varying vec3 rest;

void vertex() {
	rest = vec3(UV, UV2.x);
}

void fragment() {
	vec3 at = rest / drop_size + vec3(0.0, TIME * run_speed / drop_size, 0.0) * vec3(1.0, 0.35, 1.0);
	float beads = noise3(at * vec3(1.0, 0.45, 1.0));
	float film = smoothstep(0.42, 0.72, beads) * wetness;
	float fade = clamp(1.0 - length(VERTEX) / 18.0, 0.0, 1.0);

	vec3 along_x = dFdx(VERTEX);
	vec3 along_y = dFdy(VERTEX);
	vec3 side_x = cross(along_y, NORMAL);
	vec3 side_y = cross(NORMAL, along_x);
	float area = dot(along_x, side_x);
	vec3 slope = sign(area) * (dFdx(film) * side_x + dFdy(film) * side_y);
	NORMAL = normalize(abs(area) * NORMAL - slope * drop_height * fade);

	float patch_noise = noise3(rest * 7.0 + 11.0);
	float coat = smoothstep(0.6, 0.63, patch_noise) * slime;
	ALBEDO = mix(color.rgb, slime_color.rgb, coat) * mix(1.0, 0.9, film);
	ROUGHNESS = mix(dry_roughness, 0.12, max(film, coat * wetness));
	SPECULAR = mix(0.25, 0.6, film);
	RIM = 0.2 * wetness;
	RIM_TINT = 0.4;
	EMISSION = glow.rgb * (1.0 + flare * 5.0);
}

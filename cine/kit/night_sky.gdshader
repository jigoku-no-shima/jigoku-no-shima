shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ui/travel/spirit_fire.gdshaderinc"
#include "res://cine/kit/night_air.gdshaderinc"

const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

uniform float clock = 0.0;
uniform float cover = 1.0;
uniform vec2 wind = vec2(1.0, 0.0);
uniform vec3 cloud_dark : source_color = vec3(0.045, 0.06, 0.11);
uniform vec3 cloud_light : source_color = vec3(0.2, 0.27, 0.4);
uniform float sun = 0.0;
uniform float brightness = 1.0;
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);

varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000001;
}

float billow(vec2 p, int layers) {
	float sum = 0.0;
	float part = 0.5;
	float whole = 0.0;
	for (int i = 0; i < layers; i++) {
		sum += noise(p) * part;
		whole += part;
		part *= 0.5;
		p = TURN * p * 2.03 + 17.0;
	}
	return sum / whole;
}

float steps(float value, float count) {
	float x = value * count;
	float soft = clamp(fwidth(x) * 1.2, 0.05, 0.5);
	return (floor(x) + smoothstep(0.5 - soft, 0.5 + soft, fract(x))) / count;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 color = air(vec3(d.x, max(d.y, 0.0), d.z));
	float toward = max(dot(d, glow_dir), 0.0);
	float disc = smoothstep(0.99935, 0.99955, dot(d, glow_dir)) * sun;
	color += sun_color * disc;
	if (d.y > 0.0) {
		vec2 p = d.xz / (d.y + 0.16) * 0.95;
		vec2 drift = wind * clock * 0.02;
		vec2 bend = vec2(billow(p * 0.8 + drift, 3), billow(p * 0.8 - drift * 0.6 + 31.0, 3));
		vec2 q = p * 1.15 + bend * 1.7 + drift * 1.6;
		float thick = billow(q, 5);
		vec2 lean = normalize(glow_dir.xz + vec2(0.0001)) * 0.16;
		float ahead = billow(q + lean, 4);
		float open = mix(0.74, 0.3, cover);
		float mass = smoothstep(open, open + 0.055, thick);
		float relief = clamp(0.5 + (thick - ahead) * 2.6 + (thick - 0.5) * 0.5, 0.0, 1.0);
		float tone = steps(relief, 5.0);
		vec3 cloud = mix(cloud_dark, cloud_light, tone);
		cloud += glow_color * glow_power * pow(toward, 7.0) * (0.12 + 0.5 * tone);
		float struck = max(dot(d, flash_dir), 0.0);
		cloud += flash_color * flash * (0.07 + tone * 0.13 + pow(struck, 4.0) * (0.12 + tone * 0.75));
		color = mix(color, cloud, mass * smoothstep(0.015, 0.2, d.y) * mix(0.75, 0.96, cover));
	}
	ALBEDO = color * brightness;
}

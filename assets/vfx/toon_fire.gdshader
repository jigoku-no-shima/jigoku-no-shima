shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 edge : source_color = vec3(0.88, 0.22, 0.09);
uniform vec3 body : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 core : source_color = vec3(1.0, 0.87, 0.48);
uniform float width = 0.22;
uniform float speed = 1.0;
uniform float brightness = 1.15;
uniform float glow = 0.3;

const float BASE = -0.3;
const float TALL = 0.74;

varying vec2 spot;
varying flat float seed;

void vertex() {
	spot = VERTEX.xy;
	seed = float(INSTANCE_ID) * 7.3;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 face = normalize(vec3(to_cam.x + 0.0001, 0.0, to_cam.z));
	vec3 right = vec3(face.z, 0.0, -face.x);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(face, 0.0), vec4(origin, 1.0));
}

void fragment() {
	float t = TIME * speed;
	float h = (spot.y - BASE) / TALL;
	float up = clamp(h, 0.0, 1.0);
	float x = spot.x + (layered_noise(vec2(seed, spot.y * 2.2 - t * 1.5)) - 0.5) * 0.34 * up + sin(t * 2.1 + seed) * 0.03 * up * up;
	float n = layered_noise(vec2(x * 5.5 + seed, spot.y * 3.4 - t * 2.6));
	float reach = width * mix(0.72, 1.0, smoothstep(0.0, 0.25, up)) * pow(1.0 - up, 0.8);
	float f = 1.0 - abs(x) / max(reach, 0.001) + (n - 0.5) * mix(0.3, 1.5, up);
	f -= 1.4 * (1.0 - smoothstep(0.0, 0.1, h)) + 3.0 * smoothstep(0.8, 1.0, h);
	float soft = max(fwidth(f), 0.04);
	float outer = smoothstep(0.0, soft, f);
	float middle = smoothstep(0.3, 0.3 + soft, f - up * 0.12);
	float inner = smoothstep(0.62, 0.62 + soft, f - up * 0.55);
	vec3 fire = mix(mix(edge, body, middle), core, inner) * brightness;
	float away = length(spot + vec2(0.0, 0.08)) / 0.41;
	float halo = max(1.0 - away * away, 0.0);
	ALBEDO = fire * outer + body * halo * halo * halo * glow * (1.0 - outer);
	ALPHA = outer;
}

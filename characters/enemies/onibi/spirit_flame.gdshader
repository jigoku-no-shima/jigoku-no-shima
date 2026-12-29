shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://characters/enemies/onibi/spirit_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.15, 0.45, 1.0);
uniform vec3 hot : source_color = vec3(0.7, 0.9, 1.0);
uniform vec3 lean = vec3(0.0);
uniform float width = 0.42;
uniform float base = -0.38;
uniform float tall = 1.7;
uniform float rise = 1.0;
uniform float heat = 0.0;
uniform float strength = 1.0;
uniform float halo = 0.2;
uniform float halo_radius = 0.65;
uniform float push = 0.22;
uniform float seed = 0.0;
uniform float speed = 1.0;
uniform bool along_z = false;
uniform int end_on = 0;

varying vec2 lpos;
varying float side;
varying float shown;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 up = along_z ? normalize(MODEL_MATRIX[2].xyz) : vec3(0.0, 1.0, 0.0);
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 face = normalize(to_cam - up * dot(to_cam, up) + vec3(0.0001, 0.0, 0.0001));
	vec3 right = normalize(cross(up, face));
	lpos = VERTEX.xy;
	float turned = smoothstep(0.4, 0.72, abs(dot(normalize(to_cam), normalize(MODEL_MATRIX[2].xyz))));
	shown = end_on == 0 ? 1.0 : (end_on > 0 ? turned : 1.0 - turned);
	side = dot(lean, right);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * size, 0.0), vec4(up * size, 0.0), vec4(face * size, 0.0), vec4(origin - face * push * size, 1.0));
}

void fragment() {
	float t = TIME * speed;
	float h = clamp((lpos.y - base) / (tall * max(rise, 0.01)), 0.0, 1.0);
	float x = lpos.x + side * h * h;
	float warp = layered_noise(vec2(x * 2.2 + seed, lpos.y * 1.6 - t * 1.4));
	x += (warp - 0.5) * 0.9 * h * width / 0.42;
	float n = layered_noise(vec2(x * 4.5 + seed * 3.1, lpos.y * 2.4 - t * 2.6));
	float lick = noise2(vec2(x * 9.0 - seed, lpos.y * 3.5 - t * 4.0));
	float body = width * pow(h, 0.45) * pow(1.0 - h, 1.35) * 2.752;
	float f = 1.0 - abs(x) / max(body, 0.001);
	f += (n - 0.5) * mix(0.5, 1.9, h) + (lick - 0.5) * mix(0.15, 1.1, h) + heat * 0.15;
	f -= (1.0 - smoothstep(0.0, 0.16, h)) * 1.1 + 1.0 - smoothstep(0.0, 0.05, h);
	float top = smoothstep(0.55, 1.0, h);
	f -= top * top * 3.0;
	float outer = smoothstep(0.0, 0.05, f);
	float mid = smoothstep(0.3, 0.35, f - h * 0.3);
	float core = smoothstep(0.62, 0.67, f - h * 0.6 + heat * 0.25);
	vec3 col = color * 0.75;
	col = mix(col, mix(color, hot, 0.55) * 1.3, mid);
	col = mix(col, hot * 1.35, core);
	float a = outer * (0.45 + 0.35 * mid + 0.2 * core);
	vec2 c = vec2(lpos.x, lpos.y - base - tall * 0.25) / halo_radius;
	float round_fade = max(1.0 - dot(c, c), 0.0);
	float glow = round_fade * round_fade * round_fade * halo * (1.0 + heat);
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	ALBEDO = (col * a * smoothstep(0.0, 0.08, edge) + color * glow) * strength * shown;
}

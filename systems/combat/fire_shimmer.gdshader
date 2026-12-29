shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float height = 7.0;
uniform float strength = 0.0;
uniform float period = 60.0;
uniform float near_start = 2.5;
uniform float near_end = 7.0;

varying vec3 wpos;
varying float y01;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) * (1.0 / 16777215.0);
}

float vnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(vec2(mod(i.x, per), i.y));
	float b = hash(vec2(mod(i.x + 1.0, per), i.y));
	float c = hash(vec2(mod(i.x, per), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, per), i.y + 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	y01 = VERTEX.y / height + 0.5;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = vec2(UV.x * period, y01 * height * 2.6 - t * 2.4);
	float nx = vnoise(p, period) - 0.5;
	float ny = vnoise(p + vec2(17.0, 3.0), period) - 0.5;
	float band = smoothstep(0.0, 0.3, y01) * (1.0 - smoothstep(0.55, 1.0, y01));
	float d = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float fade = smoothstep(near_start, near_end, d);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec2 off = vec2(nx, ny) * band * fade * strength * (0.05 / max(dist, 4.0));
	ALBEDO = texture(screen_tex, SCREEN_UV + off).rgb;
	ALPHA = clamp(band * fade * strength * 3.0, 0.0, 1.0);
}

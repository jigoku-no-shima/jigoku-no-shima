shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core : source_color = vec4(1.0);
uniform vec4 body : source_color = vec4(0.75, 0.85, 0.95, 0.6);
uniform float fill = 0.6;
uniform float torn = 0.4;
uniform float glow = 1.0;
uniform bool thrust = false;
uniform int seed = 0;

float hash(ivec2 cell) {
	uvec2 q = uvec2(cell + ivec2(seed + 4096)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n) / 4294967295.0;
}

float noise(vec2 at) {
	ivec2 cell = ivec2(floor(at));
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + ivec2(1, 0)), f.x),
			mix(hash(cell + ivec2(0, 1)), hash(cell + ivec2(1, 1)), f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = thrust ? 1.0 - abs(UV.y * 2.0 - 1.0) : UV.y;
	float gone = 1.0 - COLOR.a;
	float swell = pow(along, 0.8) * (1.0 - mix(0.3, 1.0, min(gone * 2.0, 1.0)) * smoothstep(0.7, 1.0, along));
	float depth = thrust ? 1.0 : fill;
	float ink = (across - 1.0 + depth * swell) / max(depth * swell, 0.001);
	float hairs = noise(vec2(UV2.x * 2.5, across * 26.0)) * 0.65 + noise(vec2(UV2.x * 7.0, across * 60.0)) * 0.35;
	ink -= hairs * torn * (1.35 - along) + gone * 0.55;
	float rim = thrust ? 1.0 : 1.0 - smoothstep(0.97, 1.0, across);
	float edge = max(fwidth(ink), 0.02);
	float painted = smoothstep(0.0, edge, ink) * rim;
	float bright = smoothstep(0.52, 0.52 + edge * 2.0, ink + along * 0.12);
	ALBEDO = mix(body.rgb, core.rgb, bright) * glow;
	ALPHA = painted * mix(body.a, core.a, bright) * smoothstep(0.0, 0.5, COLOR.a);
}

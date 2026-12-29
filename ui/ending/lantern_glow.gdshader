shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.28);
uniform float strength = 1.0;
uniform bool on_water = false;
instance uniform float power = 1.0;
instance uniform float level = 0.0;
instance uniform vec2 pool = vec2(1.0, 3.0);

int hash(ivec2 at) {
	int n = at.x * 374761393 + at.y * 668265263;
	n = (n ^ (n >> 13)) * 1274126177;
	return (n ^ (n >> 16)) & 255;
}

float wave(vec2 at) {
	ivec2 cell = ivec2(floor(at));
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	float a = float(hash(cell));
	float b = float(hash(cell + ivec2(1, 0)));
	float c = float(hash(cell + ivec2(0, 1)));
	float d = float(hash(cell + ivec2(1, 1)));
	return mix(mix(a, b, part.x), mix(c, d, part.x), part.y) / 255.0;
}

float soft(float away) {
	float near = clamp(1.0 - away, 0.0, 1.0);
	return near * near * (3.0 - 2.0 * near);
}

void vertex() {
	if (!on_water) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		VERTEX *= length(MODEL_MATRIX[0].xyz);
	}
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	seen.xyz /= seen.w;
	float high = (INV_VIEW_MATRIX * vec4(seen.xyz, 1.0)).y - level;
	float light;
	if (on_water) {
		vec2 at = vec2(UV.x * 2.0 - 1.0, UV.y * pool.y / pool.x - 1.0);
		float way = clamp(at.y / (pool.y / pool.x - 2.0), 0.0, 1.0);
		float bend = (wave(vec2(3.0, at.y * 1.6 - TIME * 0.8) + NODE_POSITION_WORLD.zx) - 0.5) * 0.3 * way;
		float ripple = wave(vec2(at.x * 2.0, at.y * 5.0 - TIME * 1.1) + NODE_POSITION_WORLD.xz);
		float trail = soft(abs(at.x + bend) / mix(0.3, 0.42, way)) * smoothstep(-0.1, 0.1, at.y) * pow(1.0 - way, 1.7);
		light = soft(length(at)) * mix(0.25, 0.1, smoothstep(0.75, 1.6, pool.x)) + trail * mix(0.5, 1.0, ripple);
		light *= 1.0 - smoothstep(-0.07, 0.01, high);
	} else {
		light = soft(length(UV * 2.0 - 1.0));
		light *= light * (1.0 - smoothstep(0.0, 0.08, seen.z - VERTEX.z) * smoothstep(0.02, 0.12, high));
	}
	ALBEDO = tint * light * strength * power;
}

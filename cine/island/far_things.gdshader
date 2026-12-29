shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float windows = 0.0;
uniform bool leafy = false;
uniform sampler2D leaves : filter_linear_mipmap, repeat_enable;
uniform vec3 dark : source_color = vec3(0.05, 0.15, 0.07);
uniform vec3 mid : source_color = vec3(0.12, 0.35, 0.12);
uniform vec3 light : source_color = vec3(0.38, 0.62, 0.25);
uniform vec3 other : source_color = vec3(0.5, 0.55, 0.2);
uniform float mixed = 0.25;

varying vec3 place;
varying vec3 facing;
varying float own;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.371, 0.617)));
}

void fragment() {
	float solid = 1.0;
	if (leafy) {
		vec4 leaf = texture(leaves, UV);
		float tone = clamp(leaf.r * 0.62 + COLOR.r * 0.5 - 0.04, 0.0, 1.0);
		vec3 paint = tone < 0.5 ? mix(dark, mid, tone * 2.0) : mix(mid, light, tone * 2.0 - 1.0);
		paint = mix(paint, other * (0.25 + tone), mixed * smoothstep(0.35, 1.0, leaf.g * 0.7 + own * 0.45));
		ALBEDO = paint * mix(0.88, 1.08, own);
		BACKLIGHT = paint * 0.13;
		solid = leaf.a * (1.0 + 0.1 * min(textureQueryLod(leaves, UV).x, 2.0));
	} else {
		vec3 side = pow(abs(normalize(facing)) + 0.001, vec3(4.0));
		side /= side.x + side.y + side.z;
		vec3 at = place / 5.0;
		vec3 mark = texture(grain, at.zy).rgb * side.x + texture(grain, at.xz).rgb * side.y + texture(grain, at.xy).rgb * side.z;
		ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(1.0, mark.g / 0.19, 0.5);
		EMISSION = vec3(1.0, 0.46, 0.12) * UV.x * windows * 2.4;
	}
	ALPHA = solid;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}

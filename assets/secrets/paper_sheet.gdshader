shader_type spatial;
render_mode cull_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec3 paper : source_color = vec3(0.93, 0.85, 0.68);
uniform float open = 1.0;
uniform float curl = 0.03;

void vertex() {
	float x = VERTEX.x * 2.0;
	float edge = smoothstep(0.55, 1.0, abs(x));
	VERTEX.x *= open;
	VERTEX.z += curl * edge * edge + sin(TIME * 5.0 + x * 2.0) * 0.004 * open;
	NORMAL = normalize(vec3(-sign(x) * edge * 0.6, 0.0, 1.0));
}

void fragment() {
	vec2 at = vec2(0.5 + (UV.x - 0.5) * open, UV.y);
	ALBEDO = FRONT_FACING ? texture(picture, at).rgb : paper * 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = vec3(0.18, 0.15, 0.1);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

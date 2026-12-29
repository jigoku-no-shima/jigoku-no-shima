shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float shine = 0.9;

varying flat float pulse;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float seed = COLOR.a * 40.0;
	pulse = 0.62 + 0.38 * sin(TIME * (0.5 + fract(seed) * 0.7) + seed * 6.0 + place.x * 0.8);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.2, shine * COLOR.a * pulse, step(0.4, COLOR.a));
}

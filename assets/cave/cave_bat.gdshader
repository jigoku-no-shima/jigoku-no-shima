shader_type spatial;
render_mode cull_disabled;

uniform float flap_speed = 26.0;
uniform float glint = 0.16;

void vertex() {
	float flying = INSTANCE_CUSTOM.x;
	float wing = max(abs(VERTEX.x) - 0.03, 0.0);
	float beat = sin(TIME * flap_speed + INSTANCE_CUSTOM.y * 6.28);
	VERTEX.x = mix(sign(VERTEX.x) * (min(abs(VERTEX.x), 0.03) + wing * 0.22), VERTEX.x * (1.0 - 0.15 * abs(beat)), flying);
	VERTEX.y += mix(-wing * 0.1, wing * beat * 0.95, flying);
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint;
	EMISSION = paint * glint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}

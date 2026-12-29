shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 body : source_color = vec3(0.3, 0.4, 0.38);
uniform vec3 foam : source_color = vec3(0.66, 0.72, 0.69);
uniform float reach = 0.3;
instance uniform float drop = 0.0;
instance uniform float inside = 0.0;
instance uniform float grown : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float along = UV.y;
	float side = UV.x * 2.0 - 1.0;
	if (inside > 0.0) {
		VERTEX = vec3(side * 0.088, -0.008 * (along * 2.0 - 1.0) * inside, (along * 2.0 - 1.0) * inside);
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else if (drop > 0.0) {
		VERTEX = vec3(side * mix(0.078, 0.1, along), -drop * along * along - side * side * mix(0.004, 0.03, along), reach * along);
		NORMAL = normalize(vec3(side * 0.8, 1.0, along * 0.8));
	} else {
		VERTEX = vec3(side * mix(0.34, 0.085, sqrt(along)), 0.0, (along - 1.0) * 0.75);
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
	float side = UV.x * 2.0 - 1.0;
	float pace = drop > 0.0 ? 1.0 : 0.45;
	float ropes = texture(sea_noise, vec2(side * 0.16 + 0.3, UV.y * 0.18 - TIME * 0.62 * pace)).g * 0.6 + texture(sea_noise, vec2(side * 0.34, UV.y * 0.36 - TIME * 1.1 * pace)).g * 0.4;
	float edge = smoothstep(1.0, 0.72, abs(side) + (ropes - 0.5) * 0.4);
	float white;
	float shown;
	if (inside > 0.0) {
		ropes = texture(sea_noise, vec2(side * 0.16 + 0.3, UV.y * 1.5 - TIME * 0.5)).g * 0.6 + texture(sea_noise, vec2(side * 0.34, UV.y * 3.0 - TIME * 0.9)).g * 0.4;
		white = smoothstep(0.55, 0.7, ropes) * 0.7;
		ropes *= 0.8;
		shown = mix(0.72, 0.92, white) * smoothstep(0.0, 0.05, UV.y);
	} else if (drop > 0.0) {
		white = smoothstep(0.42, 0.68, ropes + UV.y * 0.12);
		shown = mix(0.82, 0.97, white) * edge * smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.68, UV.y + (ropes - 0.5) * 0.5);
	} else {
		white = smoothstep(0.5, 0.62, ropes + UV.y * 0.08);
		shown = smoothstep(0.42, 0.75, ropes + UV.y * 0.08) * 0.42 * edge * smoothstep(1.0, 0.7, UV.y) * smoothstep(0.0, 0.55, UV.y);
	}
	if (UV.y > grown) {
		discard;
	}
	ALPHA = shown;
	ALBEDO = mix(body * (0.75 + 0.6 * ropes), foam, white);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}

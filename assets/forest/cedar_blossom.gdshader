shader_type spatial;
render_mode cull_disabled;

uniform vec3 throat : source_color = vec3(0.62, 0.14, 0.26);
uniform vec3 blush : source_color = vec3(0.8, 0.36, 0.44);
uniform vec3 rim : source_color = vec3(0.88, 0.6, 0.62);
uniform vec3 stem : source_color = vec3(0.78, 0.42, 0.42);
uniform vec3 pollen : source_color = vec3(0.98, 0.76, 0.24);
uniform vec3 nut_dark : source_color = vec3(0.3, 0.14, 0.05);
uniform vec3 nut_light : source_color = vec3(0.72, 0.42, 0.17);
instance uniform float shine = 0.02;

void fragment() {
	vec2 spot = vec2(UV.x, 1.0 - UV.y);
	vec3 paint;
	if (spot.y > 2.0) {
		float up = spot.y - 2.0;
		float stripe = 0.5 + 0.5 * sin(spot.x * 21.0 + sin(up * 7.0));
		paint = mix(nut_dark, nut_light, smoothstep(0.0, 0.75, up) * (0.72 + 0.28 * stripe));
	} else if (spot.y > 1.0) {
		paint = mix(stem, pollen, step(1.65, spot.y));
	} else {
		float side = abs(spot.x - 0.5) * 2.0;
		float vein = smoothstep(0.55, 1.0, sin((spot.x - 0.5) * (30.0 - 10.0 * spot.y) + 1.57)) * (1.0 - smoothstep(0.35, 0.85, spot.y));
		float reach = spot.y + 0.1 * side - 0.12 * vein;
		paint = mix(throat, blush, smoothstep(0.04, 0.36, reach));
		paint = mix(paint, rim, smoothstep(0.36, 0.92, reach));
		EMISSION = paint * shine;
	}
	ALBEDO = paint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

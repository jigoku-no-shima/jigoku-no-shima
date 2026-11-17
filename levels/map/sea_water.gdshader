shader_type spatial;

uniform vec3 water_color : source_color = vec3(0.03, 0.20, 0.55);
uniform float speed = 0.18;
uniform float scale = 0.6;
uniform float strength = 0.03;
uniform float fade_start = 60.0;
uniform float fade_end = 250.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r1 = sin((p.x + TIME * speed) * scale);
	float r2 = sin((p.y - TIME * speed * 0.65) * (scale * 0.8));
	float ripple = (r1 + r2) * 0.5;
	float fade = 1.0 - smoothstep(fade_start, fade_end, distance(world_pos, CAMERA_POSITION_WORLD));
	ALBEDO = water_color + ripple * strength * fade;
	ROUGHNESS = 0.4;
	METALLIC = 0.0;
}

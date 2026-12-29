shader_type spatial;

uniform vec3 crust : source_color = vec3(0.13, 0.095, 0.1);
uniform vec3 ember : source_color = vec3(0.5, 0.035, 0.01);
uniform vec3 hot : source_color = vec3(1.0, 0.27, 0.025);
uniform vec3 core : source_color = vec3(1.0, 0.72, 0.24);
uniform sampler2D plates : filter_linear_mipmap, repeat_enable;
uniform float glow = 1.5;

varying vec3 lies;
varying float bulge;

void vertex() {
	lies = VERTEX;
	bulge = clamp(VERTEX.y, 0.0, 1.0);
	VERTEX.xz *= 1.0 + pow(1.0 - bulge, 3.0) * 0.45;
}

void fragment() {
	vec4 p = texture(plates, lies.xz * 0.075 + fract(NODE_POSITION_WORLD.xz * 0.37));
	float skin = smoothstep(0.12, 0.3, p.r) * smoothstep(0.3, 0.75, bulge + (p.a - 0.5) * 0.5);
	float heat = (1.0 - bulge) * 0.7 + (p.a - 0.4) * 0.8;
	vec3 fire = mix(mix(ember, hot, smoothstep(0.05, 0.4, heat)), core, smoothstep(0.55, 0.9, heat));
	ALBEDO = mix(fire * 0.25, crust, skin * 0.85);
	EMISSION = mix(fire * (0.6 + 0.5 * heat), ember * 0.6, skin * 0.85) * glow;
	ROUGHNESS = mix(0.4, 0.8, skin);
	SPECULAR = 0.4;
}

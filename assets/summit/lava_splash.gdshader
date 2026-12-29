shader_type spatial;
render_mode cull_disabled;

uniform vec3 crust : source_color = vec3(0.13, 0.06, 0.055);
uniform vec3 ember : source_color = vec3(0.5, 0.035, 0.01);
uniform vec3 hot : source_color = vec3(1.0, 0.27, 0.025);
uniform vec3 core : source_color = vec3(1.0, 0.72, 0.24);
uniform sampler2D plates : filter_linear_mipmap, repeat_enable;
uniform float glow = 1.5;

varying float front;
varying float age;
varying flat float kin;
varying vec2 skin_at;

void vertex() {
	kin = fract(float(INSTANCE_ID) * 0.618 + 0.13);
	age = INSTANCE_CUSTOM.y;
	vec3 way = normalize(VERTEX);
	float size = length(VERTEX);
	float turn = atan(way.z, way.x);
	front = way.y;
	skin_at = vec2(turn / TAU, way.y * 0.3) + kin * 7.0;
	float tail = smoothstep(-1.0, 0.45, way.y);
	float lumps = 0.35 * sin(turn * 2.0 + kin * 40.0 + way.y * 3.0) + 0.24 * sin(turn * 3.0 - way.y * 6.0 + kin * 90.0);
	float wide = mix(0.12, 1.0, tail) * (1.0 + lumps * (1.0 - 0.6 * abs(way.y))) * mix(1.0, 0.45, kin);
	float neck = 1.0 - 0.65 * smoothstep(0.35, 0.0, abs(way.y + 0.3)) * step(0.35, kin);
	float bend = (way.y - 1.0) * (way.y - 1.0) * 0.3 * sin(kin * 50.0);
	VERTEX.xz = way.xz * size * wide * neck + vec2(bend, bend * cos(kin * 31.0)) * size;
	VERTEX.y = way.y * size * mix(1.3, 3.4, kin);
}

void fragment() {
	float skin = texture(plates, skin_at).a;
	float heat = 0.62 + 0.45 * front + (skin - 0.5) * 0.9 - age * 1.25;
	float cold = smoothstep(0.12, -0.2, heat);
	vec3 fire = mix(mix(ember, hot, smoothstep(0.0, 0.4, heat)), core, smoothstep(0.6, 0.95, heat));
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL *= sign(dot(NORMAL, VIEW));
	ALBEDO = mix(fire * 0.25, crust, cold);
	EMISSION = fire * glow * (0.35 + 0.75 * clamp(heat, 0.0, 1.0)) * (1.0 - cold);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
}

shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

#include "res://assets/rice/sky_mirror.gdshaderinc"

uniform sampler2D sea_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.12, 0.11);
uniform vec3 shallow : source_color = vec3(0.2, 0.25, 0.19);
uniform float radius = 0.145;
uniform float mirror : hint_range(0.0, 1.0) = 0.85;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float far = length(spot.xz) / radius;
	if (far > 1.0) {
		discard;
	}
	vec2 away = spot.xz / max(length(spot.xz), 0.001);
	vec2 slope = (texture(sea_noise, spot.xz * 0.9 + vec2(TIME * 0.021, -TIME * 0.013)).ba + texture(sea_noise, spot.zx * 1.7 - vec2(TIME * 0.03, TIME * 0.017)).ba - 1.0) * 0.16;
	slope += away * 0.012 * sin(far * 21.0 - TIME * 2.6) * (1.0 - far * 0.5);
	slope += away * smoothstep(0.86, 1.0, far) * 0.5;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 world_up = normalize(MODEL_NORMAL_MATRIX * up);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-view, world_up);
	back.y = abs(back.y);
	float grazing = 1.0 - clamp(dot(view, world_up), 0.0, 1.0);
	float shine = mirror * (0.1 + 0.9 * pow(grazing, 3.0));
	float edge = smoothstep(0.7, 1.0, far);
	ALPHA = mix(mix(0.78, 0.45, edge), 1.0, shine);
	ALBEDO = mix(deep, shallow, edge) * (1.0 - shine);
	EMISSION = mirrored(back) * shine;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_up, 0.0)).xyz);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}

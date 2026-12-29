shader_type spatial;
render_mode fog_disabled;

#include "res://characters/enemies/enma/enma_eyes.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0, 1.0, 1.05);
uniform float own_light = 0.75;

varying vec3 face;

void vertex() {
	face = (to_head * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 skin = texture(paint, UV);
	vec4 eye = enma_eye(face, skin.a);
	vec3 color = mix(skin.rgb, eye.rgb, eye.a);
	ALBEDO = color * tint;
	EMISSION = color * own_light;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}

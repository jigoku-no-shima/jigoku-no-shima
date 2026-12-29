shader_type spatial;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground = -10000.0;
uniform vec3 drag = vec3(0.0);
uniform float splay = 0.8;

void vertex() {
	float along = UV2.x;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 heart = MODEL_MATRIX[3].xyz;
	vec3 out_way = MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[1].xyz * VERTEX.y;
	vec3 down_way = -MODEL_MATRIX[2].xyz;
	world += drag * along * along * (0.75 + 0.5 * UV2.y);
	float deep = ground + 0.003 + 0.007 * UV2.y - world.y;
	if (deep > 0.0 && along > 0.0) {
		vec2 flat_way = out_way.xz * 14.0 + down_way.xz * 0.6 + drag.xz * 12.0;
		float far = length(flat_way);
		world.y += deep;
		world.xz += flat_way / max(far, 0.001) * deep * splay * min(far, 1.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec3 stroke = mix(vec3(1.0), texture(picture, UV / 0.9).rgb * 4.0, 0.6);
	ALBEDO = COLOR.rgb * stroke;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}

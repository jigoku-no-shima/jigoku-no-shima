shader_type spatial;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.72, 0.7, 0.64);
uniform float size = 1.3;
uniform vec3 earth : source_color = vec3(0.34, 0.25, 0.17);
uniform vec3 moss : source_color = vec3(0.6, 0.62, 0.42);
uniform vec3 glow : source_color = vec3(0.56, 0.6, 0.68);
uniform float glow_strength = 0.115;

varying vec3 place;
varying vec3 facing;
varying float high;
varying flat vec4 own;

vec4 chance(vec2 at) {
	uvec2 cell = uvec2(ivec2(floor(at * 16.0)) + 65536);
	uint mixed = cell.x * 1597334677u ^ cell.y * 3812015801u;
	uvec4 many = uvec4(mixed, mixed * 747796405u, mixed * 2891336453u, mixed * 1181783497u);
	many = (many ^ (many >> uvec4(15u))) * 2246822519u;
	return vec4((many ^ (many >> uvec4(13u))) & uvec4(65535u)) / 65535.0;
}

void vertex() {
	own = chance(MODEL_MATRIX[3].xz);
	vec3 bend = (own.xyz - 0.5) * 4.0;
	VERTEX *= 1.0 + 0.2 * sin(dot(VERTEX, bend) + own.w * 6.28);
	vec3 stretch = vec3(0.8 + 0.45 * own.y, 0.75 + 0.6 * own.z, 0.85 + 0.35 * own.w);
	VERTEX *= stretch;
	NORMAL = normalize(NORMAL / stretch);
	high = VERTEX.y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 way = normalize(facing);
	vec3 share = pow(abs(way), vec3(5.0));
	share /= share.x + share.y + share.z;
	vec3 at = place / size + own.xyz;
	vec3 brush = texture(paint, at.zy).rgb * share.x + texture(paint, at.xz).rgb * share.y + texture(paint, at.xy).rgb * share.z;
	float stroke = clamp(brush.g * 7.0, 0.5, 1.4);
	float broad = texture(blots, at.xz * 0.5 + at.y * 0.3).r;
	vec3 stone = tint * stroke * mix(0.74, 1.1, own.x) * mix(vec3(1.05, 1.0, 0.92), vec3(0.94, 1.0, 1.06), own.y);
	stone *= mix(0.72, 1.12, smoothstep(-0.5, 0.8, way.y));
	float green = step(0.62, own.w) * smoothstep(0.72, 0.98, broad + 0.35 * own.z + 0.25 * way.y - 0.1);
	stone = mix(stone, moss * stroke, green * 0.7);
	stone = mix(earth * stroke, stone, smoothstep(-0.05, 0.3, high + (broad - 0.5) * 0.35));
	ALBEDO = stone;
	ROUGHNESS = 0.95;
	SPECULAR = 0.3;
	EMISSION = glow * glow_strength * (1.0 - 0.2 * green);
}

shader_type spatial;

#include "res://assets/wind/wind.gdshaderinc"
#include "res://assets/wind/cloth_push.gdshaderinc"

uniform sampler2D picture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.35, 0.06, 0.22);
uniform float drop = 0.57;
uniform float sway = 0.05;
uniform float speed = 1.0;

varying vec3 cloth;

void vertex() {
	cloth = VERTEX;
	float t = TIME * speed + MODEL_MATRIX[3].x;
	float low = clamp(-VERTEX.y / drop, 0.0, 1.0);
	float gust = min(1.6 * wind_force(MODEL_MATRIX[3].xz, TIME), 1.5);
	float wave = 0.6 * sin(t * 1.5 + VERTEX.x * 1.9) + 0.4 * sin(t * 2.7 + VERTEX.x * 3.7 + VERTEX.y * 4.0);
	VERTEX.z += sway * gust * (wave + 0.35) * low * sqrt(low);
	VERTEX.x += sway * 0.12 * gust * sin(t * 1.1 + 1.0) * low * low;
	VERTEX += shoved(cloth, MODEL_MATRIX, max(-cloth.y, 0.0), 1.0);
}

void fragment() {
	float weft = texture(picture, cloth.xy * 1.6).g;
	float warp = texture(picture, cloth.yx * 1.6 + 0.31).g;
	float broad = texture(blots, cloth.xy * 0.45 + 0.2).r;
	float low = clamp(-cloth.y / drop, 0.0, 1.0);
	float fold = 0.5 + 0.5 * sin(cloth.x * 26.0 + broad * 5.0);
	float tone = mix(0.7, 1.25, weft * 0.5 + warp * 0.5) * mix(0.75, 1.2, broad) * mix(1.0, 0.78 + 0.3 * fold, low);
	vec3 aged = mix(color, vec3(dot(color, vec3(0.33))) * vec3(1.15, 1.0, 0.8), 0.45 * low * low * broad);
	ALBEDO = aged * tone;
	ROUGHNESS = 0.95;
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}

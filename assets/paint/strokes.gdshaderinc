uniform sampler2D wood_strokes : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_strokes : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D straw_strokes : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D straw_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_strokes : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stroke_blots : filter_linear_mipmap, repeat_enable;
uniform float stroke_strength : hint_range(0.0, 1.0) = 0.8;
uniform float stroke_relief = 0.9;
uniform float stroke_vary : hint_range(0.0, 0.5) = 0.13;
uniform float stroke_wear : hint_range(0.0, 1.0) = 0.6;

varying vec3 stroke_spot;
varying vec3 stroke_side;
varying vec4 stroke_edge;
varying flat vec3 stroke_along;
varying flat vec3 stroke_across;
varying flat vec3 stroke_out;
varying flat vec3 stroke_kind;

float stroke_chance(vec4 piece) {
	return piece.z > 0.5 ? fract(piece.z) / 0.9 : 0.5;
}

mat3 stroke_frame(vec4 piece) {
	vec3 along = piece.z > 0.5 ? normalize(vec3(piece.x, 1.0 - abs(piece.x) - abs(piece.y), piece.y)) : vec3(0.0, 1.0, 0.0);
	vec3 first = normalize(cross(along, abs(along.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 across = first * cos(piece.w) + cross(along, first) * sin(piece.w);
	return mat3(along, across, cross(along, across));
}

vec3 stroke_start(vec4 piece) {
	return fract(stroke_chance(piece) * vec3(7.13, 13.7, 23.9)) * 3.0;
}

vec3 stroke_mark(vec4 piece) {
	float chance = stroke_chance(piece);
	return vec3(floor(piece.z), 1.0 + (chance - 0.5) * 2.0 * stroke_vary, (fract(chance * 17.0) - 0.5) * 0.4 * stroke_vary);
}

void stroke_from(vec2 at, vec2 dx, vec2 dy, float share, vec3 u, vec3 v, inout vec3 stroke, inout vec3 bump, inout float broad) {
	vec3 paint;
	vec2 slope;
	int kind = int(stroke_kind.x + 0.5);
	if (kind == 1) {
		paint = textureGrad(wood_strokes, at / 1.3, dx / 1.3, dy / 1.3).rgb;
		slope = textureGrad(wood_relief, at / 1.3, dx / 1.3, dy / 1.3).rg;
	} else if (kind == 3) {
		paint = textureGrad(straw_strokes, at / 0.8, dx / 0.8, dy / 0.8).rgb;
		slope = textureGrad(straw_relief, at / 0.8, dx / 0.8, dy / 0.8).rg;
	} else if (kind == 4) {
		paint = textureGrad(cloth_strokes, at / 0.6, dx / 0.6, dy / 0.6).rgb;
		slope = textureGrad(cloth_relief, at / 0.6, dx / 0.6, dy / 0.6).rg;
	} else {
		paint = textureGrad(stone_strokes, at / 1.5, dx / 1.5, dy / 1.5).rgb;
		slope = textureGrad(stone_relief, at / 1.5, dx / 1.5, dy / 1.5).rg;
	}
	slope = slope * 2.0 - 1.0;
	stroke += paint * share;
	bump += (u * slope.x - v * slope.y) * share;
	broad += textureGrad(stroke_blots, at * 0.31, dx * 0.31, dy * 0.31).r * share;
}

vec3 stroke_over(vec3 paint, out vec3 bump) {
	vec3 share = pow(abs(normalize(stroke_side)), vec3(8.0));
	share = max(share / (share.x + share.y + share.z) - 0.03, 0.0);
	share /= share.x + share.y + share.z;
	vec3 dx = dFdx(stroke_spot);
	vec3 dy = dFdy(stroke_spot);
	vec3 stroke = vec3(0.0);
	float broad = 0.0;
	bump = vec3(0.0);
	if (share.z > 0.0) {
		stroke_from(stroke_spot.xy, dx.xy, dy.xy, share.z, stroke_along, stroke_across, stroke, bump, broad);
	}
	if (share.y > 0.0) {
		stroke_from(stroke_spot.xz, dx.xz, dy.xz, share.y, stroke_along, stroke_out, stroke, bump, broad);
	}
	if (share.x > 0.0) {
		vec2 squeeze = vec2(0.35, 1.0);
		stroke_from(stroke_spot.yz * squeeze, dx.yz * squeeze, dy.yz * squeeze, share.x, stroke_across, stroke_out, stroke, bump, broad);
	}
	stroke = mix(vec3(1.0), stroke * 4.0, stroke_strength);
	bump *= stroke_relief;
	paint *= mix(1.0, 0.72, smoothstep(0.3, 0.85, dot(paint, vec3(0.3, 0.6, 0.1))));
	vec3 done = paint * stroke * mix(0.68, 1.3, broad) * (stroke_kind.y + stroke_kind.z * vec3(1.0, 0.0, -1.0));
	float worn = smoothstep(0.72, 1.05, broad * 0.75 + stroke.g * 0.35) * 0.4 * stroke_wear;
	if (stroke_edge.z > 0.0) {
		vec2 left = stroke_edge.zw - abs(stroke_edge.xy);
		float near = min(left.x, left.y);
		float soft = fwidth(near);
		float rim = 1.0 - smoothstep(0.006, 0.021 + soft, near + (0.5 - broad) * 0.014);
		worn = max(worn, rim * clamp(0.022 / max(soft, 0.0001), 0.0, 1.0) * smoothstep(0.25, 0.75, 0.25 + 0.5 * stroke.g + 0.35 * broad) * stroke_wear);
	}
	return mix(done, mix(done, vec3(dot(done, vec3(0.33))), 0.25) * mix(1.7, 1.15, smoothstep(0.1, 0.5, done.g)) + 0.01, clamp(worn, 0.0, 1.0));
}

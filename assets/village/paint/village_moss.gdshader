shader_type spatial;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D blots : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.45, 0.33, 0.23);
uniform float size = 1.7;
uniform float strength : hint_range(0.0, 1.0) = 0.8;
uniform float relief_depth = 1.0;
uniform vec3 grain = vec3(0.0, 1.0, 0.0);
uniform bool roof = false;
uniform float cut_light = 1.0;
uniform float vary : hint_range(0.0, 0.5) = 0.17;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float worn_light = 1.8;
uniform float edge_width = 0.014;
uniform float foot = 0.3;
uniform float foot_strength : hint_range(0.0, 1.0) = 0.6;
uniform float moss : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dirt_color : source_color = vec3(0.24, 0.17, 0.11);
uniform vec3 moss_dark : source_color = vec3(0.17, 0.21, 0.1);
uniform vec3 moss_light : source_color = vec3(0.33, 0.39, 0.19);

uniform vec4 patches[8];
uniform float lobe = 0.09;
uniform float reach = 1.0;
uniform float rise = 0.03;
uniform float inner = 0.0;
uniform vec3 olive_dark : source_color = vec3(0.25, 0.28, 0.12);
uniform vec3 olive_light : source_color = vec3(0.35, 0.385, 0.18);

varying vec3 body;
varying vec3 spot;
varying vec3 side;
varying float high;
varying float up;
varying flat vec3 along_view;
varying flat vec3 across_view;
varying flat vec3 out_view;
varying flat vec3 shade;
varying flat vec2 half_size;

float chance_of(int cell) {
	uint h = uint(cell + 4096) * 747796405u + 2891336453u;
	h = ((h >> 16u) ^ h) * 277803737u;
	return float((h >> 12u) & 1023u) / 1023.0;
}

float hanging(float along) {
	float at = along / lobe;
	int cell = int(floor(at));
	float from_middle = fract(at) * 2.0 - 1.0;
	return (0.3 + 0.7 * chance_of(cell)) * (0.5 + 0.5 * sqrt(max(1.0 - from_middle * from_middle, 0.0)));
}

float moss_cover() {
	vec2 wall = vec2(body.x + body.z, body.y);
	float bend = textureLod(blots, wall * 0.9, 5.0).r - 0.5;
	float bend_more = textureLod(blots, wall.yx * 1.3 + 0.4, 5.0).r - 0.5;
	float around = atan(-body.z, body.x) + bend * 0.12;
	float high_up = body.y + bend_more * 0.05;
	float from_axis = length(body.xz);
	float cover = -1.0;
	for (int i = 0; i < 8; i++) {
		vec4 it = patches[i];
		if (it.w <= 0.0) {
			continue;
		}
		float away = mod(around - it.x + PI, TAU) - PI;
		float inside = 1.0 - away * away / (it.y * it.y);
		if (inside <= 0.0) {
			continue;
		}
		float taper = sqrt(inside);
		float metres = away * reach + bend_more * lobe * 1.6;
		float drip = max(1.0 - metres * metres / (lobe * lobe * 0.4), 0.0);
		float second = (metres - lobe * 1.7) / lobe;
		drip = max(sqrt(drip), 0.55 * sqrt(max(1.0 - second * second * 4.0, 0.0)));
		float long = it.w * taper * max(0.5 * hanging(metres + float(i) * 1.7) + 0.12, 0.85 * drip);
		float tall = rise * taper * (0.4 + hanging(metres * 1.3 + float(i) * 2.3));
		float here = min(long - (it.z - high_up), tall - (high_up - it.z));
		if (inner > 0.0) {
			here = min(here, from_axis - inner - 0.07 * (1.0 - taper * hanging(metres + 5.0)));
		}
		cover = max(cover, here);
	}
	return cover;
}

void vertex() {
	body = VERTEX;
	vec3 along = normalize(grain);
	float turn = 0.0;
	float chance = 0.5;
	half_size = vec2(0.0);
	if (roof) {
		vec3 down = vec3(0.0, -1.0, 0.0) + NORMAL * NORMAL.y;
		along = length(down) > 0.05 ? normalize(down) : vec3(1.0, 0.0, 0.0);
	} else if (COLOR.a < 0.98) {
		vec2 packed = COLOR.rg * 2.0 - 1.0;
		along = vec3(packed.x, 1.0 - abs(packed.x) - abs(packed.y), packed.y);
		along = normalize(along);
		turn = COLOR.a * 2.0;
	}
	if (COLOR.a < 0.98) {
		chance = COLOR.b;
		half_size = UV2;
	}
	vec3 across = roof && abs(NORMAL.y) < 0.999 ? normalize(cross(NORMAL, along)) : normalize(cross(along, abs(along.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 outward = cross(along, across);
	vec3 turned = across * cos(turn) + outward * sin(turn);
	outward = cross(along, turned);
	spot = vec3(dot(VERTEX, along), dot(VERTEX, turned), dot(VERTEX, outward));
	side = vec3(dot(NORMAL, along), dot(NORMAL, turned), dot(NORMAL, outward));
	if (roof) {
		float steep = sqrt(max(1.0 - NORMAL.y * NORMAL.y, 0.0));
		if (steep > 0.3) {
			spot.x = -VERTEX.y / steep;
		}
	} else {
		spot += fract(chance * vec3(7.13, 13.7, 23.9)) * 3.0;
	}
	mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	along_view = normalize(to_view * along);
	across_view = normalize(to_view * turned);
	out_view = normalize(to_view * outward);
	shade = 1.0 + (chance - 0.5) * 2.0 * vary + (fract(chance * 17.0) - 0.5) * 0.4 * vary * vec3(1.0, 0.0, -1.0);
	high = VERTEX.y;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void paint_side(vec2 at, vec2 dx, vec2 dy, float share, vec3 u, vec3 v, inout vec3 paint, inout vec3 bump, inout float blot) {
	paint += textureGrad(picture, at / size, dx / size, dy / size).rgb * share;
	vec2 slope = textureGrad(relief, at / size, dx / size, dy / size).rg * 2.0 - 1.0;
	bump += (u * slope.x - v * slope.y) * share;
	blot += textureGrad(blots, at * 0.31, dx * 0.31, dy * 0.31).r * share;
}

void fragment() {
	vec3 share = pow(abs(normalize(side)), vec3(8.0));
	share = max(share / (share.x + share.y + share.z) - 0.03, 0.0);
	share /= share.x + share.y + share.z;
	vec3 dx = dFdx(spot);
	vec3 dy = dFdy(spot);
	vec3 stroke = vec3(0.0);
	vec3 bump = vec3(0.0);
	float broad = 0.0;
	if (share.z > 0.0) {
		paint_side(spot.xy, dx.xy, dy.xy, share.z, along_view, across_view, stroke, bump, broad);
	}
	if (share.y > 0.0) {
		paint_side(spot.xz, dx.xz, dy.xz, share.y, along_view, out_view, stroke, bump, broad);
	}
	if (share.x > 0.0) {
		vec3 squeeze = vec3(0.35, 1.0, 1.0);
		paint_side(spot.yz * squeeze.xy, dx.yz * squeeze.xy, dy.yz * squeeze.xy, share.x, across_view, out_view, stroke, bump, broad);
	}
	stroke = mix(vec3(1.0), stroke * 4.0, strength);
	float brush = stroke.g;
	vec3 paint = tint * shade * stroke * mix(0.62, 1.3, broad) * mix(1.0, cut_light, share.x);

	float worn = smoothstep(0.72, 1.05, broad * 0.75 + brush * 0.35) * 0.5 * wear;
	if (half_size.x > 0.0) {
		vec2 left = half_size - abs(UV);
		float near = min(left.x, left.y);
		float soft = fwidth(near);
		float seen = clamp(edge_width * 1.6 / max(soft, 0.0001), 0.0, 1.0);
		float rim = 1.0 - smoothstep(edge_width * 0.4, edge_width * 1.5 + soft, near + (0.5 - broad) * edge_width);
		worn = max(worn, rim * seen * smoothstep(0.25, 0.75, 0.25 + 0.5 * brush + 0.35 * broad) * wear * 1.9);
	}
	worn = clamp(worn, 0.0, 1.0);
	paint = mix(paint, mix(paint, vec3(dot(paint, vec3(0.33))), 0.25) * worn_light + 0.012, worn);

	float low = foot > 0.0 ? smoothstep(1.0, 0.0, high / foot + (broad - 0.5) * 0.9 + (brush - 1.0) * 0.25) : 0.0;
	paint = mix(paint, dirt_color * (0.55 + 0.45 * brush), low * foot_strength);
	float green = moss > 0.0 ? smoothstep(0.42, 0.62, moss + (up - 0.5) * 0.35 + (broad - 0.5) * 1.1 + (brush - 1.0) * 0.18) : 0.0;
	paint = mix(paint, mix(moss_dark, moss_light, clamp(broad * 0.8 + 0.4 * brush - 0.3, 0.0, 1.0)), green * 0.88);

	float cover = moss_cover();
	float thin = fwidth(cover);
	float olive = smoothstep(-0.002 - thin, 0.002 + thin, cover);
	float lit = smoothstep(-0.004, 0.004 + thin, cover - 0.018 - 0.03 * max(broad - 0.5, 0.0));
	paint *= mix(1.0, 0.72, smoothstep(-0.018, 0.0, cover));
	paint = mix(paint, mix(olive_dark, olive_light, lit) * mix(0.9, 1.08, broad), olive);

	ALBEDO = paint;
	NORMAL = normalize(NORMAL + bump * relief_depth * (1.0 - 0.6 * max(green, olive)));
	ROUGHNESS = clamp(roughness + 0.1 * (1.0 - brush) - metallic * 0.12 * worn + 0.1 * green, 0.0, 1.0);
	METALLIC = metallic * (1.0 - low) * (1.0 - green);
	SPECULAR = 0.3 * (1.0 - olive);
}

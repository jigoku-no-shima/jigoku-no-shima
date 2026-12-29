shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore : filter_linear, repeat_disable;
uniform vec2 area = vec2(50.0, 42.0);
uniform vec2 middle = vec2(313.0, 73.0);
uniform float turn = 0.0075;
uniform vec2 drift = vec2(0.0, 0.0);
uniform float tile = 19.0;
uniform float depth = 0.17;
uniform float bank_in = 0.2;
uniform float swell = 0.16;
uniform float glow = 1.5;
uniform vec3 crust : source_color = vec3(0.13, 0.095, 0.1);
uniform vec3 crust_light : source_color = vec3(0.33, 0.26, 0.26);
uniform vec3 ember : source_color = vec3(0.5, 0.035, 0.01);
uniform vec3 hot : source_color = vec3(1.0, 0.27, 0.025);
uniform vec3 core : source_color = vec3(1.0, 0.72, 0.24);
instance uniform float flare : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 splash = vec4(0.0);

const float SHORE_REACH = 3.0;
const int STEPS = 9;

varying vec3 world;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) * (1.0 / 16777215.0);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec2 carried(vec2 at) {
	float a = TIME * turn;
	vec2 from = at - middle;
	return mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * from - drift * TIME;
}

float gap_at(vec2 lies) {
	float open = noise(lies * 0.13 + 7.0) * 0.65 + noise(lies * 0.31 + 31.0) * 0.35;
	return mix(0.045, 0.42, smoothstep(0.34, 0.78, open + flare * 0.18));
}

float height(vec4 p, float gap, float away) {
	float plate = smoothstep(gap, gap + 0.2, p.r) * (0.55 + 0.45 * p.g);
	float crack = 1.0 - (1.0 - smoothstep(0.05, 0.45, p.b)) * 0.45 * smoothstep(gap + 0.1, gap + 0.4, p.r);
	float bank = 1.0 - smoothstep(bank_in, bank_in + 0.3, away + (p.a - 0.5) * 0.4);
	return max(plate * crack + (p.a - 0.5) * 0.12 * plate, bank * (0.75 + 0.35 * p.a));
}

float ring_at(vec2 at, float rough) {
	float off = distance(at, splash.xy) + (rough - 0.5) * 0.45;
	float line = splash.z * 1.7 + 0.35;
	return splash.w * max(1.0 - smoothstep(0.03, 0.24, abs(off - line)), (1.0 - smoothstep(0.1, 0.5, off)) * 0.6 * (1.0 - splash.z));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = textureLod(shore, UV, 0.0).r * SHORE_REACH;
	vec2 lies = carried(world.xz);
	float slow = noise(lies * 0.28 + vec2(TIME * 0.05, 3.0)) * 0.6 + noise(lies * 0.7 - vec2(TIME * 0.09, 11.0)) * 0.4;
	float lift = (slow - 0.35) * swell * (2.0 + flare * 3.0) * smoothstep(0.1, 1.4, away);
	lift += ring_at(world.xz, 0.5) * 0.09;
	VERTEX.y += lift + swell * 0.5 * (1.0 - smoothstep(0.0, 0.6, away));
	world.y += lift;
}

void fragment() {
	vec3 way = normalize(world - CAMERA_POSITION_WORLD);
	vec2 per_metre = 1.0 / area;
	float gap = gap_at(carried(world.xz));
	vec2 slide = way.xz / max(-way.y, 0.22) * depth;
	vec2 at = world.xz;
	vec2 gx = dFdx(carried(world.xz) / tile);
	vec2 gy = dFdy(carried(world.xz) / tile);
	float far = smoothstep(18.0, 34.0, distance(world, CAMERA_POSITION_WORLD));
	vec4 p = vec4(0.0);
	float away = 0.0;
	float high = 0.0;
	float layer = 1.0;
	float before = 0.0;
	for (int i = 0; i <= STEPS; i++) {
		layer = 1.0 - float(i) / float(STEPS);
		at = world.xz + slide * (1.0 - layer) * (1.0 - far);
		p = textureGrad(plates, carried(at) / tile, gx, gy);
		away = texture(shore, UV + (at - world.xz) * per_metre).r * SHORE_REACH;
		high = height(p, gap, away);
		if (high >= layer || far >= 1.0) {
			break;
		}
		before = high - layer;
	}
	float over = high - layer;
	if (far < 1.0 && layer < 1.0) {
		at -= slide / float(STEPS) * clamp(over / max(over - before, 0.001), 0.0, 1.0) * (1.0 - far);
		p = textureGrad(plates, carried(at) / tile, gx, gy);
		away = texture(shore, UV + (at - world.xz) * per_metre).r * SHORE_REACH;
		high = height(p, gap, away);
	}
	const float D = 0.05;
	vec2 uv = UV + (at - world.xz) * per_metre;
	float hx = height(textureGrad(plates, carried(at + vec2(D, 0.0)) / tile, gx, gy), gap, texture(shore, uv + vec2(D, 0.0) * per_metre).r * SHORE_REACH);
	float hz = height(textureGrad(plates, carried(at + vec2(0.0, D)) / tile, gx, gy), gap, texture(shore, uv + vec2(0.0, D) * per_metre).r * SHORE_REACH);
	vec3 normal = normalize(vec3((high - hx) * depth / D, 1.0, (high - hz) * depth / D));
	NORMAL = normalize(mix((VIEW_MATRIX * vec4(normal, 0.0)).xyz, NORMAL, 0.15));

	vec2 lies = carried(at);
	float bank = 1.0 - smoothstep(bank_in, bank_in + 0.3, away + (p.a - 0.5) * 0.4);
	float solid = max(smoothstep(gap, gap + 0.07, p.r), bank);
	float ring = ring_at(at, p.a);
	solid *= 1.0 - ring;
	float skin = texture(plates, lies / tile * 1.7 + vec2(TIME * 0.012, -TIME * 0.007)).a;
	float stream = texture(plates, lies / tile * 0.9 - vec2(TIME * 0.02, TIME * 0.009) + skin * 0.08).a;
	float middle_of = 1.0 - clamp(p.r / max(gap, 0.02), 0.0, 1.0);
	float shore_heat = smoothstep(bank_in, bank_in + 0.8, away);
	float heat = mix(0.45, 1.0, shore_heat) * (0.38 + 0.4 * middle_of * smoothstep(0.02, 0.2, gap) + 0.55 * (stream - 0.35) + 0.4 * (skin - 0.5)) + flare * 0.25 + ring * 0.36;
	vec3 fire = mix(ember, hot, smoothstep(0.05, 0.4, heat));
	fire = mix(fire, core, smoothstep(0.5, 0.95, heat + (skin - 0.5) * 0.9));
	fire *= mix(0.62, 1.0, smoothstep(0.32, 0.6, skin * 0.6 + stream * 0.4));

	float beat = 0.5 + 0.5 * sin(TIME * 0.5 + p.g * 40.0);
	float smoulder = smoothstep(0.72, 1.0, sin(p.g * 60.0 + TIME * 0.11)) * (1.0 - bank);
	float open = smoothstep(0.45, 0.75, noise(lies * 0.45 + vec2(TIME * 0.05, 50.0)) + smoulder * 0.3 + flare * 0.4) * (1.0 - bank);
	float crack = (1.0 - smoothstep(0.08, 0.34, p.b)) * open;
	float lip = 1.0 - smoothstep(gap, gap + 0.3, p.r);
	float low = 1.0 - smoothstep(0.15, 0.75, high);
	vec3 warm = mix(ember, hot, lip * 0.6) * (lip * mix(0.5, 1.0, beat) + low * 0.35) * (1.0 - bank);
	float far_lip = smoothstep(bank_in - 0.05, bank_in + 0.25, away) * bank;
	warm += ember * (far_lip * 1.2 + smoulder * (0.35 + 0.5 * p.a));
	warm += mix(ember, hot, crack) * crack * (0.7 + 0.5 * beat);

	vec3 rock = mix(crust, crust_light, smoothstep(0.35, 0.75, p.a) * 0.55 + smoothstep(0.6, 1.0, high) * 0.3);
	rock *= mix(1.0, 0.62, p.g * (1.0 - bank));
	ALBEDO = mix(fire * 0.25, rock, solid);
	EMISSION = mix(fire * (0.55 + 0.75 * clamp(heat, 0.0, 1.0)), warm * 0.8, solid) * glow * (1.0 + flare * 0.9);
	ROUGHNESS = mix(0.55, 0.88, solid);
	SPECULAR = 0.3;
}

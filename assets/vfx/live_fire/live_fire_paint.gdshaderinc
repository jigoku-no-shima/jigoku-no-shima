uniform vec3 smoulder : source_color = vec3(0.5, 0.055, 0.015);
uniform vec3 body : source_color = vec3(0.95, 0.3, 0.045);
uniform vec3 heart : source_color = vec3(1.0, 0.72, 0.3);
uniform vec3 soot_color : source_color = vec3(0.16, 0.06, 0.035);
uniform float solid = 42.0;
uniform float from_heat = 0.05;
uniform float to_heat = 0.42;
uniform float inner = 0.68;
uniform float round_it = 0.36;
uniform float under = 0.17;
uniform float lit = 0.2;
uniform float low_warm = 0.05;
uniform float cools = 0.2;
uniform float start_warm = 0.06;
uniform float bands = 6.0;
uniform float painted = 0.55;
uniform float soot = 2.2;

float opened(float heat) {
	float x = max((heat - from_heat) / (to_heat - from_heat), 0.0);
	float y = min(x, 1.0);
	return (to_heat - from_heat) * (y * y * y - 0.5 * y * y * y * y + x - y);
}

float covered(float a, float b) {
	float d = b - a;
	return abs(d) < 0.004 ? smoothstep(from_heat, to_heat, 0.5 * (a + b)) : (opened(b) - opened(a)) / d;
}

void fragment() {
	vec3 way = spot - eye;
	float long = length(way);
	vec3 ray = way / long;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
	float stop = min(1.0, (seen.z / seen.w) / VERTEX.z) * long;
#ifdef RING
	float t = begins(ray, long, stop);
	float stride = clamp(t * 0.0035, finest * rough / grid.y, 0.06);
#else
	vec3 low = (low_end - eye) / ray;
	vec3 high = (high_end - eye) / ray;
	vec3 near = min(low, high);
	float t = max(max(near.x, near.z), max(near.y, 0.0));
#ifdef SPIRIT
	float open_to = stop;
	vec3 far = max(low, high);
	stop = min(stop, min(far.y, min(far.x, far.z)));
#endif
#endif
#ifndef SPIRIT
	if (t >= stop) {
		discard;
	}
#endif
	float left = 1.0;
	float dim = 1.0;
	float core = 0.0;
	float warm = 0.0;
	float weight = 0.0;
	vec3 dark = vec3(0.0);
	float before = 0.0;
	float gap = stride * 3.0;
	vec3 off = 2.2 / grid;
	vec2 bend;
#ifdef COMET
	vec2 reach = reach_of(ray, bend);
	t = max(t, reach.x);
	stop = min(stop, reach.y);
	if (t >= stop) {
		discard;
	}
#endif
#ifdef RING
	vec3 last = cell_at(eye + ray * t, bend);
#endif
	for (int i = 0; i < 160 && t < stop; i++) {
		float go = min(gap, stop - t);
		vec3 p = eye + ray * (t + go);
		vec3 at = cell_at(p, bend);
		vec2 found = fire_at(at);
#ifdef RING
		found *= clear_of(t * length(ray.xz));
#endif
		bool here = found.r > 0.01;
#ifdef RING
		here = here || (gap > stride * 1.5 && glow_at(at) * clear_of(t * length(ray.xz)) > 0.03);
#endif
		if (here && gap > stride * 1.5 && before <= 0.01) {
			gap = stride;
			continue;
		}
		t += go;
#ifdef RING
		vec3 went = at - last;
		went.x -= round(went.x);
		last = at;
#endif
		float cover = 1.0 - exp(-covered(before, found.r) * solid * go * grows_in(at.y));
		float mean = 0.5 * (before + found.r);
		before = found.r;
		gap = here ? stride : min(gap * 1.5, stride * 3.0);
		float smoke = found.g * soot * go * (1.0 - cover);
		if (smoke > 0.0005) {
			float light = glow_at(at);
			dark += left * smoke * soot_color * (0.25 + 5.0 * light);
			left *= 1.0 - smoke;
		}
		core += mean * go * dim * left;
		dim *= exp(-mean * go * 10.0);
		if (cover < 0.003) {
			continue;
		}
		float mine = left * cover;
		if (mine > 0.02) {
#ifdef RING
			at -= 0.5 * went;
#elif !defined(COMET)
			at = cell_at(p - ray * go * 0.5, bend);
#endif
			vec3 seen_by = vec3(ray.x * bend.x + ray.z * bend.y, ray.y, ray.z * bend.x - ray.x * bend.y);
#ifdef COMET
			mat3 turn;
			seen_by = lie_at(p - ray * go * 0.5, bend, at, turn) ? normalize(ray * turn) : ray;
#endif
			vec3 slope = vec3(1.0, -1.0, -1.0) * fire_at(at + off * vec3(1.0, -1.0, -1.0)).r + vec3(-1.0, -1.0, 1.0) * fire_at(at + off * vec3(-1.0, -1.0, 1.0)).r + vec3(-1.0, 1.0, -1.0) * fire_at(at + off * vec3(-1.0, 1.0, -1.0)).r + fire_at(at + off).r;
			vec3 out_way = -slope / max(length(slope), 0.02);
			vec3 step_x = vec3(5.0 / grid.x, 0.0, 0.0);
			vec3 step_z = vec3(0.0, 0.0, 5.0 / grid.z);
			float light = glow_at(at);
			vec2 toward = vec2(glow_at(at + step_x) - glow_at(at - step_x), glow_at(at + step_z) - glow_at(at - step_z));
			float facing = -dot(out_way, seen_by);
			float heatotal = start_warm + 0.45 * mean + round_it * (smoothstep(-0.1, 0.9, facing) - 0.35) - under * out_way.y + lit * clamp(dot(out_way.xz, toward) / max(light, 0.02) * 1.5, -1.0, 1.0) + 0.5 * light + low_warm * (1.0 - smoothstep(0.05, 0.4, above(at.y))) - cools * smoothstep(0.25, 0.85, above(at.y)) - 0.55 * (1.0 - grows_in(at.y));
			warm += mine * heatotal;
			weight += mine;
		}
		left *= 1.0 - cover;
		if (left < 0.015) {
			break;
		}
	}
#ifndef SPIRIT
	if (left > 0.996) {
		discard;
	}
#endif
	float total = warm / max(weight, 0.001) + inner * (1.0 - exp(-core * 26.0)) * smoothstep(0.25, 0.95, weight);
	total = clamp(total, 0.0, 1.0);
	float steps = total * bands;
	total = mix(total, (floor(steps) + smoothstep(0.3, 0.7, fract(steps))) / bands, painted);
	vec3 paint = mix(smoulder, body, smoothstep(0.08, 0.5, total));
	paint = mix(paint, heart, smoothstep(0.45, 0.85, total)) * mix(1.0, 1.35, smoothstep(0.75, 1.0, total));
	float shape = smoothstep(0.03, 0.6, weight) * min(weight * 1.3, 1.0);
	ALBEDO = paint * shape + dark;
	ALPHA = max(shape, 1.0 - left);
#ifdef SPIRIT
	ALBEDO += halo_seen(ray, open_to) * (1.0 - ALPHA);
#endif
#ifdef RING
	ALBEDO *= brighter;
#endif
}

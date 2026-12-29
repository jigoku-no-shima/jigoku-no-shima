shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_disabled;

#include "res://assets/rice/sky_mirror.gdshaderinc"
#include "res://assets/rice/water_bed.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.1, 0.16, 0.13);
uniform vec3 shallow : source_color = vec3(0.24, 0.31, 0.25);
uniform vec3 body : source_color = vec3(0.3, 0.45, 0.43);
uniform vec3 foam : source_color = vec3(0.8, 0.87, 0.84);
uniform float mirror : hint_range(0.0, 1.0) = 0.7;
uniform float pace = 0.8;
instance uniform float front = 100000.0;
instance uniform float lip = 1.52;
instance uniform float pool = 1.55;
instance uniform float begin = 0.76;
instance uniform float ease = 0.16;
instance uniform float fall_at = 2.0577;
instance uniform float gloom : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;
varying vec2 spot;

void vertex() {
	float beat = UV2.y - TIME * pace;
	float falling = smoothstep(lip, lip + 0.2, UV.x) * smoothstep(fall_at + 0.05, fall_at - 0.1, UV.x);
	float churn = smoothstep(0.22, 0.0, abs(UV.x - fall_at - 0.04) * 1.55 / pool);
	float sill = 1.0 - smoothstep(lip - 0.1, lip + 0.1, UV.x);
	float wave = sin(beat * 13.0 + UV.y * 7.0) * 0.6 + sin(beat * 21.0 - UV.y * 16.0) * 0.4;
	VERTEX += NORMAL * falling * 0.01 * wave;
	VERTEX.y += (sill * 0.004 + churn * 0.013 * pool + 0.003) * wave;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = VERTEX.xz;
}

void fragment() {
	float run = UV.x;
	if (run > front) {
		discard;
	}
	float side = UV2.x;
	float beat = UV2.y - TIME * pace;
	float over = water_over(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, world.y);
	float grit = texture(sea_noise, world.xz * 3.1 + vec2(-TIME * 0.17, TIME * 0.05)).g;
	float bend = texture(sea_noise, vec2(UV.y * 0.6, beat * 0.21)).b - 0.5;
	float across = UV.y + bend * 0.12;
	float wide = texture(sea_noise, vec2(across * 0.62, beat * 0.3)).g;
	float thin = texture(sea_noise, vec2(across * 1.7 + 0.37, beat * 0.66)).g;
	float after = (run - fall_at) * (run > fall_at ? 1.55 / pool : 1.0);
	float slow = smoothstep(0.02, 0.5, after);
	vec2 drift = spot + vec2(bend, wide - 0.5) * 0.12 - vec2(0.0, TIME * 0.17);
	wide = mix(wide, texture(sea_noise, drift * vec2(0.55, 0.45)).g, slow);
	thin = mix(thin, texture(sea_noise, drift * vec2(1.5, 1.25) + 0.21).g, slow);
	float fine = mix(0.45, 0.22, smoothstep(0.15, 0.7, after));
	float flow = wide * (1.0 - fine) + thin * fine;
	float faded = smoothstep(0.25, 1.15, after);

	float falling = smoothstep(lip - 0.04, lip + 0.16, run) * smoothstep(0.02, -0.06, after);
	float in_pool = smoothstep(-0.06, 0.02, after);
	float fallen = clamp((run - lip) / (fall_at - lip), 0.0, 1.0);

	float level = mix(0.78, 0.62, smoothstep(0.85, lip, run));
	level = mix(level, 0.39, smoothstep(0.35, 1.0, fallen));
	level += smoothstep(0.0, 0.45, after) * 0.17 + smoothstep(0.3, 1.55, after) * 0.26;
	float white = smoothstep(level - 0.08 * faded, level + mix(0.06, 0.1, in_pool) + 0.12 * faded, flow) * (1.0 - 0.72 * faded);
	float shade = smoothstep(level - 0.24, level + 0.03, flow);

	float touch = over + (grit - 0.5) * 0.05 + (thin - 0.5) * 0.03;
	float rim = in_pool * max(smoothstep(0.6, 0.85, side), smoothstep(0.5, 1.0, after));
	float lap = smoothstep(0.9, 1.4, pool) * (1.0 - rim) * smoothstep(0.04, 0.018, touch) * smoothstep(-0.012, 0.004, over) * (1.0 - falling);
	white = max(white, lap * smoothstep(0.34, 0.5, grit * 0.5 + thin * 0.5) * 0.9);

	float depth = clamp(over, 0.0, 1.0);
	vec3 still = mix(shallow, deep, smoothstep(0.02, 0.2, depth)) * (0.8 + 0.5 * smoothstep(0.35, 0.65, flow));
	vec3 moving = body * mix(0.62, 1.15, shade);
	float drop = smoothstep(lip - 0.35, lip + 0.12, run);
	vec3 color = mix(still, moving, drop);
	color = mix(color, foam * mix(0.84, 1.0, smoothstep(level + 0.05, level + 0.2, flow)), white);

	float clear = mix(0.34, 0.82, smoothstep(0.0, 0.2, depth)) * smoothstep(-0.006, 0.012, over);
	float sheet = mix(0.6, 0.86, smoothstep(0.1, 0.8, fallen)) + 0.1 * shade;
	float veil = (0.62 * smoothstep(0.35, 0.0, after) + 0.3 * shade * smoothstep(1.55, 0.2, after)) * smoothstep(0.0, 0.04, over);
	float shown = mix(mix(clear, sheet, falling), veil, in_pool);
	shown = max(shown, white * 0.96 * mix(smoothstep(-0.006, 0.01, over), 1.0, falling));
	float frayed = side + (thin - 0.5) * 0.5;
	shown *= mix(1.0, smoothstep(1.0, 0.88, frayed), falling);
	shown *= mix(1.0, smoothstep(1.0, 0.62, frayed), in_pool);
	shown *= smoothstep(begin, begin + ease, run + (grit - 0.5) * 0.06) * smoothstep(1.55, 0.85, after + (thin - 0.5) * 0.3);

	vec3 up = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	up = normalize(up + vec3((wide - 0.5) * 0.45, 0.0, (thin - 0.5) * 0.45));
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-view, up);
	back.y = abs(back.y);
	float grazing = 1.0 - clamp(dot(view, up), 0.0, 1.0);
	float shine = mirror * (0.05 + 0.95 * pow(grazing, 3.5)) * (1.0 - white) * mix(1.0, 0.18, max(falling * smoothstep(0.3, 0.8, side), in_pool)) * mix(1.0, 0.6, falling);
	ALPHA = clamp(shown, 0.0, 1.0);
	float lit = 1.0 - gloom * smoothstep(lip + 0.2, 0.1, run);
	ALBEDO = color * (1.0 - shine) * lit;
	EMISSION = mirrored(back) * shine * lit * lit;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
}

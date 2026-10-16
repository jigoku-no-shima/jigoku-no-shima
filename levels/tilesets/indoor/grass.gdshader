shader_type spatial;
render_mode unshaded;

uniform vec4 grass_color : source_color = vec4(0.55, 0.45, 0.23, 1.0);
uniform vec4 dark_grass : source_color = vec4(0.32, 0.27, 0.13, 1.0);
uniform vec4 dead_grass : source_color = vec4(0.72, 0.62, 0.30, 1.0);

uniform float scale = 6.0;
uniform float strength = 0.65;

void fragment() {
    vec2 p = UV * scale;

    // Uneven terrain pattern
    float pattern =
        sin(p.x) *
        sin(p.y * 1.3) *
        sin((p.x + p.y) * 0.55);

    pattern = pattern * 0.5 + 0.5;

    // Large patches of dry grass
    float patches =
        sin(p.x * 0.7 + sin(p.y * 0.8)) *
        cos(p.y * 0.9 + sin(p.x * 0.6));

    patches = smoothstep(0.1, 0.5, patches);

    // Brown earthy base
    vec3 color = mix(
        grass_color.rgb,
        dark_grass.rgb,
        pattern * strength
    );

    // Yellow dead grass patches
    color = mix(
        color,
        dead_grass.rgb,
        patches * 0.65
    );

    ALBEDO = color;
    ROUGHNESS = 0.95;
}
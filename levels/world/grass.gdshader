shader_type spatial;

uniform vec4 grass_color : source_color = vec4(0.22, 0.55, 0.08, 1.0);
uniform vec4 dark_grass : source_color = vec4(0.12, 0.35, 0.05, 1.0);
uniform float scale = 18.0;
uniform float strength = 0.18;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_pos.xz * scale;

    float pattern =
        sin(p.x) *
        sin(p.y * 1.3) *
        sin((p.x + p.y) * 0.55);

    pattern = pattern * 0.5 + 0.5;

    vec3 color = mix(
        grass_color.rgb,
        dark_grass.rgb,
        pattern * strength
    );

    ALBEDO = color;
    ROUGHNESS = 0.85;
}

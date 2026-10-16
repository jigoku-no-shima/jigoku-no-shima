shader_type spatial;

uniform vec4 dirt_color : source_color = vec4(0.43, 0.35, 0.19, 1.0);
uniform vec4 dry_grass : source_color = vec4(0.63, 0.56, 0.28, 1.0);
uniform vec4 dead_grass : source_color = vec4(0.75, 0.67, 0.39, 1.0);
uniform vec4 dark_dirt : source_color = vec4(0.29, 0.24, 0.14, 1.0);

uniform float scale = 8.0;
uniform float strength = 0.65;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);

    f = f * f * (3.0 - 2.0 * f);

    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));

    return mix(
        mix(a, b, f.x),
        mix(c, d, f.x),
        f.y
    );
}

void fragment() {
    vec2 p = UV * scale;

    // Natural uneven soil
    float soil = noise(p * 0.45);

    // Dry grass patches
    float patches = noise(p * 1.2 + vec2(5.3, 2.7));

    // Small ground details
    float detail = noise(p * 3.0);

    vec3 color = mix(
        dirt_color.rgb,
        dry_grass.rgb,
        smoothstep(0.3, 0.7, soil)
    );

    // Yellow dried grass
    float grass_amount = smoothstep(0.55, 0.8, patches);

    color = mix(
        color,
        dead_grass.rgb,
        grass_amount * strength
    );

    // Small dark dirt spots
    float dark_spots = smoothstep(0.65, 0.85, detail);

    color = mix(
        color,
        dark_dirt.rgb,
        dark_spots * 0.35
    );

    ALBEDO = color;
    ROUGHNESS = 1.0;
}


//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}

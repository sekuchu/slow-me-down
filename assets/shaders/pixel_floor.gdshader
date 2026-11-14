shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 base_color : source_color = vec3(0.02, 0.04, 0.10);
uniform vec3 line_color : source_color = vec3(0.10, 0.55, 0.72);
uniform vec3 accent_color : source_color = vec3(1.0, 0.12, 0.45);
uniform float spacing = 5.0;
uniform float emission_strength = 1.2;

varying vec3 world_pos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / spacing;
	vec2 cell = floor(p);
	vec2 f = fract(p);

	// Hard 1-pixel-at-world-scale grid. No smooth antialiasing: the screen
	// pixelation pass turns remaining edges into chunky blocks.
	float gx = step(f.x, 0.008) + step(0.992, f.x);
	float gy = step(f.y, 0.008) + step(0.992, f.y);

	// Only the longitudinal (constant-X) grid gets a bright neon line. Bright
	// transverse lines alias into screen-wide bands when the 4-pixel screen
	// sampler lands on them, so those are rendered as a subtle dark seam.
	float major_x = step(0.975, fract(cell.x / 8.0));

	vec3 col = base_color;
	float checker = mod(floor(cell.x / 2.0) + floor(cell.y / 2.0), 2.0);
	col *= 0.88 + checker * 0.12;
	col += vec3(0.008, 0.012, 0.028) * mod(cell.x + cell.y, 2.0);
	col = mix(col, line_color, clamp(gx, 0.0, 1.0) * 0.42);
	col = mix(col, accent_color, clamp(gx, 0.0, 1.0) * major_x * 0.30);
	col = mix(col, base_color * 0.55, clamp(gy, 0.0, 1.0) * 0.55);

	// Sparse 8-bit circuit blocks.
	float block = step(0.988, hash2(cell + vec2(5.0, 13.0)));
	vec2 block_f = abs(f - 0.5);
	block *= step(max(block_f.x, block_f.y), 0.16);
	col = mix(col, accent_color, block * 0.9);

	ALBEDO = col * emission_strength;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
}

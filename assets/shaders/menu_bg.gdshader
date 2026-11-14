shader_type canvas_item;
render_mode unshaded;

uniform vec3 base_color : source_color = vec3(0.012, 0.020, 0.055);
uniform vec3 line_color : source_color = vec3(0.17, 0.80, 1.0);
uniform vec3 accent_color : source_color = vec3(1.0, 0.12, 0.46);
uniform vec2 virtual_resolution = vec2(400.0, 225.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// Everything is computed on a 400x225 virtual grid so the menu reads like a
	// pixel-art title screen rather than a smooth gradient.
	vec2 uv = floor(UV * virtual_resolution) / virtual_resolution;
	vec2 px = floor(UV * virtual_resolution);
	vec3 col = base_color;

	// Sparse starfield in the upper half.
	vec2 star_cell = floor(uv * vec2(180.0, 80.0));
	float star = step(0.984, hash(star_cell + 11.0));
	star *= step(0.34, 1.0 - uv.y);
	vec3 star_tint = accent_color;
	if (hash(star_cell) > 0.75) {
		star_tint = vec3(0.65, 0.88, 1.0);
	}
	col += star_tint * star * 0.75;

	// Flat horizontal data bands.
	float band_y = floor(uv.y * 36.0);
	float band = step(0.92, hash(vec2(band_y, 3.7)));
	col += line_color * band * 0.025;

	// Pixel motherboard grid recedes below the horizon.
	float horizon = 0.52;
	if (uv.y > horizon) {
		float depth = (uv.y - horizon) / (1.0 - horizon);
		float perspective = 0.08 + depth * 0.9;
		float vertical = step(0.94, fract((uv.x - 0.5) / perspective * 0.5 + 0.5));
		float horizontal = step(0.95, fract(1.0 / (depth + 0.02) * 0.06));
		col = mix(col, line_color, (vertical + horizontal) * 0.15);
		col += line_color * vertical * 0.08;
	}

	// Chunky moving data packets.
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float lane = 0.16 + fi * 0.13;
		float x = fract(TIME * (0.055 + fi * 0.011) + hash(vec2(fi, 8.0)));
		vec2 packet = floor(uv * virtual_resolution);
		vec2 start = vec2(floor(x * virtual_resolution.x), floor(lane * virtual_resolution.y));
		vec2 d = packet - start;
		float w = 18.0 + fi * 3.0;
		float block = step(0.0, d.x) * step(d.x, w) * step(-2.0, d.y) * step(d.y, 2.0);
		vec3 packet_color = line_color;
		if (i == 2) {
			packet_color = accent_color;
		}
		col += packet_color * block * 0.55;
	}

	// Giant blocky circuit glyph on the right.
	vec2 q = uv - vec2(0.74, 0.46);
	vec2 g = abs(q);
	float glyph = step(g.x, 0.115) * step(g.y, 0.055);
	glyph += step(g.x, 0.022) * step(g.y, 0.18);
	glyph *= step(0.015, abs(g.x - 0.075));
	col += line_color * clamp(glyph, 0.0, 1.0) * 0.08;

	// Hard vignette and a single-pixel scanline.
	float edge = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
	col *= 1.0 - step(0.39, edge) * 0.35;
	col *= 0.94 + 0.06 * step(0.5, fract(px.y * 0.5));

	COLOR = vec4(floor(col * 12.0) / 12.0, 1.0);
}

shader_type sky;

uniform vec3 top_color : source_color = vec3(0.015, 0.025, 0.08);
uniform vec3 horizon_color : source_color = vec3(0.10, 0.18, 0.34);
uniform vec3 star_color : source_color = vec3(0.85, 0.96, 1.0);
uniform vec3 moon_color : source_color = vec3(1.0, 0.83, 0.55);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
	// Flat colour bands, not a smooth gradient.
	float band = floor(h * 7.0) / 7.0;
	vec3 col = mix(horizon_color, top_color, band);
	col = floor(col * 8.0) / 8.0;

	// Blocky starfield using spherical cells.
	float az = atan(dir.z, dir.x) / 6.2831853 + 0.5;
	float el = asin(clamp(dir.y, -1.0, 1.0)) / 3.1415926 + 0.5;
	vec2 cell = floor(vec2(az, el) * vec2(220.0, 110.0));
	float star = step(0.975, hash(cell));
	float twinkle = 0.6 + 0.4 * step(0.5, fract(TIME * 0.35 + hash(cell + 4.2)));
	col += star_color * star * twinkle * smoothstep(0.48, 0.55, el);

	// Chunky pixel star clusters; no moon slab dominating the arena.
	vec2 cluster = floor(vec2(az, el) * vec2(55.0, 22.0));
	float cluster_star = step(0.93, hash(cluster + 17.0));
	col += star_color * cluster_star * smoothstep(0.55, 0.60, el) * 0.35;

	COLOR = col;
}

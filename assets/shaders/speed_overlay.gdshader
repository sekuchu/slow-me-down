shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 screen_size = vec2(1600.0, 900.0);
uniform float pixel_size : hint_range(1.0, 12.0) = 1.0;
uniform float color_levels : hint_range(2.0, 16.0) = 8.0;
uniform float intensity : hint_range(0.0, 1.5) = 0.0;
uniform float aberration : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.5) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float streaks : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float damage_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float one_hit_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.17, 0.91, 1.0, 1.0);
uniform float scanlines : hint_range(0.0, 0.5) = 0.07;

float hash(float n) {
	return fract(sin(n) * 43758.5453123);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer4(vec2 p) {
	vec2 f = floor(mod(p, 4.0));
	float i = f.y * 4.0 + f.x;
	if (i < 0.5) return 0.0 / 16.0;
	if (i < 1.5) return 8.0 / 16.0;
	if (i < 2.5) return 2.0 / 16.0;
	if (i < 3.5) return 10.0 / 16.0;
	if (i < 4.5) return 12.0 / 16.0;
	if (i < 5.5) return 4.0 / 16.0;
	if (i < 6.5) return 14.0 / 16.0;
	if (i < 7.5) return 6.0 / 16.0;
	if (i < 8.5) return 3.0 / 16.0;
	if (i < 9.5) return 11.0 / 16.0;
	if (i < 10.5) return 1.0 / 16.0;
	if (i < 11.5) return 9.0 / 16.0;
	if (i < 12.5) return 15.0 / 16.0;
	if (i < 13.5) return 7.0 / 16.0;
	if (i < 14.5) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

vec2 pixel_uv(vec2 uv) {
	vec2 safe_size = max(screen_size, vec2(1.0));
	vec2 blocks = safe_size / max(pixel_size, 1.0);
	return (floor(uv * blocks) + 0.5) / blocks;
}

vec3 retro_quantize(vec3 c, vec2 block_pixel) {
	c = clamp(c, 0.0, 1.0);
	float levels = max(color_levels, 2.0);
	c = floor(c * levels + 0.5) / levels;
	return clamp(c, 0.0, 1.0);
}

void fragment() {
	vec2 uv = pixel_uv(SCREEN_UV);
	vec2 block_pixel = floor(SCREEN_UV * max(screen_size, vec2(1.0)) / max(pixel_size, 1.0));
	vec2 centered = uv - 0.5;
	float radius = length(centered);
	vec2 radial = radius > 0.0001 ? centered / radius : vec2(0.0);

	// Low-resolution tearing. The effect reads as a broken 8-bit frame.
	float band = floor(uv.y * 48.0 + floor(TIME * 13.0));
	float tear = step(0.96, hash(band * 0.37 + floor(TIME * 4.0)));
	vec2 glitch_uv = uv;
	glitch_uv.x += tear * (hash(band + floor(TIME * 9.0)) - 0.5) * 0.030 * glitch;
	glitch_uv.x += sin(uv.y * 240.0 + TIME * 24.0) * 0.0012 * glitch;

	// Radial blur on the low-res blocks: six taps.
	vec3 accum = vec3(0.0);
	float blur_amt = intensity * 0.020;
	for (int i = 0; i < 6; i++) {
		float t = float(i) / 5.0;
		accum += texture(screen_texture, pixel_uv(glitch_uv - radial * blur_amt * t)).rgb;
	}
	vec3 col = accum / 6.0;

	// Pixel-level chroma split. Small enough to preserve hazard read.
	vec2 ca = radial * (0.0004 + aberration * 0.0024) * (0.3 + radius);
	col.r = texture(screen_texture, pixel_uv(glitch_uv + ca)).r;
	col.b = texture(screen_texture, pixel_uv(glitch_uv - ca)).b;

	// Chunky radial streaks.
	float angle = atan(centered.y, centered.x);
	float streak_noise = hash2(vec2(floor(angle * 38.0), floor(TIME * 12.0)));
	float streak_band = smoothstep(0.82, 1.0, streak_noise) * smoothstep(0.20, 0.76, radius);
	col += vec3(0.95, 0.76, 0.34) * streak_band * streaks * 0.55;

	// Tunnel vision.
	float vig = smoothstep(0.12, 0.86, radius);
	col *= 1.0 - vig * vignette * 0.95;

	// 8-bit red edge warnings.
	float edge = smoothstep(0.24, 0.62, radius);
	col = mix(col, vec3(1.0, 0.04, 0.12), edge * one_hit_pulse * 0.34);
	col = mix(col, vec3(0.58, 0.0, 0.03), smoothstep(0.15, 0.78, radius) * damage_pulse * 0.75);
	col = mix(col, flash_color.rgb, clamp(flash, 0.0, 0.85));

	// Hard pixel grid and scanlines are intentionally omitted: the block
	// sampling already supplies the pixel-art silhouette without halftone dots.
	col = retro_quantize(col, block_pixel);
	COLOR = vec4(col, 1.0);
}

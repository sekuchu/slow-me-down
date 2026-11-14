shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.016, 0.030, 0.044);
uniform vec3 line_color : source_color = vec3(0.08, 0.72, 0.92);
uniform vec3 accent_color : source_color = vec3(1.0, 0.10, 0.45);
uniform float spacing = 2.5;
uniform float line_width = 0.013;
uniform float emission_strength = 1.35;
uniform float accent_frequency = 9.0;
uniform float scroll_speed = 0.0;
uniform float rough = 0.44;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / spacing;
	p.y += TIME * scroll_speed;
	vec2 g = abs(fract(p) - 0.5);
	float line = min(g.x, g.y);
	float aa = fwidth(line) * 1.5;
	float grid = 1.0 - smoothstep(line_width - aa, line_width + aa, line);

	vec2 gid = floor(p);
	float major_x = step(0.96, fract(gid.x / accent_frequency));
	float major_y = step(0.96, fract(gid.y / accent_frequency));
	float accent_mask = max(major_x, major_y);

	vec3 base = base_color + vec3(0.003, 0.006, 0.009) * sin(world_pos.x * 0.12 + world_pos.z * 0.09);
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = 0.34;

	vec3 glow = mix(line_color, accent_color, accent_mask);
	EMISSION = glow * grid * emission_strength;
	// A faint pulse travels down the grid.
	float pulse = smoothstep(0.955, 1.0, sin(world_pos.z * 0.035 - TIME * 2.0) * 0.5 + 0.5);
	EMISSION += glow * grid * pulse * 0.45;
}

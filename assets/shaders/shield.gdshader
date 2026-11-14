shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 shield_color : source_color = vec4(0.15, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.6;
uniform float hex_scale = 9.0;

float hex_dist(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	vec2 r = abs(fract(p) - 0.5);
	return max(r.x * 0.866 + r.y * 0.5, r.y);
}

void fragment() {
	vec2 uv = UV * vec2(2.0, 1.2);
	float hex = smoothstep(0.39, 0.50, hex_dist(uv * hex_scale));
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float pulse = 0.72 + 0.28 * sin(TIME * 18.0);
	ALBEDO = shield_color.rgb * intensity * pulse;
	ALPHA = clamp(hex * 0.48 + edge * 0.85, 0.0, 0.92) * shield_color.a;
}

shader_type spatial;
render_mode unshaded, depth_draw_never;

void fragment() {
	vec2 edge = abs(UV - 0.5) * vec2(1.48, 0.58) - vec2(0.5, 0.05);
	ALBEDO = vec3(0.22, 0.10, 0.04);
	ALPHA = 0.48 * pow(max(0.0, 1.0 - length(max(edge, vec2(0.0))) / 0.24), 2.0);
}

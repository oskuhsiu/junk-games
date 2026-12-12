shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform int level;

void fragment() {
	vec2 edge = abs(UV - 0.5) * vec2(1.48, 0.58) - vec2(0.5, 0.05);
	ALBEDO = vec3(0.22, 0.10, 0.04);
	float distance_to_wall = length(max(edge, vec2(0.0)));
	float falloff = max(0.0, 1.0 - distance_to_wall / 0.24);
	ALPHA = level == 0 ? max(0.0, 0.22 - distance_to_wall * 2.0) : 0.48 * falloff * falloff;
}

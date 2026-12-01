shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform float strength : hint_range(0.0, 1.0) = 0.73;
uniform float softness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 footprint = (UV - 0.5) * 2.0;
	float radius = length(footprint);
	ALBEDO = vec3(0.023, 0.032, 0.042);
	ALPHA = strength * (1.0 - smoothstep(mix(0.54, 0.12, softness), 1.0, radius));
}

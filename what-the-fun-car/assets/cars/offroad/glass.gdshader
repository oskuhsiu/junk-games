shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform sampler2D finish_factor : filter_linear_mipmap, repeat_disable;
uniform sampler2D finish_residual : filter_linear_mipmap, repeat_disable;

void fragment() {
	vec4 factor = texture(finish_factor, UV);
	vec4 residual = texture(finish_residual, UV);
	float grazing = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = residual.rgb;
	ALPHA = clamp(residual.a + factor.g * 0.28 * grazing * grazing, 0.0, 0.95);
	METALLIC = factor.a;
	ROUGHNESS = factor.r;
}

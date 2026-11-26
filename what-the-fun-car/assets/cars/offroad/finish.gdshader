shader_type spatial;
render_mode cull_disabled;

uniform sampler2D finish_factor : filter_linear_mipmap, repeat_disable;
uniform sampler2D finish_residual : filter_linear_mipmap, repeat_disable;
uniform vec4 paint_color : source_color = vec4(0.31, 0.376, 0.314, 1.0);

void fragment() {
	vec4 factor = texture(finish_factor, UV);
	vec4 residual = texture(finish_residual, UV);
	ALBEDO = clamp(paint_color.rgb * factor.rgb * 2.0 + residual.rgb, vec3(0.0), vec3(1.0));
	METALLIC = factor.a;
	ROUGHNESS = residual.a;
}

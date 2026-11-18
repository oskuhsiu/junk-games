shader_type spatial;
render_mode cull_disabled;

uniform sampler2D colormap : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 paint_color : source_color = vec4(1.0, 0.75, 0.25, 1.0);

void fragment() {
	vec3 palette = texture(colormap, UV).rgb;
	float paint_mask = step(0.44, UV.x) * step(UV.x, 0.5);
	float shade = clamp(palette.g / 0.6, 0.45, 1.15);
	ALBEDO = mix(palette, paint_color.rgb * shade, paint_mask);
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
}

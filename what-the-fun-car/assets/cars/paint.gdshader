shader_type spatial;
render_mode cull_disabled;

uniform sampler2D colormap : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 paint_color : source_color = vec4(1.0, 0.75, 0.25, 1.0);
uniform vec3 glass_tint : source_color = vec3(0.15, 0.27, 0.33);
uniform vec3 metal_tint : source_color = vec3(0.55, 0.60, 0.62);
uniform bool wrecked = false;
varying vec3 body_position;

void vertex() {
	body_position = wrecked ? vec3(VERTEX.x, UV2) : VERTEX;
}

void fragment() {
	if (body_position.y > 0.903) {
		discard;
	}
	vec3 palette = texture(colormap, UV).rgb;
	float paint_mask = step(0.44, UV.x) * step(UV.x, 0.5);
	float metal_mask = step(0.57, UV.x) * step(UV.x, 0.62);
	float glass_mask = step(0.695, UV.x) * step(UV.x, 0.74) * step(0.39, body_position.y) * step(-0.255, body_position.z);
	float paint_shade = clamp(palette.g / 0.77, 0.44, 0.90);
	float trim_shade = mix(0.69, 1.0, clamp(palette.g, 0.0, 1.0));
	float glass_shade = mix(0.75, 1.11, smoothstep(0.41, 0.84, body_position.y));
	vec3 finish = mix(palette, paint_color.rgb * paint_shade, paint_mask);
	finish = mix(finish, metal_tint * trim_shade, metal_mask);
	ALBEDO = mix(finish, glass_tint * glass_shade, glass_mask);
	ROUGHNESS = mix(0.82, 0.46, glass_mask);
	SPECULAR = mix(0.2, 0.38, glass_mask);
}

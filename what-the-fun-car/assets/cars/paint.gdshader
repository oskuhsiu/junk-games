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
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	float sky_facing = smoothstep(0.35, 0.88, body_position.y);
	vec3 clearcoat_sheen = mix(paint_color.rgb, vec3(1.0, 0.97, 0.90), 0.55) * (fresnel * 0.22 + sky_facing * 0.06);
	vec3 painted = paint_color.rgb * paint_shade + clearcoat_sheen;
	vec3 metal_finish = metal_tint * trim_shade + vec3(0.14, 0.16, 0.18) * fresnel;
	vec3 glass_sky = mix(glass_tint * glass_shade, vec3(0.56, 0.77, 0.86), fresnel * 0.36 + smoothstep(0.50, 0.85, body_position.y) * 0.18);
	vec3 finish = mix(palette, painted, paint_mask);
	finish = mix(finish, metal_finish, metal_mask);
	ALBEDO = mix(finish, glass_sky, glass_mask);
	METALLIC = metal_mask * 0.42;
	float base_roughness = mix(0.82, 0.34, paint_mask);
	base_roughness = mix(base_roughness, 0.28, metal_mask);
	ROUGHNESS = mix(base_roughness, 0.18, glass_mask);
	float base_specular = mix(0.20, 0.62, paint_mask);
	base_specular = mix(base_specular, 0.72, metal_mask);
	SPECULAR = mix(base_specular, 0.78, glass_mask);
}

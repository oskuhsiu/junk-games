shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.x;
	EMISSION = COLOR.rgb * UV.y;
}

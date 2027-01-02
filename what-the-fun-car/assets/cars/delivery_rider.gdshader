shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform mat4 joints[15];

void vertex() {
	int idx = int(round(CUSTOM0.x));
	mat4 m = joints[idx];
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV.x;
	EMISSION = COLOR.rgb * UV.y;
}

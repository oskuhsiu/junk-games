shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

float hash_cell(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.17, 0.31, 0.71)) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 w = fract(p);
	w = w * w * (3.0 - 2.0 * w);
	vec4 a = vec4(hash_cell(cell), hash_cell(cell + vec3(1, 0, 0)), hash_cell(cell + vec3(0, 1, 0)), hash_cell(cell + vec3(1, 1, 0)));
	vec4 b = vec4(hash_cell(cell + vec3(0, 0, 1)), hash_cell(cell + vec3(1, 0, 1)), hash_cell(cell + vec3(0, 1, 1)), hash_cell(cell + vec3(1, 1, 1)));
	vec4 t = mix(a, b, w.z);
	return mix(mix(t.x, t.y, w.x), mix(t.z, t.w, w.x), w.y);
}

void fragment() {
	vec3 fibers = vec3(sin(UV.x * 6.2831853) * 8.1, UV.y * 2.7, cos(UV.x * 6.2831853) * 8.1);
	float seam = grain(fibers);
	float flake = grain(fibers * vec3(2.1, 4.3, 2.1));
	float split = smoothstep(0.17, 0.52, seam * 0.81 + flake * 0.19);
	vec3 hue = mix(vec3(0.48, 0.38, 0.36), vec3(1.21, 1.09, 0.91), split);
	ALBEDO = COLOR.rgb * hue * (0.83 + flake * 0.28);
	ROUGHNESS = 0.95;
	SPECULAR = 0.19;
}

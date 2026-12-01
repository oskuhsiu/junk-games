shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform float wind_strength = 0.065;

varying vec3 world_point;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.29, 0.57)) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 w = fract(p);
	w = w * w * (3.0 - 2.0 * w);
	vec4 a = vec4(hash(cell), hash(cell + vec3(1, 0, 0)), hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)));
	vec4 b = vec4(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)));
	vec4 t = mix(a, b, w.z);
	return mix(mix(t.x, t.y, w.x), mix(t.z, t.w, w.x), w.y);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 2.65 + dot(world_point.xz, vec2(0.081, 0.043)));
	float flutter = sin(TIME * 8.5 + world_point.y * 5.4 + world_point.x * 0.45);
	VERTEX.xz += vec2(0.82, 0.57) * (gust + 0.15 * flutter) * UV.y * wind_strength;
}

void fragment() {
	float pads = grain(world_point * vec3(3.6, 6.0, 3.8));
	vec3 needles_uv = world_point * vec3(19.0, 27.0, 19.0);
	float detail = 1.0 - smoothstep(0.65, 1.8, length(fwidth(needles_uv)));
	float needles = (grain(needles_uv) - 0.5) * detail;
	vec3 lit_tips = vec3(0.13, 0.115, 0.026) * smoothstep(0.64, 0.98, pads) * UV.y;
	ALBEDO = COLOR.rgb * (0.74 + pads * 0.48 + needles * 0.39) + lit_tips;
	AO = mix(0.61, 1.0, smoothstep(0.35, 0.98, UV.y));
	AO_LIGHT_AFFECT = 0.24;
	ROUGHNESS = 0.98;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

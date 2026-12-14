shader_type sky;
render_mode use_debanding;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float billow(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), t.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), t.x), t.y);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	float light = max(0.0, dot(EYEDIR, vec3(0.6698, 0.6018, 0.4350)));
	vec3 blue = mix(vec3(1.0, 0.833, 0.665), vec3(0.21, 0.467, 0.775), 1.0 - exp(-altitude * 5.8));
	blue += vec3(0.27, 0.19, 0.12) * pow(light, 6.0);
	vec2 p = EYEDIR.xz / (altitude + 0.08) * vec2(0.85, 1.75);
	float cloud = billow(p) * 0.5 + billow(p * 2.4) * 0.27 + billow(p * 5.5) * 0.15 + billow(p * 14.3) * 0.08;
	float cover = smoothstep(0.48, 0.70, cloud) * smoothstep(0.04, 0.2, altitude);
	vec3 white = mix(vec3(1.0, 0.965, 0.915), vec3(0.795, 0.822, 0.89), smoothstep(0.64, 0.95, cloud));
	COLOR = mix(blue, white, cover) + vec3(0.59, 0.47, 0.28) * pow(light, 85.0);
}

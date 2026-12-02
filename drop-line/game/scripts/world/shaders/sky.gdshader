shader_type sky;

uniform vec3 sun_direction = vec3(0.44, 0.83, 0.38);
uniform vec4 horizon_color : source_color = vec4(0.43, 0.72, 0.93, 1.0);
uniform vec4 zenith_color : source_color = vec4(0.045, 0.255, 0.70, 1.0);
uniform vec4 vapor_color : source_color = vec4(0.93, 0.952, 0.96, 1.0);

float hash_cell(vec2 cell) {
	vec3 bits = fract(vec3(cell.xyx) * vec3(0.1031, 0.11369, 0.13787));
	bits += dot(bits, bits.yzx + 19.19);
	return fract((bits.x + bits.y) * bits.z);
}

float sky_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}

void sky() {
	vec3 direction = EYEDIR;
	float elevation = max(direction.y, 0.0);
	float blue_depth = 1.0 - exp(-elevation * 5.6);
	vec3 tone = mix(horizon_color.rgb, zenith_color.rgb, blue_depth);
	float sun_glance = max(0.0, dot(direction, sun_direction));
	tone += vapor_color.rgb * (0.08 * pow(sun_glance, 12.0) + 0.16 * pow(sun_glance, 128.0));
	if (!AT_CUBEMAP_PASS) {
		vec2 plane = direction.xz * vec2(1.65, 3.34) / (max(direction.y, 0.0) + 0.15);
		float billows = 0.55 * sky_noise(plane + vec2(18.2, 74.3));
		billows += 0.27 * sky_noise(plane * 2.17 + 4.9);
		billows += 0.13 * sky_noise(plane * 4.81 - 10.1);
		billows += 0.05 * sky_noise(plane * 9.53);
		float field = smoothstep(0.60, 0.79, billows);
		float layer = smoothstep(-0.001, 0.046, direction.y) * (1.0 - smoothstep(0.15, 0.34, elevation));
		tone = mix(tone, vapor_color.rgb, 0.72 * field * layer);
	}
	float sun_disc = smoothstep(0.99972, 0.99989, sun_glance);
	COLOR = tone + vec3(1.0, 0.95, 0.82) * (0.95 * sun_disc);
}

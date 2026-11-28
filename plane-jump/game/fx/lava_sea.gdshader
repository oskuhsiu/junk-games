shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

varying vec2 world_xz;

vec2 cell_seed(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 world = world_xz * 0.18;
	vec2 ripple = vec2(sin(world.y * 1.44 + TIME * 0.22), cos(world.x * 1.22 - TIME * 0.15));
	ripple += vec2(cos(world.x * 2.11 + world.y * 1.76), sin(world.x * 1.68 - world.y * 2.19)) * 0.37;
	vec2 p = world + ripple * 0.48;
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float first = 8.0;
	float second = 8.0;
	float shade = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 neighbor = vec2(float(x), float(y));
			vec2 seed = cell_seed(cell + neighbor);
			vec2 offset = neighbor + 0.10 + seed * 0.80 - local;
			float distance_squared = dot(offset, offset);
			if (distance_squared < first) {
				second = first;
				first = distance_squared;
				shade = seed.x;
			} else {
				second = min(second, distance_squared);
			}
		}
	}

	float gap = sqrt(second) - sqrt(first);
	float waves = 0.5 + 0.5 * sin(world.x * 2.5 + sin(world.y * 1.92) * 2.0 - TIME * 1.05);
	float seam = 1.0 - smoothstep(0.018, 0.07 + waves * 0.12, gap);
	float corona = 1.0 - smoothstep(0.0, 0.38, gap);
	float grain = sin(p.x * 15.0 + sin(p.y * 15.8)) * cos(p.y * 12.0 + 0.65);
	vec3 crust = mix(vec3(0.037, 0.025, 0.031), vec3(0.20, 0.084, 0.064), shade * 0.87 + grain * 0.12);
	vec3 red = vec3(0.63, 0.088, 0.020);
	vec3 melt = mix(vec3(0.87, 0.16, 0.02), vec3(1.0, 0.64, 0.18), waves);
	vec3 color = mix(crust, red, corona * 0.56);
	color = mix(color, melt, seam);
	float distance = length(VERTEX);
	ALBEDO = mix(color, vec3(0.29, 0.11, 0.094), smoothstep(65.0, 310.0, distance) * 0.92);
	ALPHA = 1.0 - smoothstep(105.0, 355.0, distance);
}

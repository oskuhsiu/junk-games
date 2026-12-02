shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 scrub_shade : source_color = vec4(0.075, 0.265, 0.145, 1.0);
uniform vec4 scrub_sun : source_color = vec4(0.325, 0.555, 0.205, 1.0);
uniform vec4 woodland : source_color = vec4(0.055, 0.275, 0.170, 1.0);
uniform vec4 basalt : source_color = vec4(0.255, 0.263, 0.250, 1.0);
uniform vec4 sandstone : source_color = vec4(0.665, 0.515, 0.357, 1.0);
uniform vec4 ochre : source_color = vec4(0.474, 0.315, 0.183, 1.0);
uniform vec4 dry_soil : source_color = vec4(0.449, 0.370, 0.268, 1.0);
uniform vec4 valley_air : source_color = vec4(0.32, 0.55, 0.64, 1.0);
uniform sampler2D rock_surface : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 terrain_position;
varying vec3 terrain_normal;

float hash_cell(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx) * 0.1031);
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float surface_noise(vec2 p) {
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 i = floor(p);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1.0, 0.0)), f.x),
		mix(hash_cell(i + vec2(0.0, 1.0)), hash_cell(i + vec2(1.0, 1.0)), f.x), f.y);
}

float triplanar_noise(vec3 p, vec3 weights) {
	return dot(vec3(surface_noise(p.yz + 17.1), surface_noise(p.xz + 51.4), surface_noise(p.xy - 38.9)), weights);
}

vec4 stone_patch(vec2 uv, vec2 cell, vec2 dx, vec2 dy) {
	float angle = TAU * hash_cell(cell);
	mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 offset = vec2(hash_cell(cell + 3.25), hash_cell(cell - 15.8));
	return textureGrad(rock_surface, rotation * uv + offset, rotation * dx, rotation * dy);
}

vec4 broken_stone(vec2 uv) {
	vec2 grid = vec2(uv.x + uv.y * 0.57735, uv.y * 1.15470);
	vec2 cell = floor(grid);
	vec2 f = fract(grid);
	float corner = step(1.0, f.x + f.y);
	vec3 weights = vec3(abs(1.0 - f.x - f.y), mix(f, 1.0 - f.yx, corner));
	weights *= weights;
	weights /= dot(weights, vec3(1.0));
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	return stone_patch(uv, cell + corner, dx, dy) * weights.x
		+ stone_patch(uv, cell + vec2(1.0, 0.0), dx, dy) * weights.y
		+ stone_patch(uv, cell + vec2(0.0, 1.0), dx, dy) * weights.z;
}

vec4 stone_at(vec3 p, vec3 weights) {
	return broken_stone(p.zy + vec2(0.13, 0.41)) * weights.x
		+ broken_stone(p.xz - vec2(0.39, 0.21)) * weights.y
		+ broken_stone(p.xy + vec2(0.52, 0.08)) * weights.z;
}

void vertex() {
	terrain_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	terrain_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = terrain_position;
	vec3 n = normalize(terrain_normal);
	vec3 weights = pow(abs(n), vec3(4.0));
	weights /= max(dot(weights, vec3(1.0)), 0.001);
	vec4 surface = COLOR;
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float eye_distance = length(VERTEX);
	float plot = surface_noise(p.xz * 0.013 + 17.2);
	float brush = surface_noise(p.xz * 0.064 - surface.b * 1.7);
	float fault = triplanar_noise(p * 0.037, weights);
	vec3 warped = p + vec3(fault * 7.3, fault * 3.7, -fault * 5.1);
	float blocks = triplanar_noise(warped * 0.21, weights);
	float warm_patch = triplanar_noise(p * 0.083 + vec3(14.1, 8.7, -27.3), weights);
	vec4 slabs = stone_at(warped * 0.071, weights);
	float close_detail = 1.0 - smoothstep(65.0, 175.0, eye_distance);
	vec4 chips = slabs;
	if (eye_distance < 175.0) {
		chips = stone_at(vec3(-p.z, p.y, p.x) * 0.29 + fault * 0.37, weights.zyx);
	}
	float cleft = 1.0 - smoothstep(0.32, 0.47, slabs.a);
	float joints = (1.0 - smoothstep(0.34, 0.48, chips.a)) * close_detail;
	float grain = mix(slabs.a, chips.a, 0.67 * close_detail);
	float dark_patch = smoothstep(0.48, 0.71, fault * 0.72 + blocks * 0.28);
	vec3 rock = mix(sandstone.rgb, ochre.rgb, smoothstep(0.31, 0.67, warm_patch));
	vec3 massif_stone = mix(vec3(0.382, 0.411, 0.351), vec3(0.478, 0.473, 0.408), warm_patch);
	rock = mix(massif_stone, rock, smoothstep(0.18, 0.74, surface.r));
	rock = mix(rock, basalt.rgb, dark_patch * 0.57);
	vec3 minerals = mix(slabs.rgb, chips.rgb, 0.29 * close_detail);
	float brightness = dot(minerals, vec3(0.39, 0.48, 0.13));
	float scanned_value = clamp(brightness / (OUTPUT_IS_SRGB ? 0.30 : 0.081), 0.48, 1.75);
	float stone_contrast = mix(0.82, 0.32, smoothstep(150.0, 650.0, eye_distance));
	rock *= mix(1.0, scanned_value, stone_contrast) * (0.94 + blocks * 0.14 + (grain - 0.52) * 0.49);
	rock *= 1.0 - cleft * 0.26 - joints * 0.14;
	float moss = smoothstep(0.48, 0.76, fault + warm_patch * 0.17) * smoothstep(0.12, 0.86, n.y);
	moss *= smoothstep(0.29, 0.72, blocks * 0.56 + brush * 0.44);
	rock = mix(rock, mix(woodland.rgb, scrub_sun.rgb * 0.79, blocks), moss * 0.88);

	float exposure = clamp(0.14 + brush * 0.60 + plot * 0.34 + (surface.b - 0.5) * 0.31, 0.0, 1.0);
	vec3 grass = mix(scrub_shade.rgb, scrub_sun.rgb, 0.27 + exposure * 0.53);
	float groves = smoothstep(0.42, 0.71, plot * 0.73 + brush * 0.27) * 0.51 + surface.a * 0.38;
	float crown_texture = surface_noise(p.xz * 0.139);
	grass = mix(grass, woodland.rgb * (0.64 + 0.49 * crown_texture), groves);
	grass *= 0.94 + crown_texture * 0.09 + (grain - 0.5) * 0.12;

	float scree = max(surface.r, smoothstep(0.48, 0.88, slope + (blocks - 0.5) * 0.12));
	float shelves = smoothstep(0.52, 0.76, brush * 0.73 + plot * 0.27) * smoothstep(0.22, 0.78, n.y);
	vec3 color = mix(grass, rock, clamp(scree * (1.0 - shelves * (1.0 - surface.r) * 0.49), 0.0, 1.0));
	float shore_sand = (1.0 - smoothstep(1.5, 12.5, p.y)) * smoothstep(0.37, 0.83, n.y);
	float cove = surface_noise(p.xz * 0.019 + vec2(91.4, -27.1));
	float beach = shore_sand * smoothstep(0.40, 0.69, cove);
	vec3 wet_shingle = mix(vec3(0.211, 0.264, 0.245), dry_soil.rgb * 0.75, warm_patch);
	color = mix(color, wet_shingle, shore_sand * (1.0 - beach) * 0.72);
	color = mix(color, sandstone.rgb * (0.99 + grain * 0.14), beach * 0.79);
	color = mix(color, dry_soil.rgb * (0.74 + blocks * 0.28 + grain * 0.3), surface.g);

	float gorge_haze = surface.a * smoothstep(260.0, 1480.0, eye_distance) * 0.09;
	ALBEDO = mix(color, valley_air.rgb, gorge_haze);
	float bay_light = max(dot(n, normalize(vec3(-0.87, 0.29, -0.38))), 0.0) * scree;
	EMISSION = valley_air.rgb * gorge_haze * 0.14 + rock * vec3(0.12, 0.15, 0.16) * bay_light * (1.0 - 0.55 * cleft);
	ROUGHNESS = mix(0.98, 0.83 + blocks * 0.15, scree);
	SPECULAR = 0.14;
	AO = 1.0 - cleft * scree * 0.18 - joints * scree * 0.14;
	AO_LIGHT_AFFECT = 0.57;

}

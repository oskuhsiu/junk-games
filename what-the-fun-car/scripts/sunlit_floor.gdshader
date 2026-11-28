shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec4 oak_light : source_color = vec4(0.79, 0.57, 0.35, 1.0);
uniform vec4 oak_mid : source_color = vec4(0.71, 0.49, 0.28, 1.0);
uniform vec4 oak_warm : source_color = vec4(0.75, 0.53, 0.31, 1.0);
uniform vec4 seam_ink : source_color = vec4(0.42, 0.26, 0.13, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.00, 0.91, 0.72, 1.0);
uniform vec4 desk_tint : source_color = vec4(0.46, 0.34, 0.24, 1.0);
varying vec3 world_point;

float plank_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	world_point = VERTEX;
}

void fragment() {
	vec2 p = world_point.xz;
	float row_width = 4.6;
	float row_id = floor(p.y / row_width);
	float row_v = fract(p.y / row_width);
	float stagger = plank_hash(vec2(row_id, 3.7)) * 34.0;
	float plank_length = 34.0;
	float col_id = floor((p.x + stagger) / plank_length);
	float col_u = fract((p.x + stagger) / plank_length);
	float plank_seed = plank_hash(vec2(col_id, row_id));
	float plank_seed_b = plank_hash(vec2(col_id + 17.3, row_id + 9.1));

	vec3 wood = mix(oak_mid.rgb, oak_light.rgb, plank_seed);
	wood = mix(wood, oak_warm.rgb, plank_seed_b * 0.45);

	float grain_phase = p.y * 5.2 + sin(p.x * 0.14 + plank_seed * 6.2831) * 1.8 + sin(p.x * 0.047 + row_id) * 2.6;
	float grain = 0.5 + 0.5 * sin(grain_phase) * 0.65 + 0.35 * sin(grain_phase * 2.3 + p.x * 0.22);
	wood *= 0.94 + grain * 0.10;

	float aa_y = max(0.008, fwidth(p.y / row_width) * 1.4);
	float aa_x = max(0.003, fwidth(p.x / plank_length) * 1.4);
	float row_seam = 1.0 - smoothstep(0.014, 0.014 + aa_y, min(row_v, 1.0 - row_v));
	float col_seam = 1.0 - smoothstep(0.0035, 0.0035 + aa_x, min(col_u, 1.0 - col_u));
	float seam = max(row_seam, col_seam);
	float edge_highlight = smoothstep(0.02, 0.08, row_v) * (1.0 - smoothstep(0.08, 0.18, row_v));
	wood *= 1.0 + edge_highlight * 0.04;
	wood = mix(wood, seam_ink.rgb, seam * 0.68);

	float desk_x = smoothstep(46.0, 60.0, p.x) * (1.0 - smoothstep(130.0, 136.0, p.x));
	float desk_z = smoothstep(-86.0, -76.0, p.y) * (1.0 - smoothstep(52.0, 64.0, p.y));
	float under_desk = desk_x * desk_z;
	wood = mix(wood, wood * desk_tint.rgb * 1.32, under_desk * 0.52);

	float wall_ao = smoothstep(118.0, 135.0, abs(p.x)) + smoothstep(98.0, 115.0, abs(p.y));
	wood *= 1.0 - clamp(wall_ao, 0.0, 1.0) * 0.16;

	float shaft_a = exp(-pow((p.x + 68.0 - (p.y + 80.0) * 0.22) / 28.0, 2.0));
	float shaft_b = exp(-pow((p.x - 4.0 - (p.y + 80.0) * 0.22) / 30.0, 2.0));
	float shaft_z = smoothstep(-92.0, -50.0, p.y) * (1.0 - smoothstep(48.0, 102.0, p.y));
	float sun_patch = clamp((shaft_a + shaft_b) * shaft_z * (1.0 - under_desk), 0.0, 1.0);
	wood = mix(wood, wood * sun_tint.rgb * 1.15, sun_patch * 0.34);

	ALBEDO = wood;
	ROUGHNESS = 0.72 + seam * 0.22;
}

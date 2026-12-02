shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 aggregate : source_color = vec4(0.35, 0.366, 0.372, 1.0);
uniform vec4 tar : source_color = vec4(0.198, 0.210, 0.221, 1.0);
uniform vec4 dust : source_color = vec4(0.58, 0.49, 0.35, 1.0);
uniform vec4 paint : source_color = vec4(0.93, 0.862, 0.673, 1.0);
uniform float course_length = 3000.0;
uniform vec2 gate_stations = vec2(-1000.0);

float hash(vec2 point) {
	vec3 p = fract(vec3(point.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 t = fract(point);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), t.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), t.x), t.y);
}

void fragment() {
	vec2 p = UV;
	vec2 footprint = fwidth(p);
	float distance_filter = max(footprint.x, footprint.y);
	float gravel = noise(p * 62.0);
	float grains = mix(0.5, gravel, 1.0 - smoothstep(0.006, 0.039, distance_filter));
	float mottling = noise(p * vec2(0.42, 0.21)) * 0.60 + noise(p * vec2(3.8, 2.3)) * 0.40;
	float aggregate_mix = clamp(mottling * 0.48 + grains * 0.39 + 0.11, 0.0, 1.0);
	vec3 asphalt = mix(tar.rgb, aggregate.rgb, aggregate_mix);
	asphalt *= 1.05 + (grains - 0.5) * 0.29;

	float worn_edge = abs(COLOR.r * 2.0 - 1.0);
	float crumbled = noise(p * 6.0) * 0.65 + noise(p * 1.9) * 0.35;
	float shoulder = smoothstep(0.935, 1.04, worn_edge + (crumbled - 0.49) * 0.29);
	float inland_ridge = 0.0;
	if (course_length > 0.0 && p.x > 0.0) {
		float progress = p.y / course_length;
		inland_ridge = smoothstep(0.232, 0.274, progress) * (1.0 - smoothstep(0.579, 0.624, progress));
	}
	float loose_grit = noise(p * vec2(6.8, 1.7) + 13.7);
	float dust_cover = (0.12 + 0.86 * smoothstep(0.39, 0.77, loose_grit)) * (0.72 + 0.28 * mottling);
	vec3 edge_dust = mix(dust.rgb, vec3(0.43, 0.40, 0.34), inland_ridge * 0.65);
	asphalt = mix(asphalt, edge_dust * (0.72 + 0.48 * grains), shoulder * dust_cover * (0.44 + 0.52 * mottling));

	float wear = exp(-pow((abs(p.x + 0.10 * sin(p.y * 0.26)) - 0.87) * 4.0, 2.0));
	asphalt *= 1.0 - wear * (0.024 + 0.105 * mottling);

	float fracture = noise(p * vec2(0.76, 0.40)) + noise(p * vec2(2.0, 1.15)) * 0.27;
	fracture += (noise(p * vec2(13.1, 8.4)) - 0.5) * 0.035;
	float broken = smoothstep(0.36, 0.68, noise(p * 3.1 + 8.2));
	float crack = (1.0 - smoothstep(0.002, 0.010, abs(fracture - 0.645))) * smoothstep(0.48, 0.78, noise(p * 0.31 + 17.0));
	asphalt *= 1.0 - crack * (0.19 + broken * 0.27 + shoulder * 0.24) * (1.0 - smoothstep(0.018, 0.070, distance_filter));

	if (course_length > 0.0) {
		float repair_cell = floor(p.y / 28.0);
		float patch_shape = hash(vec2(repair_cell, 6.7));
		float seam_station = 5.0 + 17.0 * hash(vec2(repair_cell, 48.0));
		float seam_path = mod(p.y, 28.0) - seam_station + p.x * (patch_shape - 0.46);
		seam_path += 0.13 * sin(p.x * 4.2 + patch_shape * 8.0);
		float patch_reach = 1.0 - smoothstep(0.28 + patch_shape, 1.67 + patch_shape, abs(p.x + patch_shape * 2.0 - 1.0));
		float seam_aa = min(footprint.y, 1.4);
		float repair = 1.0 - smoothstep(0.17, 0.47 + seam_aa, abs(seam_path + 0.18));
		float sealant = 1.0 - smoothstep(0.021, 0.065 + seam_aa, abs(seam_path));
		asphalt *= 1.0 - patch_reach * smoothstep(0.14, 0.38, patch_shape) * (repair * 0.13 + sealant * 0.32);

		float dash_slot = (p.y + 1.3) / 10.8;
		float dash_variation = hash(vec2(floor(dash_slot), 16.9));
		float dash_station = fract(dash_slot) * 10.8;
		float dash_end = 4.85 + dash_variation * 0.56;
		float dash = smoothstep(1.40 - seam_aa, 1.48 + seam_aa, dash_station)
			* (1.0 - smoothstep(dash_end - seam_aa, dash_end + 0.10 + seam_aa, dash_station));
		float abrasion = noise(p * vec2(17.0, 3.7) + 28.6);
		float paint_loss = mix(smoothstep(0.14, 0.67, abrasion), 0.70, smoothstep(0.06, 0.48, distance_filter));
		float stripe_aa = clamp(footprint.x * 0.58, 0.002, 0.15);
		float stripe = 1.0 - smoothstep(0.047 - stripe_aa, 0.075 + stripe_aa, abs(p.x + (crumbled - 0.5) * 0.029));
		stripe *= min(1.0, 0.19 / max(footprint.x, 0.001));
		vec3 old_paint = mix(paint.rgb, dust.rgb, 0.27);
		asphalt = mix(asphalt, old_paint, dash * stripe * (0.22 + 0.53 * paint_loss) * (0.79 + dash_variation * 0.21));

		float margin = 1.0 - smoothstep(0.016, 0.034 + stripe_aa * 0.40, abs(worn_edge - 0.918 + (crumbled - 0.5) * 0.028));
		float chips = smoothstep(0.53, 0.82, noise(p * vec2(2.8, 0.63)) * 0.72 + crumbled * 0.28);
		asphalt = mix(asphalt, old_paint, margin * chips * (0.16 + 0.44 * paint_loss));
	}

	float gate = abs(p.y - gate_stations.x) < abs(p.y - gate_stations.y) ? gate_stations.x : gate_stations.y;
	float finish = 1.0 - smoothstep(0.48, 0.49 + footprint.y, abs(p.y - gate));
	float checker = mod(floor(p.x / 0.48) + floor((p.y - gate + 0.48) / 0.48), 2.0);
	asphalt = mix(asphalt, mix(tar.rgb * 0.54, paint.rgb, checker), finish * 0.81);

	ALBEDO = asphalt;
	ROUGHNESS = 0.91;
	SPECULAR = 0.20;
}

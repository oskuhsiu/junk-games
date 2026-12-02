shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D depth_mask : filter_linear, repeat_disable;
uniform vec2 mask_origin;
uniform vec2 mask_extent;
uniform float surf_range = 144.0;
uniform float surf_land_range = 20.0;
uniform vec4 sapphire : source_color = vec4(0.018, 0.205, 0.405, 1.0);
uniform vec4 cobalt : source_color = vec4(0.025, 0.425, 0.635, 1.0);
uniform vec4 lagoon : source_color = vec4(0.025, 0.745, 0.690, 1.0);
uniform vec4 shallows : source_color = vec4(0.335, 0.875, 0.790, 1.0);
uniform vec4 surf_color : source_color = vec4(0.916, 0.975, 0.942, 1.0);
uniform vec4 horizon_blue : source_color = vec4(0.301, 0.524, 0.727, 1.0);
uniform vec4 coastal_haze : source_color = vec4(0.43, 0.72, 0.93, 1.0);

varying vec3 water_position;

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float texture_noise(vec2 p) {
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	vec2 i = floor(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = water_position.xz;
	vec2 uv = (p - mask_origin) / mask_extent;
	vec2 shore_fade = min(uv, vec2(1.0) - uv);
	float mask_weight = smoothstep(0.0, 0.034, min(shore_fade.x, shore_fade.y));
	vec2 shoal = texture(depth_mask, uv).rg;
	float depth = 180.0 - 200.0 * shoal.r * mask_weight;
	float coast_distance = mix(surf_range, shoal.g * (surf_range + surf_land_range) - surf_land_range, mask_weight);
	vec3 eye = CAMERA_POSITION_WORLD - water_position;
	vec3 view = normalize(eye);
	float distance_to_eye = length(eye);
	float rippling = texture_noise(p * vec2(0.011, 0.022));
	float moving = texture_noise(p * vec2(0.039, 0.084) + vec2(0.059, -0.11) * TIME);
	float crossing = texture_noise(p * vec2(0.083, 0.043) + vec2(-0.121, 0.076) * TIME);
	float current = 0.56 * moving + 0.44 * crossing;
	float shelf = clamp(depth + (rippling - 0.5) * 13.7, 0.0, 300.0);
	vec3 color = mix(shallows.rgb, lagoon.rgb, smoothstep(0.0, 25.0, shelf));
	color = mix(color, cobalt.rgb, smoothstep(20.0, 89.0, shelf));
	color = mix(color, sapphire.rgb, smoothstep(59.0, 172.0, shelf));
	float reef_patch = texture_noise(p * 0.027 + vec2(17.2, 12.9)) * 0.62 + rippling * 0.38;
	float shallow_reef = (1.0 - smoothstep(9.0, 51.0, depth)) * smoothstep(0.36, 0.72, reef_patch);
	color *= 0.92 + current * 0.16 - shallow_reef * 0.29;
	float grazing = pow(1.0 - clamp(view.y, 0.0, 1.0), 3.2);
	color = mix(color, horizon_blue.rgb, grazing * 0.34);
	float wave = sin(dot(p, vec2(0.47, -0.23)) + TIME * 1.68);
	float swell = sin(dot(p, vec2(0.17, 0.34)) + TIME * 1.18);
	float resolved = 1.0 - smoothstep(0.3, 1.4, fwidth(p.x + p.y));
	float sparkle = smoothstep(0.86, 0.993, wave * 0.57 + swell * 0.43) * resolved;
	color = mix(color, horizon_blue.rgb * 1.18, sparkle * (0.09 + 0.26 * grazing));
	vec2 foam_drift = vec2(-0.037, 0.052) * TIME;
	float wash_mottle = texture_noise(p * 0.092 + foam_drift + current);
	float fetch = texture_noise(p * 0.014 + vec2(4.2, 9.7));
	float bight = texture_noise(p * 0.032 + reef_patch * 1.3);
	float swash = coast_distance + (wash_mottle - 0.5) * 4.4;
	float wash = 1.0 - smoothstep(0.75, 3.5 + min(fwidth(swash), 3.0), abs(swash - 1.7 - moving * 3.5));
	wash *= smoothstep(0.48, 0.69, fetch * 0.57 + bight * 0.43) * smoothstep(0.32, 0.64, wash_mottle);

	float surge = sin(TIME * 1.09 + dot(p, vec2(0.033, 0.019))) * 2.9;
	float inside = coast_distance - 12.0 - (fetch - 0.5) * 26.0 - (bight - 0.5) * 12.0 + surge;
	float front = 1.0 - smoothstep(0.45, 2.7 + min(fwidth(inside), 2.5), abs(inside));
	float opening = smoothstep(0.51, 0.72, fetch * 0.42 + bight * 0.38 + moving * 0.20);
	float breakers = front * opening * (0.34 + 0.74 * wash_mottle);
	float outside = coast_distance - 39.0 - (reef_patch - 0.5) * 53.0 + (crossing - 0.5) * 12.0 - surge;
	float windward = 1.0 - smoothstep(0.67, 2.25 + min(fwidth(outside), 2.4), abs(outside));
	breakers += windward * smoothstep(0.48, 0.75, bight * 0.43 + crossing * 0.31 + fetch * 0.26) * 0.68;

	vec2 eddy_uv = p * vec2(0.087, 0.058) + vec2(crossing, moving) * 1.75 + foam_drift;
	float eddy = texture_noise(eddy_uv);
	float lacing = 1.0 - smoothstep(0.022, 0.085 + min(fwidth(eddy), 0.18), abs(eddy - 0.53 - bight * 0.14));
	float shoal_break = smoothstep(0.43, 0.74, reef_patch * 0.41 + bight * 0.36 + wash_mottle * 0.23);
	shoal_break *= lacing * smoothstep(5.0, 16.0, coast_distance) * (1.0 - smoothstep(31.0, 75.0, coast_distance));
	float foam = clamp(wash * 0.78 + breakers * 0.83 + shoal_break * 0.69, 0.0, 1.0);
	foam *= smoothstep(0.35, 0.61, texture_noise(p * 0.021 + vec2(91.7, -38.4)));
	foam *= (1.0 - smoothstep(27.0, 81.0, depth)) * (1.0 - smoothstep(6500.0, 15000.0, distance_to_eye));
	color = mix(color, surf_color.rgb, foam);
	float haze = smoothstep(4000.0, 22000.0, distance_to_eye) * 0.68;
	float sky_glance = max(0.0, dot(-view, normalize(vec3(0.44, 0.83, 0.38))));
	vec3 horizon = coastal_haze.rgb + vec3(0.93, 0.952, 0.96) * 0.08 * pow(sky_glance, 12.0);
	ALBEDO = mix(color, horizon, haze);
}

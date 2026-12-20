shader_type sky;
render_mode use_debanding;

uniform bool humid = false;
uniform float mesa : hint_range(0.0, 1.0) = 0.0;
uniform vec4 bay_zenith : source_color = vec4(0.19, 0.55, 0.81, 1.0);
uniform vec4 bay_horizon : source_color = vec4(0.74, 0.88, 0.87, 1.0);
uniform vec4 mesa_zenith : source_color = vec4(0.46, 0.54, 0.72, 1.0);
uniform vec4 mesa_horizon : source_color = vec4(1.00, 0.77, 0.60, 1.0);
uniform vec4 cloud_light : source_color = vec4(1.00, 0.96, 0.84, 1.0);

float sky_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 cloud_bank(float bearing, float altitude, float row) {
	float sector = bearing * (row == 0.0 ? 10.0 : 7.0) + row * 0.37;
	float cell = floor(sector);
	float seed = sky_hash(vec2(mod(cell, row == 0.0 ? 10.0 : 7.0), row + 2.0));
	float x = (fract(sector) - 0.5) / (0.17 + 0.19 * seed);
	float floor_y = row == 0.0 ? 0.047 + seed * 0.056 : 0.20 + seed * 0.105;
	float y = (altitude - floor_y) / (0.035 + 0.044 * seed + row * 0.015);
	float left = 0.70 - length(vec2((x + 0.44) * 1.27, (y - 0.03) * 1.48));
	float middle = 0.88 - length(vec2((x - 0.03) * 1.80, (y - 0.22) * 0.94));
	float right = 0.67 - length(vec2((x - 0.47) * 1.55, (y - 0.02) * 1.31));
	float puffs = max(left, max(middle, right));
	float base_cut = y + 0.06 - 0.032 * x;
	float shape = min(puffs, base_cut);
	float visible = smoothstep(-0.022, 0.022, shape) * step(0.14, seed);
	float shade = smoothstep(0.04, 0.38, y - x * 0.14);
	float top_rim = smoothstep(0.11, 0.005, puffs) * smoothstep(0.02, 0.22, y - x * 0.10);
	float underbelly = 1.0 - smoothstep(-0.02, 0.11, y);
	return vec3(visible, clamp(shade - underbelly * 0.28, 0.0, 1.0), top_rim);
}

float vapour(vec2 p) {
	vec2 base = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(sky_hash(base), sky_hash(base + vec2(1.0, 0.0)), f.x);
	float b = mix(sky_hash(base + vec2(0.0, 1.0)), sky_hash(base + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

vec3 tour_sky(vec3 dir, float altitude) {
	vec3 low = mix(bay_horizon.rgb, mesa_horizon.rgb, mesa);
	vec3 high = mix(bay_zenith.rgb, mesa_zenith.rgb, mesa);
	vec3 sky_color = mix(low, high, 1.0 - exp(-altitude * 4.8));
	vec3 towards_sun = normalize(mix(vec3(-0.65, 0.40, -0.37), vec3(0.65, 0.24, 0.45), mesa));
	float sun_dot = max(dot(dir, towards_sun), 0.0);
	float horizon_band = exp(-altitude * 10.5) * (0.30 + 0.50 * pow(sun_dot, 2.5));
	vec3 horizon_warmth = mix(vec3(0.98, 0.91, 0.74), vec3(1.00, 0.66, 0.44), mesa);
	sky_color = mix(sky_color, horizon_warmth, horizon_band * 0.34);
	sky_color += mix(vec3(0.11, 0.068, 0.028), vec3(0.17, 0.082, 0.035), mesa) * pow(sun_dot, 8.0);
	sky_color += vec3(0.18, 0.105, 0.042) * pow(sun_dot, 28.0);
	sky_color = mix(sky_color, vec3(1.0, 0.87, 0.58), smoothstep(0.9968, 0.9983, sun_dot) * 0.38);
	sky_color = mix(sky_color, vec3(1.0, 0.92, 0.72), smoothstep(0.9984, 0.99865, sun_dot));
	float bearing = atan(dir.z, dir.x) / 6.2831853 + 0.5;
	vec3 distant = cloud_bank(bearing, altitude, 0.0);
	vec3 high_cloud = cloud_bank(bearing, altitude, 1.0);
	vec3 bright = mix(cloud_light.rgb, vec3(1.0, 0.79, 0.68), mesa * 0.7);
	vec3 shade = mix(mix(low, high, 0.22), bright, 0.44);
	vec3 gold_lining = mix(vec3(1.0, 0.98, 0.88), vec3(1.0, 0.89, 0.68), mesa * 0.65);
	float sun_lining = 0.38 + 0.62 * pow(sun_dot, 1.8);
	vec3 distant_color = mix(shade, bright, distant.y);
	distant_color = mix(distant_color, gold_lining, distant.z * sun_lining * 0.62);
	vec3 high_color = mix(shade, bright, high_cloud.y);
	high_color = mix(high_color, gold_lining, high_cloud.z * sun_lining * 0.76);
	sky_color = mix(sky_color, distant_color, distant.x * 0.74);
	return mix(sky_color, high_color, high_cloud.x * 0.85);
}

void sky() {
	vec3 dir = EYEDIR;
	float altitude = max(dir.y, 0.0);
	if (humid) {
		float sun_dot = max(dot(dir, normalize(vec3(-0.65, 0.40, -0.37))), 0.0);
		vec2 p = dir.xz * vec2(2.6, 3.3) / (altitude + 0.16);
		float density = 0.53 * vapour(p) + 0.28 * vapour(p * 2.42) + 0.13 * vapour(p * 5.83) + 0.06 * vapour(p * 13.3);
		vec3 haze = mix(vec3(0.84, 0.87, 0.87), vec3(0.45, 0.64, 0.80), smoothstep(0.0, 0.57, altitude));
		vec3 cloud = mix(vec3(0.94, 0.94, 0.92), vec3(0.71, 0.76, 0.79), smoothstep(0.55, 0.88, density));
		COLOR = mix(haze, cloud, smoothstep(0.29, 0.56, density)) + vec3(0.11, 0.095, 0.083) * pow(sun_dot, 13.0);
	} else {
		COLOR = tour_sky(dir, altitude);
	}
}

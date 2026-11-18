shader_type sky;
render_mode use_debanding;

uniform float mesa : hint_range(0.0, 1.0) = 0.0;
uniform vec4 bay_zenith : source_color = vec4(0.19, 0.55, 0.81, 1.0);
uniform vec4 bay_horizon : source_color = vec4(0.74, 0.88, 0.87, 1.0);
uniform vec4 mesa_zenith : source_color = vec4(0.46, 0.54, 0.72, 1.0);
uniform vec4 mesa_horizon : source_color = vec4(1.00, 0.77, 0.60, 1.0);
uniform vec4 cloud_light : source_color = vec4(1.00, 0.96, 0.84, 1.0);

float sky_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 cloud_bank(float bearing, float altitude, float row) {
	float sector = bearing * (row == 0.0 ? 10.0 : 7.0) + row * 0.37;
	float cell = floor(sector);
	float seed = sky_hash(vec2(mod(cell, row == 0.0 ? 10.0 : 7.0), row + 2.0));
	float x = (fract(sector) - 0.5) / (0.17 + 0.19 * seed);
	float floor_y = row == 0.0 ? 0.047 + seed * 0.056 : 0.20 + seed * 0.105;
	float y = (altitude - floor_y) / (0.035 + 0.044 * seed + row * 0.015);
	float left = 0.70 - length(vec2((x + 0.44) * 1.27, (y - 0.03) * 1.48));
	float middle = 0.88 - length(vec2((x - 0.03) * 1.80, (y - 0.22) * 0.94));
	float right = 0.67 - length(vec2((x - 0.47) * 1.55, (y - 0.02) * 1.31));
	float shape = min(max(left, max(middle, right)), y + 0.06 - 0.032 * x);
	float visible = smoothstep(-0.022, 0.022, shape) * step(0.14, seed);
	float shade = smoothstep(0.06, 0.36, y - x * 0.14);
	return vec2(visible, shade);
}

void sky() {
	vec3 dir = EYEDIR;
	float altitude = max(dir.y, 0.0);
	vec3 low = mix(bay_horizon.rgb, mesa_horizon.rgb, mesa);
	vec3 high = mix(bay_zenith.rgb, mesa_zenith.rgb, mesa);
	vec3 sky_color = mix(low, high, 1.0 - exp(-altitude * 4.8));
	vec3 towards_sun = normalize(mix(vec3(-0.65, 0.40, -0.37), vec3(0.65, 0.24, 0.45), mesa));
	float sun_dot = max(dot(dir, towards_sun), 0.0);
	sky_color += vec3(0.12, 0.067, 0.026) * pow(sun_dot, 14.0);
	sky_color = mix(sky_color, vec3(1.0, 0.91, 0.69), smoothstep(0.9984, 0.99865, sun_dot));
	float bearing = atan(dir.z, dir.x) / 6.2831853 + 0.5;
	vec2 distant = cloud_bank(bearing, altitude, 0.0);
	vec2 high_cloud = cloud_bank(bearing, altitude, 1.0);
	vec3 bright = mix(cloud_light.rgb, vec3(1.0, 0.79, 0.68), mesa * 0.7);
	vec3 shade = mix(low, bright, 0.48);
	sky_color = mix(sky_color, mix(shade, bright, distant.y), distant.x * 0.72);
	COLOR = mix(sky_color, mix(shade, bright, high_cloud.y), high_cloud.x * 0.83);
}

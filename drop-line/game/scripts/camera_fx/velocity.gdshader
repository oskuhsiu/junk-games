shader_type canvas_item;
render_mode unshaded;

uniform float pace : hint_range(0.0, 1.0) = 0.0;
uniform float tuck : hint_range(0.0, 1.0) = 0.0;
uniform float drop : hint_range(0.0, 1.0) = 0.0;
uniform float phase_time = 0.0;
uniform vec2 focus = vec2(0.5, 0.44);

float hash(float value) {
	float p = fract(value * 0.1013);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float streaks(float angle, float distance, float radius, float pixel, float force, float lanes, float salt) {
	float beam = angle * lanes + salt;
	float lane = floor(beam) + salt;
	float seed = hash(lane);
	float travel = fract(hash(lane + 19.48) + phase_time * (0.63 + seed * 0.79));
	float tip = mix(0.61, 1.13, travel);
	float length = mix(0.032, 0.083, hash(lane + 41.77)) * mix(0.82, 1.42, force);
	float trail = (tip - distance) / length;
	float taper = smoothstep(0.0, 0.16, trail) * (1.0 - smoothstep(0.22, 1.0, trail));
	float center = mix(0.24, 0.76, hash(lane + 2.41));
	float across = abs(fract(beam) - center) * radius * TAU / (lanes * pixel);
	float filament = 1.0 - smoothstep(0.24, mix(0.82, 1.61, seed), across);
	float density = smoothstep(0.95 - force * 0.72, 1.0 - force * 0.58, seed);
	return filament * taper * sin(travel * PI) * density;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 aspect = vec2(px.y / px.x, 1.0);
	vec2 uv = SCREEN_UV;
	vec2 radial = (uv - focus) * aspect;
	float radius = length(radial);
	vec2 ray = radial / (max(radius, 0.0001) * aspect);
	vec2 margins = mix(focus, 1.0 - focus, step(vec2(0.0), ray));
	vec2 limits = margins / max(abs(ray), vec2(0.0001));
	float distance = radius / min(limits.x, limits.y);
	float periphery = smoothstep(0.59, 0.92, distance);
	float force = clamp(pace * (0.74 + 0.24 * tuck) + 0.47 * drop, 0.0, 1.0);
	float wind = 0.0;
	if (periphery > 0.0 && force > 0.02) {
		float angle = atan(radial.y, radial.x) / TAU + 0.5;
		wind = streaks(angle, distance, radius, px.y, force, 121.0, 6.61);
		wind += streaks(angle, distance, radius, px.y, force, 73.0, 19.39) * 0.53;
		float sky_fade = mix(0.61 + drop * 0.39, 1.0, smoothstep(0.04, 0.51, uv.y));
		wind *= periphery * sky_fade * force * (0.54 + drop * 0.11);
	}
	vec3 streak_color = vec3(0.91, 0.97, 1.0);
	float opacity = min(wind, 0.64);
	COLOR = vec4(streak_color, opacity);
}

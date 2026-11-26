shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec3 asphalt : source_color = vec3(0.18, 0.21, 0.22);

varying vec2 course_position;

void vertex() {
	course_position = VERTEX.xz;
}

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_grain(vec2 sample_at) {
	vec2 cell = floor(sample_at);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(sample_at));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), blend.x), blend.y);
}

void fragment() {
	vec2 pixel_width = fwidth(course_position);
	float mip = max(pixel_width.x, pixel_width.y);
	float fine_fade = 1.0 - smoothstep(0.035, 0.12, mip);
	float mid_fade = 1.0 - smoothstep(0.10, 0.32, mip);
	float macro_fade = 1.0 - smoothstep(0.3, 0.7, mip);
	float pebble = (soft_grain(course_position * 14.0) - 0.5) * fine_fade;
	float mineral_chip = smoothstep(0.73, 0.96, soft_grain(course_position * 22.0 + vec2(17.3, 9.1)))
		* (1.0 - smoothstep(0.02, 0.09, mip));
	float binder = (soft_grain(course_position * 4.4 + vec2(6.1, 13.7)) - 0.5) * mid_fade;
	float aggregate = (soft_grain(course_position * 1.65) - 0.5) * macro_fade;
	vec3 stone_tint = mix(vec3(0.97, 0.99, 1.03), vec3(1.04, 1.01, 0.95), clamp(0.5 + binder * 1.4, 0.0, 1.0));
	ALBEDO = asphalt * stone_tint * (1.0 + pebble * 0.115 + binder * 0.038 + aggregate * 0.028)
		+ asphalt * vec3(0.22, 0.20, 0.17) * mineral_chip;
	ROUGHNESS = clamp(0.94 - mineral_chip * 0.07 - aggregate * 0.03, 0.84, 0.96);
}

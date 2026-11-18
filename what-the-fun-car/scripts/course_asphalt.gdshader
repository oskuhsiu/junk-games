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
	float pebble = (soft_grain(course_position * 14.0) - 0.5)
		* (1.0 - smoothstep(0.035, 0.12, max(pixel_width.x, pixel_width.y)));
	float aggregate = (soft_grain(course_position * 1.65) - 0.5)
		* (1.0 - smoothstep(0.3, 0.7, max(pixel_width.x, pixel_width.y)));
	ALBEDO = asphalt * (1.0 + pebble * 0.11 + aggregate * 0.026);
	ROUGHNESS = 0.94;
}

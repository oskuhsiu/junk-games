shader_type spatial;
render_mode unshaded;

uniform vec3 turquoise : source_color = vec3(0.01, 0.67, 0.62);
uniform vec3 lapis : source_color = vec3(0.06, 0.36, 0.50);

varying vec2 course_position;

void vertex() {
	course_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float dist_y = abs(course_position.y);
	float shallows = 1.0 - smoothstep(42.0, 165.0, dist_y);
	float depth = smoothstep(95.0, 400.0, dist_y);
	float abyss = smoothstep(250.0, 620.0, dist_y);
	float swell = 0.5 + 0.5 * sin(course_position.y * 0.075 - TIME * 0.05 + sin(course_position.x * 0.032) * 2.1);
	float long_wave = sin(course_position.y * 0.165 - TIME * 0.085 + sin(course_position.x * 0.051) * 1.65);
	float short_wave = sin(course_position.y * 0.42 + TIME * 0.047 - course_position.x * 0.12 + sin(course_position.x * 0.39));
	float cross_wave = sin(course_position.x * 0.64 + course_position.y * 0.51 - TIME * 0.13);
	float highlights = smoothstep(0.81, 0.99, long_wave) * smoothstep(0.31, 0.98, short_wave);
	float crest_band = smoothstep(0.32, 0.90, long_wave) * (0.45 + 0.55 * short_wave);
	float sparkle_ribbon = smoothstep(0.90, 0.995, long_wave) * smoothstep(0.66, 0.99, short_wave) * smoothstep(0.42, 0.97, cross_wave);
	float fw = fwidth(course_position.y);
	float fade = 1.0 - smoothstep(1.0, 8.0, fw);
	float sparkle_fade = 1.0 - smoothstep(0.5, 4.5, fw);
	vec3 shallow_water = mix(turquoise, vec3(0.34, 0.85, 0.77), shallows * (0.18 + 0.16 * swell));
	vec3 base_water = mix(shallow_water, lapis, depth);
	base_water = mix(base_water, lapis * 0.78, abyss * 0.42);
	ALBEDO = base_water
		+ vec3(0.025, 0.065, 0.055) * crest_band * fade
		+ vec3(0.08, 0.20, 0.15) * highlights * fade
		+ vec3(0.24, 0.25, 0.17) * sparkle_ribbon * sparkle_fade;
}

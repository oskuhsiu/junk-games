shader_type spatial;
render_mode unshaded;

uniform vec3 turquoise : source_color = vec3(0.01, 0.67, 0.62);
uniform vec3 lapis : source_color = vec3(0.06, 0.36, 0.50);

varying vec2 course_position;

void vertex() {
	course_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float depth = smoothstep(95.0, 400.0, abs(course_position.y));
	float long_wave = sin(course_position.y * 0.165 - TIME * 0.085 + sin(course_position.x * 0.051) * 1.65);
	float short_wave = sin(course_position.y * 0.42 + TIME * 0.047 - course_position.x * 0.12 + sin(course_position.x * 0.39));
	float highlights = smoothstep(0.81, 0.99, long_wave) * smoothstep(0.31, 0.98, short_wave);
	float fade = 1.0 - smoothstep(1.0, 8.0, fwidth(course_position.y));
	ALBEDO = mix(turquoise, lapis, depth) + vec3(0.08, 0.20, 0.15) * highlights * fade;
}

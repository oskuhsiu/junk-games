shader_type canvas_item;
render_mode unshaded;

uniform float speed = 0.0;
uniform float veil = 0.0;
uniform bool magma = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rim = smoothstep(0.36, 1.32, length(p * vec2(0.98, 0.88)));
	float drift = sin(UV.y * 25.0 - UV.x * 9.0 + TIME * 6.4);
	drift += 0.55 * sin(UV.y * 51.0 + UV.x * 17.0 + TIME * 9.0);
	float mist = smoothstep(0.0, 1.0, veil);
	vec3 edge = magma ? vec3(0.53, 0.10, 0.026) : vec3(0.16, 0.36, 0.57);
	vec3 vapor = magma ? vec3(1.0, 0.50, 0.16) : vec3(0.87, 0.96, 1.0);
	float edge_alpha = rim * speed * (0.47 + 0.04 * drift);
	float mist_alpha = mist * (0.94 + drift * 0.027 + rim * 0.014);
	COLOR = vec4(mix(edge, vapor, clamp(mist * 1.5, 0.0, 1.0)), clamp(edge_alpha + mist_alpha, 0.0, 0.99));
}

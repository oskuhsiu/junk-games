shader_type spatial;

uniform vec4 dye : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform vec4 ink : source_color = vec4(0.16, 0.24, 0.27, 1.0);
uniform vec4 red_ink : source_color = vec4(0.89, 0.28, 0.15, 1.0);
uniform bool back_print = false;
uniform float wind = 0.0;
uniform float wind_time = 0.0;

void vertex() {
	float cloth_edge = back_print ? pow(1.0 - UV.y, 2.2) : smoothstep(0.71, 1.0, UV.y) * 0.57;
	float ripple = sin(UV.x * 18.8496 + UV.y * 9.0 - wind_time * 34.0);
	VERTEX.xz *= 1.0 + cloth_edge * wind * ripple * 0.15;
	VERTEX.z += cloth_edge * wind * (0.019 + ripple * 0.018);
}

void fragment() {
	vec2 fabric = UV * vec2(240.0, 184.0);
	float weave = sin(fabric.x * 6.2831) * sin(fabric.y * 6.2831);
	float fine_weave = 1.0 - smoothstep(0.14, 0.66, length(fwidth(fabric)));
	float fold = sin(UV.x * 83.0 + sin(UV.y * 8.0) * 1.9) * 0.018;
	float cuff = 1.0 - 0.045 * smoothstep(0.885, 0.985, UV.y);
	vec3 color = dye.rgb * cuff * (0.98 + weave * 0.067 * fine_weave + fold);
	if (back_print) {
		vec2 p = (UV - vec2(0.25, 0.66)) * vec2(5.9, 2.95);
		float border = 1.0 - smoothstep(0.49, 0.52, abs(p.x));
		float spine = abs(p.x + 0.06) * 0.62 - 0.11;
		float summit = (1.0 - smoothstep(0.041, 0.065, abs(p.y + spine))) * border;
		float shade = (1.0 - smoothstep(0.013, 0.03, abs(p.y + spine + 0.103))) * border;
		float flash = (1.0 - smoothstep(0.025, 0.047, abs(p.y + spine + 0.176))) * border;
		color = mix(color, ink.rgb, (summit + shade * 0.66) * 0.86);
		color = mix(color, red_ink.rgb, flash * 0.93);
	}
	ALBEDO = color;
	float edge_light = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.6);
	EMISSION = color * 0.14 + vec3(0.026, 0.040, 0.053) * edge_light;
	ROUGHNESS = 0.88;
	SPECULAR = 0.22;
}

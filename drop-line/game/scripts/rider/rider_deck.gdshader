shader_type spatial;

uniform vec4 orange : source_color = vec4(0.99, 0.235, 0.063, 1.0);
uniform vec4 vermilion : source_color = vec4(0.81, 0.085, 0.05, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.66, 0.24, 1.0);
uniform vec4 grit : source_color = vec4(0.17, 0.09, 0.085, 1.0);

void fragment() {
	vec2 cell = floor(UV * vec2(180.0, 660.0));
	float grain = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float diagonal = UV.y + (UV.x - 0.5) * 0.09;
	float rail = abs(UV.x - 0.5);
	float pad = (smoothstep(0.115, 0.129, diagonal) - smoothstep(0.81, 0.827, diagonal));
	pad *= (1.0 - smoothstep(0.34, 0.38, rail));
	float split = smoothstep(0.49, 0.496, diagonal) - smoothstep(0.552, 0.559, diagonal);
	pad *= 1.0 - split;
	vec3 color = mix(vermilion.rgb, orange.rgb, smoothstep(0.0, 0.67, UV.y));
	color = mix(color, grit.rgb, pad * (0.43 + 0.19 * grain));
	float stripe = smoothstep(0.829, 0.834, diagonal) - smoothstep(0.856, 0.861, diagonal);
	stripe += smoothstep(0.869, 0.872, diagonal) - smoothstep(0.878, 0.881, diagonal);
	color = mix(color, gold.rgb, stripe);
	ALBEDO = color * (0.90 + 0.16 * grain);
	EMISSION = color * 0.14;
	ROUGHNESS = mix(0.57, 0.94, pad);
}

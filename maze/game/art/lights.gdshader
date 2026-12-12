shader_type sky;

void sky() {
	float azimuth = atan(EYEDIR.z, EYEDIR.x);
	float height = EYEDIR.y;
	vec3 twilight = mix(vec3(0.79, 0.53, 0.39), vec3(0.10, 0.19, 0.26), smoothstep(0.0, 0.48, height));
	float wire = 0.31 + 0.072 * sin(azimuth * 5.0 - 1.0) + 0.04 * cos(azimuth * 2.0);
	float gap = height - wire;
	float spacing = TAU / 38.0;
	float dx = mod(azimuth + spacing / 2.0, spacing) - spacing / 2.0;
	float bulb_y = 0.31 + 0.072 * sin((azimuth - dx) * 5.0 - 1.0) + 0.04 * cos((azimuth - dx) * 2.0);
	float d = length(vec2(dx, height - bulb_y + 0.025));
	float cord = 1.0 - smoothstep(0.001, 0.004, abs(gap));
	float socket = (1.0 - smoothstep(0.004, 0.007, abs(dx))) * (1.0 - smoothstep(0.008, 0.013, abs(gap + 0.007)));
	twilight = mix(twilight, vec3(0.09, 0.12, 0.14), max(cord, socket));
	twilight += vec3(0.64, 0.36, 0.09) * exp(-34.0 * d) * (1.0 - smoothstep(0.045, spacing * 0.5, abs(dx)));
	COLOR = mix(twilight, vec3(1.0, 0.98, 0.77), 1.0 - smoothstep(0.009, 0.013, d));
}

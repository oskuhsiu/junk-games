shader_type spatial;

varying vec3 rubber;
uniform float spin;

void vertex() {
	rubber = VERTEX;
}

void fragment() {
	float x = rubber.x;
	float radial = length(rubber.yz);
	float angle = atan(rubber.y, rubber.z);
	float grain = sin(1037.0 * x + sin(x * 723.0) * 0.7);
	float feather = sin(412.0 * x + sin(13.0 * angle));
	float roll = smoothstep(8.0, 85.0, spin);
	float wear = 0.007 * grain + 0.012 * feather * (1.0 - roll);
	float rubber_tone = 0.118 + wear + 0.022 * smoothstep(0.12, 0.17, abs(x));
	vec3 tire = vec3(rubber_tone) * vec3(0.98, 0.97, 1.04);
	if (abs(x) > 0.168) {
		float band = 1.0 - smoothstep(0.002, 0.006, abs(radial - 0.307));
		float marks = 1.0 - smoothstep(0.008, 0.016, abs(radial - 0.273));
		marks *= mix(smoothstep(0.5, 0.55, cos(angle * 2.0)) * step(-0.3, sin(angle * 42.0)), 0.14, roll);
		tire = mix(tire, vec3(0.98, 0.76, 0.29), max(band, marks));
	}
	ALBEDO = tire;
	ROUGHNESS = 0.73 - 0.09 * roll;
}

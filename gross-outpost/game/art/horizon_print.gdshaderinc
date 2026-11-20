uniform sampler2D print_plate : source_color, filter_linear_mipmap, repeat_disable;
uniform float heading = 0.0;
uniform vec4 sky_tint : source_color = vec4(1.0);

vec3 horizon_print(vec3 direction) {
	float angle = atan(direction.x, -direction.z) + heading;
	float across = 1.0 - abs(mod(angle / 2.0 + 0.5, 2.0) - 1.0);
	float elevation = asin(clamp(direction.y, -1.0, 1.0));
	float height = 0.96 - elevation / 0.61;
	return texture(print_plate, vec2(across, clamp(height, 0.001, 0.998))).rgb * sky_tint.rgb;
}

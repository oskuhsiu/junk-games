shader_type sky;
#include "res://art/horizon_print.gdshaderinc"

void sky() {
	vec3 painted = horizon_print(EYEDIR);
	vec3 upper = texture(print_plate, vec2(0.42, 0.005)).rgb * sky_tint.rgb;
	COLOR = mix(painted, upper * 0.87, smoothstep(0.5856, 0.73, asin(EYEDIR.y)));
}

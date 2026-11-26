shader_type sky;
#include "res://art/horizon_print.gdshaderinc"

void sky() {
	float elevation = asin(clamp(EYEDIR.y, -1.0, 1.0));
	vec3 painted = horizon_print(EYEDIR);
	float horizon_warmth = 1.0 - smoothstep(0.0, 0.28, abs(elevation));
	painted = mix(painted, painted * vec3(1.07, 1.02, 0.93) + vec3(0.035, 0.022, 0.010) * sky_tint.rgb, horizon_warmth * 0.42);
	vec3 upper = texture(print_plate, vec2(0.42, 0.005)).rgb * sky_tint.rgb;
	vec3 dome = mix(painted, upper * 0.87, smoothstep(0.56, 0.75, elevation));
	COLOR = mix(dome, upper * 0.78, smoothstep(0.82, 1.42, elevation));
}

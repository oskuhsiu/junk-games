shader_type spatial;
render_mode specular_disabled;
#include "res://art/horizon_print.gdshaderinc"

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stenciled_ink : source_color = vec4(0.51, 0.33, 0.20, 1.0);

varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float radius = length(ground_position);
	float angle = atan(ground_position.x, -ground_position.y);
	float lane = abs(fract(angle / 0.349066) - 0.5);
	float lane_mark = (1.0 - smoothstep(0.0, 0.009, lane)) * smoothstep(4.6, 6.0, radius) * (1.0 - smoothstep(13.8, 16.0, radius));
	float rim = min(abs(radius - 13.0), abs(radius - 13.18));
	float dash = smoothstep(0.12, 0.22, abs(fract(angle * 22.0) - 0.5));
	float track = (1.0 - smoothstep(0.01, 0.045 + fwidth(radius), rim)) * dash;
	vec3 ground = texture(sand, ground_position * 0.24).rgb * vec3(1.15, 1.06, 0.85);
	ground = mix(ground, stenciled_ink.rgb, min(1.0, track + lane_mark) * 0.47);
	float distance_blend = smoothstep(13.0, 80.0, radius);
	vec3 view_ray = normalize(vec3(ground_position.x, -0.035, ground_position.y) - CAMERA_POSITION_WORLD);
	ALBEDO = ground * 0.21 * (1.0 - distance_blend);
	EMISSION = mix(ground * 0.77, horizon_print(view_ray), distance_blend);
	ROUGHNESS = 0.96;
}

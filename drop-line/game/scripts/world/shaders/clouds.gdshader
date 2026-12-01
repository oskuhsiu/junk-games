shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler3D cloud_volume : filter_linear, repeat_disable;
uniform vec4 shadow_color : source_color = vec4(0.54, 0.67, 0.82, 1.0);
uniform vec4 sunlit_color : source_color = vec4(1.0, 0.983, 0.935, 1.0);
uniform float density_scale = 1.0;

varying vec3 volume_surface;
varying flat vec3 volume_eye;

void vertex() {
	volume_surface = VERTEX + vec3(0.5);
	volume_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz + vec3(0.5);
}

void fragment() {
	bool eye_inside = all(greaterThan(volume_eye, vec3(0.0))) && all(lessThan(volume_eye, vec3(1.0)));
	if (FRONT_FACING == eye_inside) {
		discard;
	}
	vec3 ray = normalize(volume_surface - volume_eye);
	vec3 inverse_ray = vec3(1.0) / (ray + vec3(0.000001));
	vec3 lower = -volume_eye * inverse_ray;
	vec3 upper = (vec3(1.0) - volume_eye) * inverse_ray;
	vec3 entrance = min(lower, upper);
	vec3 exit = max(lower, upper);
	float start = max(0.0, max(max(entrance.x, entrance.y), entrance.z));
	float end = min(min(exit.x, exit.y), exit.z);
	float stride = max(end - start, 0.0) / 24.0;
	vec3 sample_pos = volume_eye + ray * (start + stride * 0.5);
	vec3 step_vector = ray * stride;
	float visibility = 1.0;
	vec3 lighting = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		vec2 cloud = texture(cloud_volume, sample_pos).rg;
		float absorption = 1.0 - exp(-cloud.x * stride * 19.5 * density_scale);
		float opacity = visibility * absorption;
		float bouncing_light = 0.18 + 0.21 * smoothstep(0.08, 0.88, sample_pos.y);
		vec3 color = mix(shadow_color.rgb, sunlit_color.rgb, mix(bouncing_light, 1.0, cloud.y));
		lighting += color * opacity;
		visibility *= 1.0 - absorption;
		sample_pos += step_vector;
		if (visibility < 0.012) {
			break;
		}
	}
	float opacity = 1.0 - visibility;
	ALBEDO = lighting / max(opacity, 0.0001);
	ALPHA = opacity;
}

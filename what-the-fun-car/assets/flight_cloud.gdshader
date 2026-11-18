shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;

uniform float far_distance = 365.0;
uniform vec4 cloud_light : source_color = vec4(1.0, 0.998, 0.97, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.74, 0.83, 0.90, 1.0);
uniform sampler3D bank_pattern : filter_linear, repeat_disable;

varying vec3 cloud_surface;
varying flat vec3 cloud_eye;
varying flat float distance_opacity;

void vertex() {
	cloud_surface = VERTEX;
	cloud_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	distance_opacity = 1.0 - smoothstep(far_distance - 125.0, far_distance, length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD));
}

vec2 cloud_lobe(vec3 eye, vec3 ray, vec3 centre, vec3 radii) {
	vec3 origin = (eye - centre) / radii;
	vec3 direction = normalize(ray / radii);
	float middle = -dot(origin, direction);
	vec3 impact = origin + direction * middle;
	float span = sqrt(max(0.0, 1.0 - dot(impact, impact)));
	float density = max(0.0, span - max(-span, -middle)) * sqrt(span);
	float light = smoothstep(-0.49, 0.48, centre.y + impact.y * radii.y + impact.x * radii.x * -0.32);
	return vec2(density, density * light);
}

void fragment() {
	if (distance_opacity <= 0.0) {
		discard;
	}
	vec3 ray = normalize(cloud_surface - cloud_eye);
	vec2 cloud = cloud_lobe(cloud_eye, ray, vec3(-0.55, -0.16, 0.02), vec3(0.42, 0.36, 0.61));
	cloud += cloud_lobe(cloud_eye, ray, vec3(-0.29, 0.16, -0.14), vec3(0.40, 0.53, 0.51));
	cloud += cloud_lobe(cloud_eye, ray, vec3(0.13, 0.26, -0.08), vec3(0.48, 0.58, 0.52));
	cloud += cloud_lobe(cloud_eye, ray, vec3(0.57, -0.13, 0.02), vec3(0.40, 0.36, 0.57));
	cloud += cloud_lobe(cloud_eye, ray, vec3(0.06, -0.18, 0.36), vec3(0.59, 0.34, 0.49));
	cloud += cloud_lobe(cloud_eye, ray, vec3(-0.22, -0.09, -0.43), vec3(0.60, 0.36, 0.42));
	vec3 closest = cloud_eye + ray * max(-dot(cloud_eye, ray), 0.0);
	float wisps = texture(bank_pattern, closest * 0.5 + 0.5).r - 0.5;
	float light = cloud.y / max(cloud.x, 0.001);
	ALBEDO = mix(cloud_shade.rgb, cloud_light.rgb, clamp(light * 0.81 + 0.15 + 0.27 * wisps, 0.0, 1.0));
	ALPHA = 0.79 * (1.0 - exp(-cloud.x * (0.66 + 0.40 * wisps))) * distance_opacity;
}

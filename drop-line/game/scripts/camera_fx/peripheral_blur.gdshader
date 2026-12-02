shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D scene_image : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float pace : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focus = vec2(0.5, 0.44);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float eye_depth(vec2 uv, mat4 inverse_projection) {
	float depth = textureLod(scene_depth, uv, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth * 2.0 - 1.0;
	#endif
	vec4 view = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 border = abs(uv * 2.0 - 1.0);
	float portrait = 1.0 - smoothstep(0.85, 1.10, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y);
	float clear_width = mix(0.48, 0.60, portrait);
	float periphery = max(smoothstep(clear_width, 0.93, border.x), smoothstep(0.59, 0.99, border.y));
	float depth = eye_depth(uv, INV_PROJECTION_MATRIX);
	float amount = periphery * pace * (1.0 - smoothstep(9.0, 31.0, depth));
	vec3 filtered = vec3(0.0);
	if (amount > 0.012) {
		vec2 pixel = 1.0 / VIEWPORT_SIZE;
		vec2 direction = normalize((uv - focus) / pixel);
		vec2 stride = direction * pixel * amount * mix(1.72, 1.40, portrait);
		float tolerance = 0.08 + depth * 0.039;
		float weight_sum = 1.0;
		filtered = textureLod(scene_image, uv, 0.0).rgb;
		for (int i = -4; i <= 4; i++) {
			if (i != 0) {
				float tap = float(i);
				vec2 sample_uv = clamp(uv + tap * stride, pixel * 0.5, 1.0 - pixel * 0.5);
				float difference = abs(eye_depth(sample_uv, INV_PROJECTION_MATRIX) - depth);
				float weight = exp(-tap * tap * 0.105) * (1.0 - smoothstep(tolerance, tolerance * 2.0, difference));
				filtered += textureLod(scene_image, sample_uv, 0.0).rgb * weight;
				weight_sum += weight;
			}
		}
		filtered /= weight_sum;
	}
	ALBEDO = filtered;
	ALPHA = smoothstep(0.012, 0.30, amount) * 0.88;
}

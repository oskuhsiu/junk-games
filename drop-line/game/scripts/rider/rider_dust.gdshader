shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec4 chalk : source_color = vec4(0.83, 0.79, 0.71, 1.0);
uniform float opacity = 1.0;
uniform bool surface_burst = false;

void vertex() {
	vec3 stretch = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	if (!surface_burst) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * stretch.x, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * stretch.y, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lobe = length(p) + sin(p.x * 13.0 - p.y * 12.0) * 0.063;
	float air = 1.0 - smoothstep(0.09, 0.96, lobe);
	ALBEDO = chalk.rgb * (0.93 + 0.09 * p.y);
	ALPHA = air * air * COLOR.a * opacity;
}

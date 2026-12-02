shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene_image : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 0.24) = 0.0;

void fragment() {
	vec2 centered = SCREEN_UV - 0.5;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 radial = centered * aspect;
	float radius_squared = 4.0 * dot(radial, radial) / dot(aspect, aspect);
	float scale = (1.0 + strength * radius_squared) / (1.0 + strength);
	vec2 source_uv = 0.5 + centered * scale;
	COLOR = vec4(texture(scene_image, source_uv).rgb, 1.0);
}

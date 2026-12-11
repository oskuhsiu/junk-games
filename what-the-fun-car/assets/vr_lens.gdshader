shader_type canvas_item;
render_mode unshaded;

uniform vec2 coefficients;
uniform float eye_aspect = 1.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 radial = centered * vec2(eye_aspect, 1.0) * 2.0;
	float radius_squared = dot(radial, radial);
	float scale = 1.0 + radius_squared * (coefficients.x + coefficients.y * radius_squared);
	vec2 source_uv = centered * scale + vec2(0.5);
	vec2 edge = min(source_uv, vec2(1.0) - source_uv);
	float coverage = smoothstep(0.0, 0.015, min(edge.x, edge.y));
	COLOR = vec4(texture(TEXTURE, clamp(source_uv, vec2(0.0), vec2(1.0))).rgb * coverage, 1.0);
}

shader_type spatial;
render_mode unshaded;

uniform sampler2D cardboard : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 normal;
varying vec3 local;
varying float variation;

void vertex() {
	normal = MODEL_NORMAL_MATRIX * NORMAL;
	local = VERTEX;
	if (NORMAL.y > 0.5) {
		VERTEX.x *= 1.1;
	}
	variation = fract(dot(MODEL_MATRIX[3].xz, vec2(0.83, 0.31)));
}

void fragment() {
	vec2 uv = vec2(local.x + 0.5, 0.5 - local.y);
	if (abs(local.z) < 0.04999) {
		uv.x = local.z + 0.5;
	}
	if (variation > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	vec3 color = texture(cardboard, uv).rgb;
	float light = 0.85 + 0.12 * normal.z - 0.06 * normal.x + 0.10 * variation;
	ALBEDO = normal.y > 0.5 ? vec3(0.185, 0.15, 0.14) : color * light;
}

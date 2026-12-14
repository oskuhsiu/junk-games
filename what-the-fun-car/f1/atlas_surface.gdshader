shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform bool circuit = false;

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float stone_chips = texture(stone, ground * 0.167).r - 0.5;
	float aggregate = texture(stone, ground * 0.064).r - 0.5;
	float patch = texture(stone, ground * 0.0036).r - 0.5;
	vec3 color = tint * (1.0 + stone_chips * 0.48 + aggregate * 0.32 + patch * 0.41);
	if (circuit) {
		float grooves = texture(stone, UV * vec2(0.041, 0.00048)).r;
		float seam = abs(fract(UV.x * 0.25 + 0.5 + aggregate * 0.006) - 0.5);
		float joint = abs(fract((UV.y + sin(UV.x * 0.76) * 0.034 + patch * 0.09) / 43.0) - 0.5);
		float rubber = abs(UV2.x + 0.15 * patch);
		float line = 1.0 - smoothstep(0.3, 2.9, rubber);
		float streak = 1.0 - smoothstep(0.06, 0.45, abs(rubber - 0.85));
		float scuff = texture(stone, UV * vec2(0.015, 0.00016)).r;
		float wear = (0.14 + 0.18 * UV2.y) * (line + streak * 0.84) * (0.6 * grooves + scuff);
		color *= 1.0 - wear + (grooves - 0.5) * 0.16;
		color *= 0.86 + 0.14 * smoothstep(0.0, 0.004 + fwidth(seam), seam);
		color *= 0.86 + 0.14 * smoothstep(0.0, 0.0016 + fwidth(joint), joint);
	}
	ALBEDO = color;
	ROUGHNESS = 0.91 - 0.18 * aggregate;
	SPECULAR = 0.21;
}

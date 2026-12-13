shader_type spatial;
render_mode unshaded;

#include "scuffs.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int level;
uniform ivec2 faces;
uniform bool peephole = false;
varying vec3 normal;
varying vec3 local;
varying vec3 side;
varying float variation;
varying vec4 pattern;

void vertex() {
	normal = MODEL_NORMAL_MATRIX * NORMAL;
	side = NORMAL;
	pattern = placement(MODEL_MATRIX[3].xz);
	local = VERTEX;
	if (NORMAL.y > 0.5) {
		VERTEX.x *= 1.1;
	}
	variation = fract(dot(MODEL_MATRIX[3].xz, vec2(0.83, 0.31)));
}

void fragment() {
	vec2 uv = vec2((abs(side.x) > 0.5 ? local.z : local.x) + 0.5, 0.5 - local.y);
	float rim = 0.0;
	if (peephole && abs(side.z) > 0.5) {
		vec2 offset = local.xy + vec2(0.0, 0.05);
		float edge = length(offset) - 0.12 - 0.008 * cos(atan(offset.y, offset.x) * 17.0);
		if (edge < 0.0) {
			discard;
		}
		rim = 1.0 - smoothstep(0.0, 0.012, edge);
	}
	int tile = side.z < -0.5 ? faces.y : faces.x;
	vec2 cell = vec2(float(tile % 2), float(tile / 2));
	uv = (cell + clamp(uv, vec2(0.012), vec2(0.988))) * 0.5;
	vec3 color = texture(atlas, uv).rgb;
	if (abs(side.z) > 0.5) {
		color = scuffed(color, local.xy, pattern, 0.92);
	}
	float light = 0.85 + 0.12 * normal.z - 0.06 * normal.x + 0.10 * variation;
	if (level > 0) {
		vec3 bump = texture(detail, uv).rgb;
		vec2 tilt = bump.rg * 2.0 - 1.0;
		float roughness = level == 2 ? bump.b : 0.65;
		light += dot(tilt, vec2(-0.22, -0.32));
		light += (1.0 - roughness) * 0.17 * pow(max(0.0, dot(normalize(vec3(tilt, 1.0)), VIEW)), 8.0);
	}
	ALBEDO = normal.y > 0.5 ? vec3(0.185, 0.15, 0.14) : mix(color * light, vec3(1.0, 0.82, 0.52), rim);
}

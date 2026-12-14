shader_type spatial;
render_mode specular_disabled;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
varying vec3 rock;
varying float slope;

void vertex() {
	rock = VERTEX;
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	vec2 cliff = rock.xy + rock.z * vec2(-0.52, 0.66);
	float scree = texture(stone, cliff * vec2(0.0013, 0.0007)).r;
	float ridge = texture(stone, cliff * vec2(0.00024, 0.00012)).r;
	float frost = rock.y + 80.0 * (ridge - 0.5) + 43.0 * scree - slope * 126.0;
	vec3 forest = vec3(0.20, 0.26, 0.18);
	vec3 granite = vec3(0.32, 0.34, 0.43);
	vec3 ground = mix(forest, granite, smoothstep(33.0, 112.0, rock.y + 21.0 * ridge));
	vec3 snow = mix(ground, vec3(0.735, 0.78, 0.85), smoothstep(183.0, 226.0, frost));
	ALBEDO = snow * (0.60 + 0.32 * scree + 0.36 * ridge);
}

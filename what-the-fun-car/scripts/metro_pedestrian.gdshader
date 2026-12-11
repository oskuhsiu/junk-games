shader_type spatial;

uniform sampler2D palette : source_color, filter_nearest, repeat_disable;

varying flat vec3 clothing_color;
varying flat float clothing_roughness;

void vertex() {
	int person = int(INSTANCE_CUSTOM.x);
	int part = int(CUSTOM0.x);
	float swing = (INSTANCE_CUSTOM.y * 256.0 + INSTANCE_CUSTOM.z) / 65536.0 - 1.0;
	float angle = 0.0;
	int color_row = 0;
	if (part < 2) {
		angle = part == 0 ? swing : -swing;
		clothing_roughness = 0.88;
	} else if (part < 5) {
		color_row = 1;
		if (part != 2) {
			angle = part == 3 ? -0.65 * swing : 0.65 * swing;
		}
		clothing_roughness = 0.82;
	} else if (part == 5) {
		color_row = 2;
		clothing_roughness = 0.78;
	} else {
		color_row = 3;
		clothing_roughness = 0.85;
	}
	clothing_color = texelFetch(palette, ivec2(person, color_row), 0).rgb;
	if (part < 5 && part != 2) {
		vec2 rotation = vec2(cos(angle), sin(angle));
		mat2 limb = mat2(rotation, vec2(-rotation.y, rotation.x));
		VERTEX.yz = limb * VERTEX.yz;
		NORMAL.yz = limb * NORMAL.yz;
	}
	VERTEX += CUSTOM0.yzw;
}

void fragment() {
	ALBEDO = clothing_color;
	ROUGHNESS = clothing_roughness;
}

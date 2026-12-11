shader_type spatial;

uniform sampler2D palette : source_color, filter_nearest, repeat_disable;

const float SWING_SCALES[7] = { 1.0, -1.0, 0.0, -0.65, 0.65, 0.0, 0.0 };
const int COLOR_ROWS[7] = { 0, 0, 1, 1, 1, 2, 3 };
const float PART_ROUGHNESS[7] = { 0.88, 0.88, 0.82, 0.82, 0.82, 0.78, 0.85 };

varying flat vec3 clothing_color;
varying flat float clothing_roughness;

void vertex() {
	int person = int(INSTANCE_CUSTOM.x);
	int part = int(CUSTOM0.x);
	float swing = INSTANCE_CUSTOM.y / 256.0 + INSTANCE_CUSTOM.z / 65536.0 - 1.0;
	float angle = SWING_SCALES[part] * swing;
	clothing_roughness = PART_ROUGHNESS[part];
	clothing_color = texelFetch(palette, ivec2(person, COLOR_ROWS[part]), 0).rgb;
	if (angle != 0.0) {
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

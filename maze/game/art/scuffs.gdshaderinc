uniform sampler2D scuffs : source_color, filter_linear_mipmap, repeat_disable;
uniform ivec2 pattern_seed;

vec4 placement(vec2 point) {
	uvec2 grid = uvec2(round(point * 2.0) + 64.0);
	uint key = uint(pattern_seed.x) | (uint(pattern_seed.y) << 16u);
	key ^= grid.x * 0x85ebca6bu + grid.y * 0xc2b2ae35u;
	key = (key ^ (key >> 16u)) * 0x7feb352du;
	key = (key ^ (key >> 15u)) * 0x846ca68bu;
	key ^= key >> 16u;
	uvec4 bytes = uvec4(key, key >> 8u, key >> 16u, key >> 24u) & uvec4(255u);
	return (vec4(bytes) + 0.5) / 256.0;
}

vec3 scuffed(vec3 base, vec2 uv, vec4 pattern, float amount) {
	vec2 cell = floor(vec2(pattern.x, pattern.y) * 4.0);
	float scale = 1.42 + 0.8 * pattern.z;
	vec2 center = fract(pattern.xy * 4.0) - 0.5;
	vec2 shift = center * (1.0 - 0.75 / scale);
	vec2 mark = (uv - shift) * scale;
	mark.x *= pattern.w > 0.5 ? 1.0 : -1.0;
	vec2 coord = (cell + clamp(mark + 0.5, vec2(0.04), vec2(0.96))) * 0.25;
	vec4 pigment = textureGrad(scuffs, coord, dFdx(uv) * scale * 0.25, dFdy(uv) * scale * 0.25);
	float fade = 1.0 - smoothstep(0.37, 0.45, max(abs(mark.x), abs(mark.y)));
	return mix(base, pigment.rgb, fade * amount * pigment.a * (0.58 + fract(pattern.w * 2.0) * 0.42));
}

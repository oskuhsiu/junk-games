shader_type spatial;

varying vec2 weave;
void vertex() {
	weave = vec2(VERTEX.x + VERTEX.z * 0.41, VERTEX.y - VERTEX.z * 0.89) * 128.0;
}

void fragment() {
	vec2 threads = vec2(weave.x + weave.y, weave.x - weave.y);
	float fade = 1.0 - smoothstep(0.45, 1.5, length(fwidth(threads)));
	vec2 cell = floor(threads);
	float under = step(2.0, mod(cell.x + cell.y, 4.0));
	float strand = sin(3.14159 * fract(mix(threads.x, threads.y, under)));
	float pattern = (strand * 0.45 + under * 0.38 - 0.44) * fade;
	ALBEDO = vec3(0.155, 0.165, 0.188) * (1.0 + pattern * 0.64);
	ROUGHNESS = 0.4 + pattern * 0.16;
	METALLIC = 0.24;
}

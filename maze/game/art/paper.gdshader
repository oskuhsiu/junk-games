shader_type spatial;
render_mode unshaded;

#include "scuffs.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 board;

void vertex() {
	board = VERTEX.xz;
	UV *= abs(board) * (2.0 / 3.0);
}

void fragment() {
	vec3 paper = texture(sheet, UV).rgb;
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		vec2 center = floor(board + 0.5);
		paper = scuffed(paper, board - center, placement(center), 0.61);
	}
	ALBEDO = paper;
}

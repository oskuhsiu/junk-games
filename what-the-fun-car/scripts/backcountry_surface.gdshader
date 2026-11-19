shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D road_mask : repeat_disable, filter_linear_mipmap;
uniform bool pine = false;
uniform vec2 yard_center;
uniform float extent = 480.0;
uniform vec4 meadow : source_color = vec4(0.50, 0.63, 0.35, 1.0);
uniform vec4 pine_grass : source_color = vec4(0.29, 0.44, 0.33, 1.0);
uniform vec4 granite : source_color = vec4(0.47, 0.49, 0.48, 1.0);
uniform vec4 snow : source_color = vec4(0.88, 0.93, 0.91, 1.0);
uniform vec4 ochre : source_color = vec4(0.62, 0.43, 0.33, 1.0);
uniform vec4 oxide : source_color = vec4(0.51, 0.31, 0.27, 1.0);
uniform vec4 sandstone : source_color = vec4(0.70, 0.52, 0.39, 1.0);
uniform vec4 shale : source_color = vec4(0.40, 0.32, 0.34, 1.0);
uniform vec4 bitumen : source_color = vec4(0.28, 0.32, 0.33, 1.0);
uniform vec4 gravel : source_color = vec4(0.65, 0.58, 0.43, 1.0);
uniform vec4 haul_road : source_color = vec4(0.42, 0.35, 0.32, 1.0);
uniform vec4 road_dust : source_color = vec4(0.62, 0.48, 0.37, 1.0);
uniform vec4 paint : source_color = vec4(0.76, 0.66, 0.51, 1.0);
varying vec3 terrain_point;
varying float up;

void vertex() {
	terrain_point = VERTEX;
	up = NORMAL.y;
}

void fragment() {
	vec2 p = terrain_point.xz;
	vec4 routes = texture(road_mask, p / (2.0 * extent) + vec2(0.5));
	float height = terrain_point.y;
	float field = 0.5 + 0.24 * sin(p.x * 0.043 + sin(p.y * 0.056)) + 0.24 * sin(p.y * 0.065 + p.x * 0.023);
	float slope = 1.0 - up;
	vec3 land;
	vec3 main_road;
	vec3 trail;
	if (pine) {
		land = mix(meadow.rgb, pine_grass.rgb, clamp(field * 0.65 + smoothstep(24.0, 82.0, height) * 0.48, 0.0, 1.0));
		land = mix(land, granite.rgb, smoothstep(0.04, 0.27, slope + 0.04 * field));
		land = mix(land, snow.rgb, smoothstep(83.0, 101.0, height + field * 10.0 - slope * 52.0));
		float center = (routes.b - 0.5) * 22.0;
		float line = 1.0 - smoothstep(0.10, 0.18 + min(0.12, fwidth(center)), abs(center));
		float dash = smoothstep(0.40, 0.60, routes.a) * smoothstep(0.75, 0.86, routes.r);
		main_road = mix(bitumen.rgb, paint.rgb, line * dash * 0.77);
		trail = gravel.rgb;
	} else {
		float bedding = height * 0.27 + sin(p.x * 0.022 + 0.7 * sin(p.y * 0.036)) + 0.67 * sin(p.y * 0.032);
		float seam = 0.5 + 0.5 * sin(bedding);
		float resolved = 1.0 - smoothstep(0.35, 2.1, fwidth(bedding));
		vec3 layers = mix(oxide.rgb, shale.rgb, (0.27 + 0.63 * resolved * smoothstep(0.40, 0.83, seam)) * (0.64 + field * 0.36));
		layers = mix(layers, sandstone.rgb, 0.25 * resolved * (1.0 - smoothstep(0.1, 0.48, seam)));
		land = mix(ochre.rgb, sandstone.rgb, field * 0.62);
		land = mix(land, layers, smoothstep(0.006, 0.08, slope));
		float rut = 1.0 - smoothstep(0.013, 0.060, abs(routes.r - 0.60));
		main_road = mix(haul_road.rgb, road_dust.rgb, 0.15 + rut * 0.18);
		trail = mix(haul_road.rgb, oxide.rgb, 0.37);
	}
	float grit = fract(sin(dot(floor(p * 7.0), vec2(33.381, 19.371))) * 17362.61) - 0.5;
	float detail = (1.0 - smoothstep(0.05, 0.23, length(fwidth(p)))) * grit;
	vec3 shoulder = pine ? gravel.rgb : road_dust.rgb;
	land = mix(land, shoulder, smoothstep(0.04, 0.18, max(routes.r, routes.g)));
	vec2 pad = abs(p - yard_center) - vec2(20.0, 8.0);
	float yard = 1.0 - smoothstep(0.0, 1.25, max(pad.x, pad.y) - field * 0.65);
	land = mix(land, shoulder, yard);
	land = mix(land, trail, smoothstep(0.24, 0.37, routes.g));
	land = mix(land, main_road, smoothstep(0.23, 0.31, routes.r));
	ALBEDO = land * (0.98 + field * 0.04 + detail * 0.035);
	ROUGHNESS = 0.96;
}

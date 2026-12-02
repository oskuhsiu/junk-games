extends Node3D

const SKY_SHADER := preload("res://scripts/world/shaders/sky.gdshader")
const CLOUD_SHADER := preload("res://scripts/world/shaders/clouds.gdshader")
const COURSE := preload("res://scripts/world/course.gd")
const SUN_VECTOR := Vector3(0.44, 0.83, 0.38)
const CLOUD_GRID := Vector3i(60, 32, 48)

const CLOUD_BANKS := [
	[Vector3(-211, 655, -275), Vector3(180, 59, 140), 0],
	[Vector3(-497, 539, -579), Vector3(315, 97, 244), 1],
	[Vector3(-819, 590, -1030), Vector3(390, 113, 263), 0],
	[Vector3(945, 358, -742), Vector3(303, 81, 251), 1],
	[Vector3(-302, 378, -1160), Vector3(215, 71, 184), 1],
	[Vector3(1102, 274, -1431), Vector3(437, 91, 277), 0],
	[Vector3(-648, 229, -1625), Vector3(245, 74, 207), 0],
	[Vector3(479, 150, -1952), Vector3(313, 72, 273), 1],
	[Vector3(541, 121, -822), Vector3(572, 23, 245), 2],
	[Vector3(647, 136, -1273), Vector3(625, 24, 249), 2],
	[Vector3(455, 107, -1567), Vector3(544, 21, 239), 2],
	[Vector3(-1330, 1035, -2280), Vector3(790, 228, 510), 1],
	[Vector3(-2010, 1220, -3880), Vector3(1030, 320, 640), 0],
	[Vector3(-2790, 976, -3550), Vector3(730, 205, 480), 1],
	[Vector3(550, 1029, -2720), Vector3(680, 216, 430), 0],
	[Vector3(1710, 1171, -3880), Vector3(1080, 305, 650), 1],
	[Vector3(-2960, 688, -4780), Vector3(1040, 227, 565), 0],
	[Vector3(-705, 933, -5030), Vector3(930, 221, 490), 1],
	[Vector3(-1970, 1470, -690), Vector3(790, 332, 514), 0],
	[Vector3(-2220, 1040, 1490), Vector3(910, 272, 560), 1],
	[Vector3(1890, 1260, 920), Vector3(950, 310, 625), 1],
	[Vector3(-595, 3220, -850), Vector3(605, 115, 376), 0],
	[Vector3(752, 2910, -1750), Vector3(690, 108, 486), 2],
	[Vector3(-1200, 2460, -3090), Vector3(885, 130, 675), 1],
	[Vector3(1040, 1750, -5350), Vector3(746, 124, 525), 1],
	[Vector3(-650, 1020, -7960), Vector3(635, 83, 505), 2],
	[Vector3(-1140, 365, -10190), Vector3(684, 97, 562), 0],
]

const CLOUD_LOBES := [
	[Vector3(-0.01, -0.12, 0.02), Vector3(0.40, 0.21, 0.335)],
	[Vector3(-0.25, -0.04, 0.05), Vector3(0.165, 0.21, 0.225)],
	[Vector3(-0.14, 0.10, -0.06), Vector3(0.20, 0.25, 0.245)],
	[Vector3(0.068, 0.17, 0.03), Vector3(0.205, 0.27, 0.305)],
	[Vector3(0.23, 0.01, -0.027), Vector3(0.195, 0.24, 0.245)],
	[Vector3(0.315, -0.14, 0.02), Vector3(0.14, 0.16, 0.176)],
	[Vector3(0.016, -0.05, 0.25), Vector3(0.24, 0.175, 0.17)],
	[Vector3(0.12, -0.033, -0.235), Vector3(0.255, 0.19, 0.172)],
]

var _banks: Node3D
var _daylight: Environment
var _drift_time := 0.0


func _ready() -> void:
	_build_daylight()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_build_cloud_banks()


func _process(delta: float) -> void:
	_drift_time += delta
	_banks.position = Vector3(35.0 * sin(_drift_time * 0.016), 2.8 * sin(_drift_time * 0.027), -35.0 * sin(_drift_time * 0.012))
	var elevation := smoothstep(300.0, 3400.0, COURSE.climate_altitude(get_viewport().get_camera_3d().global_position.y))
	_daylight.fog_depth_begin = lerpf(580.0, 1100.0, elevation)
	_daylight.fog_density = lerpf(0.44, 0.30, elevation)


func _build_daylight() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("sun_direction", SUN_VECTOR.normalized())
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = sky_material

	var daylight := Environment.new()
	daylight.background_mode = Environment.BG_SKY
	daylight.sky = sky
	daylight.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	daylight.ambient_light_color = Color(0.69, 0.82, 1.0)
	daylight.ambient_light_energy = 0.44
	daylight.fog_enabled = true
	daylight.fog_mode = Environment.FOG_MODE_DEPTH
	daylight.fog_depth_begin = 580.0
	daylight.fog_depth_end = 15600.0
	daylight.fog_depth_curve = 1.28
	daylight.fog_density = 0.44
	daylight.fog_light_color = Color(0.43, 0.66, 0.81)
	daylight.fog_sky_affect = 0.0
	_daylight = daylight

	var world_environment := WorldEnvironment.new()
	world_environment.name = "CoastalDaylight"
	world_environment.environment = daylight
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(-SUN_VECTOR.normalized())
	sun.light_color = Color(1.0, 0.946, 0.835)
	sun.light_energy = 1.21
	sun.light_specular = 0.65
	sun.shadow_enabled = true
	sun.shadow_bias = 0.037
	sun.shadow_normal_bias = 0.57
	sun.shadow_blur = 0.56
	sun.directional_shadow_max_distance = 176.0
	sun.directional_shadow_split_1 = 0.075
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	add_child(sun)


func _build_cloud_banks() -> void:
	_banks = Node3D.new()
	_banks.name = "DriftingCumulus"
	add_child(_banks)
	var cloud_box := BoxMesh.new()
	cloud_box.size = Vector3.ONE
	var materials: Array[ShaderMaterial] = []
	for seed_value in [419, 873]:
		var material := ShaderMaterial.new()
		material.shader = CLOUD_SHADER
		material.set_shader_parameter("cloud_volume", _bake_cloud_volume(seed_value))
		materials.append(material)
	var mist := materials[1].duplicate() as ShaderMaterial
	mist.set_shader_parameter("density_scale", 0.21)
	mist.set_shader_parameter("shadow_color", Color("#a4becb"))
	mist.set_shader_parameter("sunlit_color", Color("#e0e9e3"))
	materials.append(mist)

	for bank: Array in CLOUD_BANKS:
		var cloud := MeshInstance3D.new()
		cloud.mesh = cloud_box
		cloud.material_override = materials[bank[2]]
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.position = bank[0]
		cloud.position.y += maxf(cloud.position.y - COURSE.COAST_ALTITUDE, 0.0) * (COURSE.ELEVATION_STRETCH - 1.0)
		cloud.scale = bank[1]
		_banks.add_child(cloud)


func _bake_cloud_volume(seed_value: int) -> ImageTexture3D:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var cloud_noise := FastNoiseLite.new()
	cloud_noise.seed = seed_value
	cloud_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cloud_noise.frequency = 1.0
	cloud_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	cloud_noise.fractal_octaves = 4
	cloud_noise.fractal_gain = 0.53
	cloud_noise.fractal_lacunarity = 2.18
	var centers := PackedVector3Array()
	var reciprocal_radii := PackedVector3Array()
	for lobe: Array in CLOUD_LOBES:
		var jitter := Vector3(
			random.randf_range(-0.046, 0.046),
			random.randf_range(-0.058, 0.038),
			random.randf_range(-0.043, 0.043)
		)
		var center: Vector3 = lobe[0] + jitter
		var radii: Vector3 = lobe[1] * random.randf_range(0.87, 1.09)
		centers.append(center)
		reciprocal_radii.append(Vector3.ONE / radii)

	var slice_size := CLOUD_GRID.x * CLOUD_GRID.y
	var density := PackedByteArray()
	density.resize(slice_size * CLOUD_GRID.z)
	var grid_extent := Vector3(CLOUD_GRID - Vector3i.ONE)
	for z in CLOUD_GRID.z:
		for y in CLOUD_GRID.y:
			for x in CLOUD_GRID.x:
				var point := Vector3(x, y, z) / grid_extent - Vector3.ONE * 0.5
				var shape := -1.0
				for lobe in centers.size():
					var stretched := (point - centers[lobe]) * reciprocal_radii[lobe]
					var bulge := 1.0 - stretched.length_squared()
					var blend := maxf(0.18 - absf(shape - bulge), 0.0) / 0.18
					shape = maxf(shape, bulge) + blend * blend * 0.045
				var turbulence := cloud_noise.get_noise_3dv(point * Vector3(8.1, 3.5, 6.6))
				var boundary := 0.5 - maxf(maxf(absf(point.x), absf(point.y)), absf(point.z))
				var weight := smoothstep(-0.04, 0.44, shape + 0.67 * turbulence)
				weight *= smoothstep(0.005, 0.062, boundary)
				density[z * slice_size + y * CLOUD_GRID.x + x] = roundi(weight * 255.0)

	var sun_step := Vector3(0.49, 1.78, 0.52)
	var slices: Array[Image] = []
	for z in CLOUD_GRID.z:
		var pixels := PackedByteArray()
		pixels.resize(slice_size * 2)
		for y in CLOUD_GRID.y:
			for x in CLOUD_GRID.x:
				var pixel := y * CLOUD_GRID.x + x
				var weight := density[z * slice_size + pixel]
				pixels[pixel * 2] = weight
				if weight == 0:
					continue
				var optical_depth := 0.0
				var sample_origin := Vector3(x, y, z)
				for step_index in range(1, 15):
					var sample_point := Vector3i((sample_origin + sun_step * float(step_index)).round())
					if sample_point.x >= CLOUD_GRID.x or sample_point.y >= CLOUD_GRID.y or sample_point.z >= CLOUD_GRID.z:
						break
					var sample_index := sample_point.z * slice_size + sample_point.y * CLOUD_GRID.x + sample_point.x
					optical_depth += float(density[sample_index]) / 255.0
				pixels[pixel * 2 + 1] = roundi(exp(-0.37 * optical_depth) * 255.0)
		slices.append(Image.create_from_data(CLOUD_GRID.x, CLOUD_GRID.y, false, Image.FORMAT_RG8, pixels))
	var texture := ImageTexture3D.new()
	var error := texture.create(Image.FORMAT_RG8, CLOUD_GRID.x, CLOUD_GRID.y, CLOUD_GRID.z, false, slices)
	assert(error == OK, "The cloud volume could not be created")
	return texture

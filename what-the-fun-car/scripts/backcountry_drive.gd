extends "res://scripts/port_alder.gd"

const BackcountryScenery = preload("res://scripts/backcountry_scenery.gd")
const LandSurface = preload("res://scripts/backcountry_surface.gdshader")
const GRID_STEP := 6
const HALF_CELLS := 80
const HALF_EXTENT := GRID_STEP * HALF_CELLS
const GRID_SIZE := HALF_CELLS * 2 + 1
const ROAD_TEXTURE_SIZE := 1024
const COPPER_SPAWN := Vector2(-256, 216)
const PINE_SPAWN := Vector2(-104, 232)
const COPPER_RIM := [
	Vector2(-256, 30), Vector2(-256, -110), Vector2(-220, -184), Vector2(-147, -232),
	Vector2(-68, -253), Vector2(68, -253), Vector2(159, -222), Vector2(221, -170),
	Vector2(246, -98), Vector2(246, -10), Vector2(246, 89), Vector2(207, 158),
	Vector2(115, 222), Vector2(23, 254), Vector2(-219, 254), Vector2(-256, 242),
	Vector2(-256, 168)
]
const COPPER_CUT := [
	Vector2(-256, 30), Vector2(-193, 30), Vector2(-155, 51), Vector2(-117, 91),
	Vector2(-72, 91), Vector2(-13, 20), Vector2(57, -23), Vector2(163, -23),
	Vector2(205, -10), Vector2(246, -10)
]
const PINE_SUMMIT := [
	Vector2(-104, 78), Vector2(-104, 42), Vector2(-169, 12), Vector2(-225, -31),
	Vector2(-239, -78), Vector2(-214, -109), Vector2(-146, -143), Vector2(-69, -207),
	Vector2(7, -243), Vector2(83, -229), Vector2(151, -169), Vector2(232, -144),
	Vector2(265, -119), Vector2(273, -83), Vector2(251, -48), Vector2(166, -21),
	Vector2(138, 7), Vector2(148, 29), Vector2(182, 58), Vector2(177, 88),
	Vector2(131, 119), Vector2(108, 171), Vector2(54, 220), Vector2(-37, 266),
	Vector2(-86, 272), Vector2(-104, 250), Vector2(-104, 198)
]
const PINE_MEADOW := [
	Vector2(-104, 78), Vector2(-65, 78), Vector2(-24, 62), Vector2(17, 23),
	Vector2(35, -27), Vector2(74, -59), Vector2(128, -73), Vector2(179, -108),
	Vector2(232, -144)
]

const MEADOW_FLAGS := {1: -4.9, 3: 4.4, 5: -4.8, 7: 5.1}

var pine := false
var _paths: Array = []
var _segments_near: Dictionary = {}
var _heights := PackedFloat32Array()


func _ready() -> void:
	road_width = 16.0
	_paths = [
		_rounded_path(PINE_SUMMIT if pine else COPPER_RIM, true),
		_rounded_path(PINE_MEADOW if pine else COPPER_CUT, false)
	]
	var mask := _road_mask()
	_build_land(mask)
	BackcountryScenery.new().build_destination(self)
	var cargo: Array[Dictionary] = []
	var spawn_point := PINE_SPAWN if pine else COPPER_SPAWN
	cargo.append({"kind": "cone", "point": spawn_point + Vector2(8, -48), "yaw": 0.0})
	var groups := [
		[Vector2(-115, 133), "crate", "sign"], [Vector2(-227, -47), "tire", "cone"],
		[Vector2(222, -157), "crate", "drum"], [Vector2(121, -64), "sign", "crate"],
		[Vector2(154, 38), "drum", "cone"]
	] if pine else [
		[Vector2(-243, 117), "drum", "crate"], [Vector2(-153, -239), "cone", "tire"],
		[Vector2(233, -15), "drum", "cone"], [Vector2(-86, 82), "crate", "drum"],
		[Vector2(83, 246), "tire", "cone"]
	]
	for group: Array in groups:
		var hint: Vector2 = group[0]
		var nearest := _nearest_road(hint)
		var road_center := Vector2(nearest.x, nearest.z)
		var side := (hint - road_center).normalized()
		var shoulder := road_center + side * (hint.distance_to(road_center) - nearest.y + 2.4)
		for i in range(3):
			cargo.append({"kind": group[1 + i % 2], "point": shoulder + side.orthogonal() * (i - 1) * 1.9, "yaw": 0.48 * i})
	_build_road_objects(cargo)


func destination_lines() -> Array:
	return _paths


func destination_shore() -> Array:
	return [Vector2(-457, -385), Vector2(-395, -455), Vector2(375, -455), Vector2(455, -381),
		Vector2(455, 373), Vector2(381, 456), Vector2(-384, 456), Vector2(-457, 382)]


func destination_bounds() -> Rect2:
	return Rect2(-HALF_EXTENT, -HALF_EXTENT, 2 * HALF_EXTENT, 2 * HALF_EXTENT)


func district_at(point: Vector2) -> String:
	if pine:
		if point.y > 145 and point.x < 52:
			return "Trailhead"
		if point.x > 112 and point.y < 18:
			return "High Pass"
		if point.y < -110 or point.x < -126:
			return "Spruce Ridge"
		return "Wildflower Meadow"
	if point.x < -194 and point.y > 70:
		return "Scale House"
	if point.y < -140 or point.x > 178:
		return "Upper Bench"
	if point.y > 154:
		return "Haul Road"
	return "Quarry Floor"


func get_spawn_transform() -> Transform3D:
	var point := PINE_SPAWN if pine else COPPER_SPAWN
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(point.x, ground_height(point) + 0.76, point.y))


func get_airfield_spawn_transform() -> Transform3D:
	return get_spawn_transform()


func ground_height(point: Vector2) -> float:
	var grid := (point + Vector2.ONE * HALF_EXTENT) / GRID_STEP
	var x := clampi(floori(grid.x), 0, GRID_SIZE - 2)
	var z := clampi(floori(grid.y), 0, GRID_SIZE - 2)
	var u := clampf(grid.x - x, 0, 1)
	var v := clampf(grid.y - z, 0, 1)
	var i := z * GRID_SIZE + x
	if u + v < 1:
		return _heights[i] * (1.0 - u - v) + _heights[i + 1] * u + _heights[i + GRID_SIZE] * v
	return _heights[i + GRID_SIZE + 1] * (u + v - 1.0) + _heights[i + 1] * (1.0 - v) + _heights[i + GRID_SIZE] * (1.0 - u)


func _rounded_path(waypoints: Array, loop: bool) -> PackedVector2Array:
	var path := PackedVector2Array()
	var branch := PINE_MEADOW if pine else COPPER_CUT
	for i in range(waypoints.size()):
		var point: Vector2 = waypoints[i]
		if point == branch[0] or point == branch[-1]:
			path.append(point)
			continue
		var incoming: Vector2 = waypoints[posmod(i - 1, waypoints.size())] - point
		var outgoing: Vector2 = waypoints[(i + 1) % waypoints.size()] - point
		var trim := minf(28.0, minf(incoming.length(), outgoing.length()) * 0.38)
		var a := point + incoming.normalized() * trim
		var b := point + outgoing.normalized() * trim
		for j in range(5):
			var t := j * 0.25
			path.append(a.lerp(point, t).lerp(point.lerp(b, t), t))
	if loop:
		path.append(path[0])
	return path


func _road_mask() -> Image:
	var pixels := PackedByteArray()
	pixels.resize(ROAD_TEXTURE_SIZE * ROAD_TEXTURE_SIZE * 4)
	var scale_factor := ROAD_TEXTURE_SIZE / float(HALF_EXTENT * 2)
	for route in range(_paths.size()):
		var path: PackedVector2Array = _paths[route]
		var width := 8.0 if route == 0 else 5.5
		var station := 0.0
		for i in range(path.size() - 1):
			var a := path[i]
			var b := path[i + 1]
			var extent := Rect2(a, Vector2.ZERO).expand(b).grow(45.0)
			var low := Vector2i((extent.position / 64.0).floor())
			var high := Vector2i((extent.end / 64.0).floor())
			for z in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var cell := Vector2i(x, z)
					if not _segments_near.has(cell):
						_segments_near[cell] = []
					_segments_near[cell].append([a, b, width])
			var start := (a + Vector2.ONE * HALF_EXTENT) * scale_factor - Vector2.ONE * 0.5
			var end := (b + Vector2.ONE * HALF_EXTENT) * scale_factor - Vector2.ONE * 0.5
			var line := end - start
			var inverse := 1.0 / line.length_squared()
			var direction := line.normalized()
			var length_m := a.distance_to(b)
			var brush := (width + 3.0) * scale_factor
			var bounds := Rect2(start, Vector2.ZERO).expand(end).grow(brush)
			for z in range(floori(bounds.position.y), ceili(bounds.end.y) + 1):
				for x in range(floori(bounds.position.x), ceili(bounds.end.x) + 1):
					var delta := Vector2(x, z) - start
					var t := clampf(delta.dot(line) * inverse, 0.0, 1.0)
					var distance := (delta - line * t).length()
					var index := (z * ROAD_TEXTURE_SIZE + x) * 4 + route
					var intensity := roundi(255.0 * maxf(0.0, 1.0 - distance / brush))
					if intensity <= pixels[index]:
						continue
					pixels[index] = intensity
					if pine and route == 0:
						pixels[index + 2] = roundi(127.5 * (1.0 + clampf(direction.cross(delta) / brush, -1, 1)))
						pixels[index + 3] = roundi(127.5 + 127.5 * sin((station + t * length_m) * TAU / 12.0))
			station += length_m
	var image := Image.create_from_data(ROAD_TEXTURE_SIZE, ROAD_TEXTURE_SIZE, false, Image.FORMAT_RGBA8, pixels)
	image.generate_mipmaps()
	return image


func _nearest_road(point: Vector2) -> Vector3:
	var nearest := Vector3(point.x, 50.0, point.y)
	for segment: Array in _segments_near.get(Vector2i((point / 64.0).floor()), []):
		var closest := Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1])
		var distance := point.distance_to(closest) - float(segment[2])
		if distance < nearest.y:
			nearest = Vector3(closest.x, distance, closest.y)
	return nearest


func shoulder_distance(point: Vector2) -> float:
	return _nearest_road(point).y


func _land_elevation(point: Vector2, natural: float) -> float:
	var x := point.x
	var z := point.y
	var ridgeline := maxf(absf(x) + 18.0 * sin(z / 29.0), absf(z) + 14.0 * sin(x / 24.0))
	var rim := smoothstep(315.0, 444.0, ridgeline)
	if pine:
		var crest := 49.0 * exp(-pow((x - 202.0) / 133.0, 2) - pow((z + 127.0) / 153.0, 2))
		var ridge := 17.0 * exp(-pow((x + 169.0) / 136.0, 2) - pow((z + 45.0) / 157.0, 2))
		var peak := 52.0 * exp(-pow((x + 121.0) / 53.0, 2) - pow((z + 87.0) / 65.0, 2))
		var foothills := 2.2 * sin(x / 27.0) * cos(z / 33.0) + 1.3 * sin((x - z) / 18.0)
		var skyline := 90.0 + 33.0 * sin(x / 39.0 + z / 55.0) + 21.0 * cos(x / 27.0 - z / 32.0)
		return 8.0 + 15.0 * smoothstep(195.0, -75.0, z) + crest + ridge + natural * (peak + foothills) + rim * skyline
	var radius := Vector2(x / 246.0, z / 194.0).length() + 0.045 * sin(x / 39.0 + z / 63.0)
	var benches := 0.0
	for level: float in [0.49, 0.74, 0.98]:
		benches += 7.6 * smoothstep(level - 0.045, level + 0.045, radius)
	var haul_ramp := 23.0 * smoothstep(0.36, 1.15, radius)
	var spoil := 14.0 * exp(-pow((x - 93.0) / 46.0, 2) - pow((z - 84.0) / 55.0, 2))
	var mesa := Vector2((x + 128.0) / 51.0, (z + 71.0) / 36.0).length() + 0.06 * sin(z / 7.0)
	var bluff := 10.0 * (1.0 - smoothstep(0.69, 1.24, mesa)) + 16.0 * (1.0 - smoothstep(0.51, 0.72, mesa))
	var ledge := smoothstep(306.0, 340.0, ridgeline) * 15.0 + smoothstep(348.0, 368.0, ridgeline) * 19.0
	var skyline := 13.0 + 5.0 * sin(x / 70.0 - z / 48.0)
	var butte := _mesa_cap(point, Vector2(-228, -370), Vector2(73, 68)) * 54.0
	butte += _mesa_cap(point, Vector2(48, -376), Vector2(103, 83)) * 71.0
	butte += _mesa_cap(point, Vector2(365, -156), Vector2(53, 94)) * 53.0
	butte += _mesa_cap(point, Vector2(-376, 87), Vector2(64, 106)) * 48.0
	var kicker := 2.7 * exp(-pow((x - 79.0) / 14.0, 2) - pow((z + 23.0) / 13.0, 2))
	return 5.0 + 16.0 * smoothstep(182.0, -72.0, z) + lerpf(haul_ramp, benches + spoil + bluff, natural) + kicker + ledge + rim * skyline + butte


func _mesa_cap(point: Vector2, center: Vector2, footprint: Vector2) -> float:
	var extent := ((point - center) / footprint).abs()
	var edge := maxf(extent.x + 0.24 * extent.y, extent.y + 0.29 * extent.x)
	edge += 0.053 * sin(point.x / 13.0 + point.y / 22.0)
	return 0.28 * (1.0 - smoothstep(0.8, 1.3, edge)) + 0.72 * (1.0 - smoothstep(0.62, 0.88, edge))


func _build_land(mask: Image) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	points.resize(GRID_SIZE * GRID_SIZE)
	normals.resize(points.size())
	_heights.resize(points.size())
	var yard := Vector2(-89, 130) if pine else Vector2(-241, 110)
	var yard_height := _land_elevation(yard, 0.0)
	var branch := PINE_MEADOW if pine else COPPER_CUT
	for z in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var point := Vector2(x * GRID_STEP - HALF_EXTENT, z * GRID_STEP - HALF_EXTENT)
			var i := z * GRID_SIZE + x
			var edge := (point - yard).abs() - Vector2(28, 12)
			var blend := smoothstep(0.0, 17.0, maxf(edge.x, edge.y))
			var nearest := _nearest_road(point)
			var height := _land_elevation(point, smoothstep(6.0, 34.0, nearest.y))
			if nearest.y < 15.0:
				var roadbed := _land_elevation(Vector2(nearest.x, nearest.z), 0.0)
				var junction := minf(point.distance_to(branch[0]), point.distance_to(branch[-1]))
				var graded := smoothstep(11.0, 27.0, junction) * (1.0 - smoothstep(-1.0, 15.0, nearest.y))
				height = lerpf(height, roadbed, graded)
			_heights[i] = lerpf(yard_height, height, blend)
			points[i] = Vector3(point.x, _heights[i], point.y)
	for z in range(GRID_SIZE):
		for x in range(GRID_SIZE):
			var i := z * GRID_SIZE + x
			var dx := points[i + mini(1, GRID_SIZE - 1 - x)] - points[i - mini(x, 1)]
			var dz := points[i + GRID_SIZE * mini(1, GRID_SIZE - 1 - z)] - points[i - GRID_SIZE * mini(z, 1)]
			normals[i] = dz.cross(dx).normalized()
			if x < GRID_SIZE - 1 and z < GRID_SIZE - 1:
				triangles.append_array(PackedInt32Array([i, i + 1, i + GRID_SIZE, i + 1, i + GRID_SIZE + 1, i + GRID_SIZE]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var land := MeshInstance3D.new()
	land.name = "PinePassTerrain" if pine else "CopperBasinTerrain"
	land.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = LandSurface
	material.set_shader_parameter("road_mask", ImageTexture.create_from_image(mask))
	material.set_shader_parameter("pine", pine)
	material.set_shader_parameter("yard_center", yard)
	material.set_shader_parameter("extent", float(HALF_EXTENT))
	land.material_override = material
	add_child(land)
	var shape := HeightMapShape3D.new()
	shape.map_width = GRID_SIZE
	shape.map_depth = GRID_SIZE
	var samples := _heights.duplicate()
	for i in samples.size():
		samples[i] /= GRID_STEP
	shape.map_data = samples
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.scale = Vector3.ONE * GRID_STEP
	var body := StaticBody3D.new()
	body.add_to_group(&"driving_terrain")
	body.add_child(collider)
	land.add_child(body)

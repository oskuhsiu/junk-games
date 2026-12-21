extends Node3D

const CLOUD_SHADER = preload("res://assets/flight_cloud.gdshader")
const GRID_WIDTH := 8
const GRID_DEPTH := 6
const LANDMARK_DISTANCE := 365.0
const CHASE_CAMERA_MARGIN := 18.0
const CLOUD_OFFSET_MARGIN := 30.0
const GRID_REACH := Vector3i(3, 4, 3)
const GRID_CAPACITY := (2 * GRID_REACH.x + 1) * (2 * GRID_REACH.y + 1) * (2 * GRID_REACH.z + 1)
const STREAM_DISTANCE_SQUARED := (LANDMARK_DISTANCE + CHASE_CAMERA_MARGIN + CLOUD_OFFSET_MARGIN) ** 2
const APPROACH_CLOUDS := [
	[Vector3(-15.0, 39.0, 112.0), Vector3(41.0, 20.0, 28.0), 0.14],
	[Vector3(-83.0, 54.0, 53.0), Vector3(29.0, 16.0, 21.0), -0.47],
	[Vector3(29.0, 80.0, -35.0), Vector3(49.0, 24.0, 28.0), 0.22]
]
const APPROACH_BEACONS := [
	Vector3(-45.0, 38.0, 151.0), Vector3(-22.0, 38.0, 113.0), Vector3(29.0, 60.0, 12.0)
]

var _clouds: MultiMesh
var _beacons: MultiMesh
var _cell := Vector3i(-9999, -9999, -9999)
var _random := RandomNumberGenerator.new()
var _bounds: Rect2
var _cell_size: Vector3
var _grid_origin: Vector3


func configure(bounds: Rect2, altitude: float) -> void:
	_bounds = bounds
	_cell_size = Vector3(bounds.size.x / GRID_WIDTH, 96.0, bounds.size.y / GRID_DEPTH)
	_grid_origin = Vector3(bounds.position.x, altitude, bounds.position.y)


func _ready() -> void:
	var volume := BoxMesh.new()
	volume.size = Vector3(2.0, 2.0, 2.0)
	var cloud_material := ShaderMaterial.new()
	cloud_material.shader = CLOUD_SHADER
	cloud_material.set_shader_parameter("far_distance", LANDMARK_DISTANCE)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.19
	noise.fractal_octaves = 3
	var pattern := NoiseTexture3D.new()
	pattern.width = 32
	pattern.height = 32
	pattern.depth = 32
	pattern.noise = noise
	cloud_material.set_shader_parameter("bank_pattern", pattern)
	volume.material = cloud_material
	_clouds = _add_batch("CloudBanks", volume, GRID_CAPACITY + APPROACH_CLOUDS.size())
	_beacons = _add_batch("BeaconBalloons", _make_beacon(), GRID_CAPACITY + APPROACH_BEACONS.size())


func update_near(pilot_position: Vector3) -> void:
	var grid_position := (pilot_position - _grid_origin) / _cell_size
	var cell := Vector3i(grid_position.floor())
	if cell == _cell:
		return
	_cell = cell
	var middle := _grid_origin + (Vector3(cell) + Vector3.ONE * 0.5) * _cell_size
	var cloud_count := 0
	var beacon_count := 0
	for layer in range(maxi(cell.y - GRID_REACH.y, 0), cell.y + GRID_REACH.y + 1):
		for column in range(cell.x - GRID_REACH.x, cell.x + GRID_REACH.x + 1):
			for row in range(cell.z - GRID_REACH.z, cell.z + GRID_REACH.z + 1):
				var grid := Vector3(column, layer, row)
				var seed_cell := Vector3i(posmod(column, GRID_WIDTH), layer, posmod(row, GRID_DEPTH))
				_random.seed = hash(seed_cell) + 20261118
				var jitter := Vector3(_random.randf(), _random.randf(), _random.randf())
				var centre := _grid_origin + (grid + Vector3.ONE * 0.09 + jitter * 0.82) * _cell_size
				var to_cell := ((centre - middle).abs() - _cell_size * 0.5).max(Vector3.ZERO)
				if to_cell.length_squared() > STREAM_DISTANCE_SQUARED:
					continue
				if seed_cell == Vector3i(3, 0, 3):
					continue
				var yaw := Basis(Vector3.UP, _random.randf_range(-PI, PI))
				var scale := _random.randf_range(0.95, 1.5)
				_beacons.set_instance_transform(beacon_count, Transform3D(yaw.scaled_local(Vector3.ONE * scale), centre))
				beacon_count += 1
				if _random.randf() < 0.32 or centre.y < 32.0:
					continue
				var cloud_scale := Vector3(_random.randf_range(25.0, 50.0), _random.randf_range(13.0, 26.0), _random.randf_range(21.0, 34.0))
				centre += yaw.x * _random.randf_range(14.0, 26.0) + Vector3.UP * _random.randf_range(-2.0, 14.0)
				_clouds.set_instance_transform(cloud_count, Transform3D(yaw.scaled_local(cloud_scale), centre))
				cloud_count += 1
	for cloud in APPROACH_CLOUDS:
		var shape := Basis(Vector3.UP, cloud[2]).scaled_local(cloud[1])
		var position: Vector3 = cloud[0] + Vector3.UP * _grid_origin.y
		_clouds.set_instance_transform(cloud_count, Transform3D(shape, _wrap_near(position, middle)))
		cloud_count += 1
	for beacon: Vector3 in APPROACH_BEACONS:
		var position := beacon + Vector3.UP * _grid_origin.y
		_beacons.set_instance_transform(beacon_count, Transform3D(Basis.IDENTITY, _wrap_near(position, middle)))
		beacon_count += 1
	_clouds.visible_instance_count = cloud_count
	_beacons.visible_instance_count = beacon_count


func _wrap_near(landmark: Vector3, middle: Vector3) -> Vector3:
	var offset := landmark - middle
	return landmark + Vector3(
		-roundf(offset.x / _bounds.size.x) * _bounds.size.x,
		0.0,
		-roundf(offset.z / _bounds.size.y) * _bounds.size.y
	)


func _add_batch(batch_name: String, mesh: Mesh, count: int) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = count
	instances.visible_instance_count = 0
	var batch := MultiMeshInstance3D.new()
	batch.name = batch_name
	batch.multimesh = instances
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return instances


func _make_beacon() -> ArrayMesh:
	var fabric := StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.roughness = 0.88
	fabric.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	fabric.distance_fade_min_distance = LANDMARK_DISTANCE
	fabric.distance_fade_max_distance = LANDMARK_DISTANCE - 45.0
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(fabric)
	var orange := Color("ef6c40")
	var ivory := Color("fff1ce")
	var navy := Color("355b64")
	var profile := [
		Vector2(-2.25, 0.72), Vector2(-1.82, 1.64), Vector2(-0.86, 2.53),
		Vector2(0.32, 3.09), Vector2(1.42, 3.31), Vector2(2.34, 3.21),
		Vector2(3.35, 2.84), Vector2(4.16, 2.13), Vector2(4.74, 1.02), Vector2(4.91, 0.11)
	]
	var bands := [navy, orange, orange, ivory, ivory, orange, orange, ivory, navy]
	for index in profile.size() - 1:
		var lower: Vector2 = profile[index]
		var upper: Vector2 = profile[index + 1]
		var segment := _cylinder(upper.y, lower.y, upper.x - lower.x)
		segment.cap_top = index == profile.size() - 2
		segment.cap_bottom = index == 0
		_add_beacon_part(builder, segment, Transform3D(Basis.IDENTITY, Vector3.UP * ((upper.x + lower.x) * 0.5)), bands[index])
	for anchor in [Vector3(1.45, 0.0, 0.0), Vector3(0.0, 0.0, 1.45), Vector3(-1.45, 0.0, 0.0), Vector3(0.0, 0.0, -1.45)]:
		var top: Vector3 = anchor + Vector3.DOWN * 1.92
		var bottom: Vector3 = anchor * 0.44 + Vector3.DOWN * 3.74
		var axis := top - bottom
		var rigging := _cylinder(0.055, 0.055, axis.length())
		var orientation := Basis(Quaternion(Vector3.UP, axis.normalized()))
		_add_beacon_part(builder, rigging, Transform3D(orientation, (top + bottom) * 0.5), navy)
	_add_beacon_part(builder, _cylinder(0.77, 0.91, 0.34), Transform3D(Basis.IDENTITY, Vector3.DOWN * 3.75), navy)
	_add_beacon_part(builder, _cylinder(0.91, 0.68, 0.37), Transform3D(Basis.IDENTITY, Vector3.DOWN * 4.80), navy)
	builder.index()
	var beacon := builder.commit()
	var lamp := _cylinder(0.77, 0.77, 0.85)
	var lens := fabric.duplicate() as StandardMaterial3D
	lens.vertex_color_use_as_albedo = false
	lens.albedo_color = Color("ffca66")
	lens.emission_enabled = true
	lens.emission = Color("ffad3f")
	lens.emission_energy_multiplier = 0.6
	var lamp_transform := Transform3D(Basis.IDENTITY, Vector3.DOWN * 4.25)
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(lens)
	_add_beacon_part(builder, lamp, lamp_transform, Color.WHITE)
	builder.index()
	return builder.commit(beacon)


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 12
	cylinder.rings = 0
	return cylinder


func _add_beacon_part(builder: SurfaceTool, part: CylinderMesh, pose: Transform3D, color: Color) -> void:
	var arrays := part.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	builder.set_color(color)
	for index in indices:
		builder.set_normal(pose.basis * normals[index])
		builder.add_vertex(pose * vertices[index])

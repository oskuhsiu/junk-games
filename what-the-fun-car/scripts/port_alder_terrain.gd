extends RefCounted

const STEP := 4
const CHUNK := 32
const FLOOR_Y := -5.24
const BACKING_DEPTH := 0.08

var _solid_owner: int
var _cutout: Rect2
var _sample: Callable
var _relief_areas: Array[Rect2]
var _heights: Dictionary[Vector2i, float] = {}
var _relief: Dictionary[Vector2i, bool] = {}


func _init(sample: Callable, relief_areas: Array[Rect2]) -> void:
	_sample = sample
	_relief_areas = relief_areas


func _height(vertex: Vector2i) -> float:
	var height: Variant = _heights.get(vertex)
	if height == null:
		height = _sample.call(Vector2(vertex))
		_heights[vertex] = height
	return height


func height_at(point: Vector2) -> float:
	var base := Vector2i((point / STEP).floor()) * STEP
	var local := (point - Vector2(base)) / STEP
	var a := _height(base)
	var b := _height(base + Vector2i(STEP, 0))
	var c := _height(base + Vector2i(STEP, STEP))
	var d := _height(base + Vector2i(0, STEP))
	if local.x >= local.y:
		return a + (b - a) * local.x + (c - b) * local.y
	return a + (c - d) * local.x + (d - a) * local.y


func _has_relief(chunk: Vector2i) -> bool:
	if _relief.has(chunk):
		return _relief[chunk]
	var first := chunk * CHUNK
	var bounds := Rect2(Vector2(first), Vector2.ONE * CHUNK)
	var samples_needed := bounds.intersects(_cutout, true)
	for area in _relief_areas:
		samples_needed = samples_needed or bounds.intersects(area, true)
	if samples_needed:
		for z in range(0, CHUNK + 1, STEP):
			for x in range(0, CHUNK + 1, STEP):
				if _height(first + Vector2i(x, z)) != 0.0:
					_relief[chunk] = true
					return true
	_relief[chunk] = false
	return false


func add_flat_ground(shore: PackedVector2Array, depression: Rect2, body: StaticBody3D, top: float) -> void:
	_solid_owner = body.create_shape_owner(body)
	var first := (depression.position / CHUNK).floor() * CHUNK
	var end := (depression.end / CHUNK).ceil() * CHUNK
	_cutout = Rect2(first, end - first)
	var east := end.x
	for point in shore:
		east = maxf(east, point.x)
	var strip := PackedVector2Array([first, Vector2(east + 1.0, first.y), Vector2(east + 1.0, end.y), Vector2(first.x, end.y)])
	var slabs := Geometry2D.clip_polygons(shore, strip)
	slabs.append_array(_clip_rect(shore, Rect2(end.x, first.y, east + 1.0 - end.x, end.y - first.y)))
	for slab in slabs:
		var solid := CollisionPolygon3D.new()
		solid.depth = top - FLOOR_Y
		solid.polygon = slab
		solid.rotation.x = PI * 0.5
		solid.position.y = (top + FLOOR_Y) * 0.5
		body.add_child(solid)


func add_driving_surface(shore: PackedVector2Array, body: StaticBody3D, top: float) -> void:
	var area := _bounds(shore)
	var first := Vector2i((area.position / STEP).floor())
	var end := Vector2i((area.end / STEP).ceil())
	var field := HeightMapShape3D.new()
	field.map_width = end.y - first.y + 1
	field.map_depth = end.x - first.x + 1
	var heights := PackedFloat32Array()
	heights.resize(field.map_width * field.map_depth)
	heights.fill(NAN)
	for vertex: Vector2i in _heights.keys():
		if _heights[vertex] == 0.0 and not _cutout.has_point(Vector2(vertex)):
			continue
		for z in range(-2, 3):
			for x in range(-2, 3):
				var point := vertex + Vector2i(x, z) * STEP
				var grid := point / STEP
				if grid.x < first.x or grid.x > end.x or grid.y < first.y or grid.y > end.y:
					continue
				var slot := (grid.x - first.x) * field.map_width + end.y - grid.y
				if is_nan(heights[slot]) and Geometry2D.is_point_in_polygon(Vector2(point), shore):
					heights[slot] = (_height(point) + top) / STEP
	field.map_data = heights
	var collider := CollisionShape3D.new()
	collider.shape = field
	collider.rotation.y = PI * 0.5
	collider.scale = Vector3.ONE * STEP
	collider.position = Vector3(first.x + end.x, 0, first.y + end.y) * (STEP * 0.5)
	body.add_child(collider)


func project(polygon: PackedVector2Array, offset: float, vertices: PackedVector3Array, normals: PackedVector3Array, body: StaticBody3D = null) -> void:
	var bounds := _bounds(polygon)
	var first := Vector2i((bounds.position / CHUNK).floor())
	var end := Vector2i((bounds.end / CHUNK).ceil())
	if end - first == Vector2i.ONE and not _has_relief(first):
		_emit(polygon, offset, vertices, normals, body)
		return
	for z in range(first.y, end.y):
		var x := first.x
		while x < end.x:
			var start := x
			var relief := _has_relief(Vector2i(x, z))
			x += 1
			while not relief and x < end.x and not _has_relief(Vector2i(x, z)) and x * CHUNK != _cutout.position.x and x * CHUNK != _cutout.end.x:
				x += 1
			var rect := Rect2(start * CHUNK, z * CHUNK, (x - start) * CHUNK, CHUNK)
			for clipped in _clip_rect(polygon, rect):
				if relief:
					_project_cells(clipped, offset, vertices, normals, body)
				else:
					_emit(clipped, offset, vertices, normals, body)


func _project_cells(polygon: PackedVector2Array, offset: float, vertices: PackedVector3Array, normals: PackedVector3Array, body: StaticBody3D) -> void:
	var elevations: Dictionary[Vector2, float] = {}
	var bounds := _bounds(polygon)
	var first := Vector2i((bounds.position / STEP).floor()) * STEP
	for z in range(first.y, ceili(bounds.end.y), STEP):
		for x in range(first.x, ceili(bounds.end.x), STEP):
			var base := Vector2i(x, z)
			var twist := _height(base) + _height(base + Vector2i(STEP, STEP)) - _height(base + Vector2i(STEP, 0)) - _height(base + Vector2i(0, STEP))
			for clipped in _clip_rect(polygon, Rect2(x, z, STEP, STEP)):
				if absf(twist) < 0.00001:
					_emit(clipped, offset, vertices, normals, body, elevations)
				else:
					var a := Vector2(base)
					var c := a + Vector2(STEP, STEP)
					for corner in [a + Vector2(STEP, 0), a + Vector2(0, STEP)]:
						for half in Geometry2D.intersect_polygons(clipped, PackedVector2Array([a, corner, c])):
							_emit(half, offset, vertices, normals, body, elevations)


func _bounds(polygon: PackedVector2Array) -> Rect2:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	return bounds


func _clip_rect(polygon: PackedVector2Array, rect: Rect2) -> Array[PackedVector2Array]:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	return Geometry2D.intersect_polygons(polygon, corners)


func _emit(polygon: PackedVector2Array, offset: float, vertices: PackedVector3Array, normals: PackedVector3Array, body: StaticBody3D, elevations: Variant = null) -> void:
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return
	var top := PackedVector3Array()
	var needs_solid := _cutout.has_point((polygon[0] + polygon[1] + polygon[2]) / 3.0)
	if elevations == null:
		for point in polygon:
			top.append(Vector3(point.x, offset, point.y))
	else:
		for point in polygon:
			var elevation := _projected_height(point, elevations)
			needs_solid = needs_solid or not is_zero_approx(elevation)
			top.append(Vector3(point.x, elevation + offset, point.y))
	for index in range(0, indices.size(), 3):
		var a := top[indices[index]]
		var b := top[indices[index + 1]]
		var c := top[indices[index + 2]]
		var normal := (c - a).cross(b - a).normalized()
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)
	if body == null or not needs_solid:
		return
	for convex in Geometry2D.decompose_polygon_in_convex(polygon):
		var hull_points := PackedVector3Array()
		for point in convex:
			var elevation := 0.0 if elevations == null else _projected_height(point, elevations)
			hull_points.append(Vector3(point.x, elevation + offset - BACKING_DEPTH, point.y))
			hull_points.append(Vector3(point.x, FLOOR_Y, point.y))
		var solid := ConvexPolygonShape3D.new()
		solid.margin = 0.0
		solid.points = hull_points
		body.shape_owner_add_shape(_solid_owner, solid)


func _projected_height(point: Vector2, elevations: Dictionary[Vector2, float]) -> float:
	var elevation: Variant = elevations.get(point)
	if elevation == null:
		elevation = height_at(point)
		elevations[point] = elevation
	return elevation

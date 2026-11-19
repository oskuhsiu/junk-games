extends RefCounted

const STEP := 4
const CHUNK := 32
const FLOOR_Y := -5.24

var _solid_owner: int
var _cutout: Rect2
var _sample: Callable
var _heights: Dictionary[Vector2i, float] = {}
var _relief: Dictionary[Vector2i, bool] = {}


func _init(sample: Callable) -> void:
	_sample = sample


func _height(vertex: Vector2i) -> float:
	if not _heights.has(vertex):
		_heights[vertex] = _sample.call(Vector2(vertex))
	return _heights[vertex]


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
	if not _relief.has(chunk):
		var raised := false
		for z in range(0, CHUNK + 1, STEP):
			for x in range(0, CHUNK + 1, STEP):
				if _height(chunk * CHUNK + Vector2i(x, z)) != 0.0:
					raised = true
					break
			if raised:
				break
		_relief[chunk] = raised
	return _relief[chunk]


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
	var bounds := _bounds(polygon)
	var first := Vector2i((bounds.position / STEP).floor()) * STEP
	for z in range(first.y, ceili(bounds.end.y), STEP):
		for x in range(first.x, ceili(bounds.end.x), STEP):
			var base := Vector2i(x, z)
			var twist := _height(base) + _height(base + Vector2i(STEP, STEP)) - _height(base + Vector2i(STEP, 0)) - _height(base + Vector2i(0, STEP))
			for clipped in _clip_rect(polygon, Rect2(x, z, STEP, STEP)):
				if absf(twist) < 0.00001:
					_emit(clipped, offset, vertices, normals, body)
				else:
					var a := Vector2(base)
					var c := a + Vector2(STEP, STEP)
					for corner in [a + Vector2(STEP, 0), a + Vector2(0, STEP)]:
						for half in Geometry2D.intersect_polygons(clipped, PackedVector2Array([a, corner, c])):
							_emit(half, offset, vertices, normals, body)


func _bounds(polygon: PackedVector2Array) -> Rect2:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	return bounds


func _clip_rect(polygon: PackedVector2Array, rect: Rect2) -> Array[PackedVector2Array]:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	return Geometry2D.intersect_polygons(polygon, corners)


func _emit(polygon: PackedVector2Array, offset: float, vertices: PackedVector3Array, normals: PackedVector3Array, body: StaticBody3D) -> void:
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return
	var top := PackedVector3Array()
	var needs_solid := _cutout.has_point((polygon[0] + polygon[1] + polygon[2]) / 3.0)
	for point in polygon:
		var elevation := height_at(point)
		needs_solid = needs_solid or not is_zero_approx(elevation)
		top.append(Vector3(point.x, elevation + offset, point.y))
	for index in range(0, indices.size(), 3):
		var a := top[indices[index]]
		var b := top[indices[index + 1]]
		var c := top[indices[index + 2]]
		var normal := (c - a).cross(b - a).normalized()
		vertices.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
	if body == null or not needs_solid:
		return
	for convex in Geometry2D.decompose_polygon_in_convex(polygon):
		var hull_points := PackedVector3Array()
		for point in convex:
			hull_points.append(Vector3(point.x, height_at(point) + offset, point.y))
			hull_points.append(Vector3(point.x, FLOOR_Y, point.y))
		var solid := ConvexPolygonShape3D.new()
		solid.margin = 0.0
		solid.points = hull_points
		body.shape_owner_add_shape(_solid_owner, solid)

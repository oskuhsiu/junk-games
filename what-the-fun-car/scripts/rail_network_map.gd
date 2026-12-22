extends Control

const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const INK := Color("152d35")
const CREAM := Color("faedce")
const TEAL := Color("a6d7c4")
const GOLD := Color("ffd38a")
const CORAL := Color("ff916d")

var network: RefCounted
var detailed := false
var world_lines: Array[PackedVector2Array] = []
var projected_lines: Array[PackedVector2Array] = []
var point_positions := PackedVector2Array()
var station_positions := PackedVector2Array()
var crossing_positions := PackedVector2Array()
var crossing_states: Array = []
var bounds := Rect2()
var projection_scale := 1.0
var projection_origin := Vector2.ZERO
var current_edge := 0
var next_edge := -1
var point_id := -1
var train_position := Vector2.ZERO
var train_forward := Vector2.UP
var next_station_id := ""
var _markers := PackedVector2Array()
var _segments: Array[Dictionary] = []
var _portals := PackedVector2Array()
var _panel := StyleBoxFlat.new()
var _has_drawn := false
var _drawn_edge := -2
var _drawn_next_edge := -2
var _drawn_point_id := -2
var _drawn_position := Vector2.INF
var _drawn_forward := Vector2.ZERO
var _drawn_station_id := ""
var _drawn_crossing_mask := -1

func _ready() -> void:
	_panel.bg_color = Color(0.055, 0.13, 0.16, 0.94)
	_panel.border_color = Color("7d9b8e")
	_panel.set_border_width_all(1)
	_panel.set_corner_radius_all(5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_project_lines)

func setup(source: RefCounted, states: Array = []) -> void:
	network = source
	crossing_states = states
	world_lines.clear()
	_segments.clear()
	var start: Vector3 = network.curves[0].sample_baked(0.0)
	bounds = Rect2(Vector2(start.x, start.z), Vector2.ZERO)
	for edge in network.curves.size():
		var curve: Curve3D = network.curves[edge]
		var line := _sample(curve, 0.0, curve.get_baked_length())
		world_lines.append(line)
		for point: Vector2 in line:
			bounds = bounds.expand(point)
		if edge == network.METRO_EDGE:
			_segments.append({"edge": edge, "line": _sample(curve, 0.0, network.PORTAL_IN), "first": 0.0, "last": network.PORTAL_IN, "underground": false})
			_segments.append({"edge": edge, "line": _sample(curve, network.PORTAL_IN, network.PORTAL_OUT), "first": network.PORTAL_IN, "last": network.PORTAL_OUT, "underground": true})
			_segments.append({"edge": edge, "line": _sample(curve, network.PORTAL_OUT, curve.get_baked_length()), "first": network.PORTAL_OUT, "last": curve.get_baked_length(), "underground": false})
		else:
			_segments.append({"edge": edge, "line": line, "first": 0.0, "last": curve.get_baked_length(), "underground": false})
	_project_lines()

func _sample(curve: Curve3D, first: float, last: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var steps := maxi(2, ceili((last - first) / 6.0))
	for index in steps + 1:
		var point := curve.sample_baked(lerpf(first, last, float(index) / steps))
		result.append(Vector2(point.x, point.z))
	return result

func _project_lines() -> void:
	if world_lines.is_empty():
		return
	var padding := 40.0 if detailed else 17.0
	var available := size - Vector2.ONE * padding * 2.0
	projection_scale = minf(available.x / maxf(1.0, bounds.size.x), available.y / maxf(1.0, bounds.size.y))
	projection_origin = size * 0.5 - bounds.get_center() * projection_scale
	projected_lines.clear()
	for line in world_lines:
		projected_lines.append(_project_line(line))
	var shuttle: bool = not network.shuttle_id.is_empty()
	var route: Dictionary = network.shuttle_definition(network.shuttle_id) if shuttle else {}
	var tunnel_line := PackedVector2Array()
	for segment in _segments:
		var line := _project_line(segment.line)
		segment.projected = _dash_points(line) if segment.underground else line
		if segment.underground:
			tunnel_line = line
		segment.highlight = PackedVector2Array()
		if shuttle and segment.edge in route.edges:
			var start = network.station_for_id(route.stops.front())
			var finish = network.station_for_id(route.stops.back())
			var first: float = maxf(segment.first, start.stop_m) if segment.edge == start.edge else segment.first
			var last: float = minf(segment.last, finish.stop_m) if segment.edge == finish.edge else segment.last
			if last > first:
				segment.highlight = _project_line(_sample(network.curves[segment.edge], first, last), segment.underground)
	point_positions.clear()
	for index in network.selected.size():
		var world: Vector3 = network.junction_position(index)
		point_positions.append(map_point(Vector2(world.x, world.z)))
	station_positions.clear()
	for station in network.stations:
		var frame: Transform3D = network.edge_frame(station.edge, station.stop_m)
		var point := map_point(Vector2(frame.origin.x, frame.origin.z))
		station_positions.append(point)
	_portals.clear()
	if not network.is_single_line:
		for metres: float in [network.PORTAL_IN, network.PORTAL_OUT]:
			var frame: Transform3D = network.edge_frame(network.METRO_EDGE, metres)
			_portals.append(map_point(Vector2(frame.origin.x, frame.origin.z)))
	_markers.clear()
	for index in station_positions.size():
		var point := station_positions[index]
		var label_point := point + Vector2(0, -15)
		if detailed:
			for attempt in 64:
				var angle := float(attempt % 8) * TAU / 8.0
				var candidate := point + Vector2(cos(angle), sin(angle)) * (20.0 + 14.0 * floorf(attempt / 8.0))
				var clear := Rect2(Vector2(14, 14), size - Vector2(28, 28)).has_point(candidate)
				for other: Vector2 in _markers:
					clear = clear and other.distance_to(candidate) >= 29.0
				for other: Vector2 in station_positions:
					clear = clear and other.distance_to(candidate) >= 18.0
				for portal: Vector2 in _portals:
					clear = clear and portal.distance_to(candidate) >= 21.0
				if clear:
					for point_index in range(1, tunnel_line.size()):
						var nearest := Geometry2D.get_closest_point_to_segment(candidate, tunnel_line[point_index - 1], tunnel_line[point_index])
						if nearest.distance_to(candidate) < 15.0:
							clear = false
							break
				if not clear:
					continue
				label_point = candidate
				break
		_markers.append(label_point)
	crossing_positions.clear()
	for crossing in network.crossings:
		var frame: Transform3D = network.edge_frame(crossing.edge, crossing.distance_m)
		crossing_positions.append(map_point(Vector2(frame.origin.x, frame.origin.z)))
	_has_drawn = false
	queue_redraw()


func sync_state(edge: int, branch_edge: int, active_point: int, pos: Vector2, forward: Vector2, station_id: String, redraw: bool) -> void:
	current_edge = edge
	next_edge = branch_edge
	point_id = active_point
	train_position = pos
	train_forward = forward
	next_station_id = station_id
	if not redraw:
		return
	var crossing_mask := 0
	for index in mini(crossing_positions.size(), crossing_states.size()):
		var state: Dictionary = crossing_states[index]
		if state.phase == Crossings.Phase.WARNING or state.phase == Crossings.Phase.CLOSED:
			crossing_mask |= (1 if fmod(state.clock, 0.72) < 0.36 else 2) << (index * 2)
	if not _has_drawn or current_edge != _drawn_edge or next_edge != _drawn_next_edge or point_id != _drawn_point_id or next_station_id != _drawn_station_id or crossing_mask != _drawn_crossing_mask or train_position.distance_squared_to(_drawn_position) > 0.25 or train_forward.dot(_drawn_forward) < 0.999:
		_has_drawn = true
		_drawn_edge = current_edge
		_drawn_next_edge = next_edge
		_drawn_point_id = point_id
		_drawn_station_id = next_station_id
		_drawn_crossing_mask = crossing_mask
		_drawn_position = train_position
		_drawn_forward = train_forward
		queue_redraw()

func map_point(point: Vector2) -> Vector2:
	return projection_origin + point * projection_scale

func _draw() -> void:
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	if network == null:
		return
	var shuttle: bool = not network.shuttle_id.is_empty()
	var stops: Array = network.shuttle_definition(network.shuttle_id).stops if shuttle else []
	for segment in _segments:
		var color := TEAL if segment.edge == current_edge else Color("778986")
		_draw_segment(segment.projected, segment.underground, color, 1.7)
		if shuttle:
			_draw_segment(segment.highlight, segment.underground, GOLD, 3.5)
		elif segment.edge == next_edge:
			_draw_segment(segment.projected, segment.underground, GOLD, 3.5)
	for index in point_positions.size():
		draw_circle(point_positions[index], 3.5 if index == point_id else 2.0, GOLD if index == point_id else CREAM)
	for index in crossing_positions.size():
		var point := crossing_positions[index]
		var tint := Color("a68f7a")
		if index < crossing_states.size():
			var state: Dictionary = crossing_states[index]
			if state.phase in [Crossings.Phase.WARNING, Crossings.Phase.CLOSED]:
				tint = CORAL if fmod(state.clock, 0.72) < 0.36 else GOLD
		draw_line(point - Vector2(2, 2), point + Vector2(2, 2), tint, 1.5, true)
	var font := AppLocale.body_font() if detailed else null
	for index in station_positions.size():
		var point := station_positions[index]
		var station = network.stations[index]
		var endpoint: bool = shuttle and (station.id == stops.front() or station.id == stops.back())
		var tint := CORAL if endpoint else (GOLD if station.id == next_station_id else CREAM)
		draw_rect(Rect2(point - Vector2(4, 4), Vector2(8, 8)), INK)
		draw_circle(point, 3.0, tint)
		if detailed:
			var marker := _markers[index]
			draw_line(point, marker, tint, 1.0, true)
			draw_circle(marker, 12.0, INK)
			draw_arc(marker, 12.0, 0.0, TAU, 24, tint, 1.0, true)
			var caption := str(index + 1)
			var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, marker + Vector2(-width * 0.5, 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
	for point in _portals:
		draw_circle(point, 5.0 if detailed else 3.0, INK)
		draw_arc(point, 5.0 if detailed else 3.0, PI, TAU, 12, TEAL, 2.0, true)
	var marker := map_point(train_position)
	var side := train_forward.orthogonal()
	draw_circle(marker, 7.0, INK)
	draw_colored_polygon(PackedVector2Array([marker + train_forward * 9, marker - train_forward * 5 + side * 5, marker - train_forward * 3, marker - train_forward * 5 - side * 5]), CORAL)

func _project_line(world_line: PackedVector2Array, underground := false) -> PackedVector2Array:
	var line := PackedVector2Array()
	for point in world_line:
		line.append(map_point(point))
	return _dash_points(line) if underground else line

func _draw_segment(line: PackedVector2Array, underground: bool, color: Color, width: float) -> void:
	if line.size() >= 2:
		if underground:
			draw_multiline(line, color, width, true)
		else:
			draw_polyline(line, color, width, true)

func _dash_points(line: PackedVector2Array) -> PackedVector2Array:
	var pairs := PackedVector2Array()
	var remaining := 6.0
	var drawing := true
	for index in range(1, line.size()):
		var from := line[index - 1]
		var segment := line[index] - from
		var length := segment.length()
		var distance := 0.0
		while distance < length:
			var step := minf(remaining, length - distance)
			if drawing:
				pairs.append(from + segment * (distance / length))
				pairs.append(from + segment * ((distance + step) / length))
			distance += step
			remaining -= step
			if remaining < 0.001:
				drawing = not drawing
				remaining = 6.0 if drawing else 4.0
	return pairs

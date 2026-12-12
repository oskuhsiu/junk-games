extends Node3D

enum Mode { OFF, SCENT, SECTION, FULL }
enum Turn { NONE, LEFT, RIGHT, BACK }
signal arrived

const BOARD := preload("res://board.gd")
const RING := preload("res://art/hints/ring.svg")
const PAW := preload("res://art/hints/paw.svg")
const DASH := preload("res://art/hints/dash.svg")
const SCENT := preload("res://art/hints/scent.svg")
const CRUMB := preload("res://art/hints/crumb.svg")
const ORIGIN := Vector2i(6, 4)

var mode := Mode.OFF
var cell := MazeLayout.START
var destination := MazeLayout.GOAL
var path: Array[Vector2i] = []
var toward: Dictionary[Vector2i, Vector2i] = {}
var layout: MazeLayout
var _first: Array[Sprite3D] = []
var _segments: Dictionary[Vector2i, Array] = {}

func prepare(maze: MazeLayout, target := MazeLayout.GOAL, origin := MazeLayout.START) -> void:
	clear()
	layout = maze
	cell = origin
	destination = target
	toward.clear()
	toward[target] = target
	var queue: Array[Vector2i] = [target]
	var i := 0
	while i < queue.size():
		var current := queue[i]
		i += 1
		for next: Vector2i in layout.openings[current]:
			if not toward.has(next):
				toward[next] = current
				queue.append(next)

func clear() -> void:
	mode = Mode.OFF
	path.clear()
	_first.clear()
	_segments.clear()
	for piece in get_children():
		piece.free()

func select(request: Mode, position_3d: Vector3) -> void:
	clear()
	mode = request
	if mode == Mode.OFF:
		return
	_trace()
	if mode == Mode.SECTION and not path.is_empty() and path.back() != destination:
		var ring := BOARD.sticker(self, RING, 0.86, 1)
		ring.position = _center(path.back()) + Vector3.UP * 0.001
	_lead(position_3d)

func _trace() -> void:
	path.clear()
	var next := cell
	while next != destination:
		next = toward[next]
		path.append(next)
		if mode == Mode.SCENT or (mode == Mode.SECTION and layout.openings[next].size() >= 3):
			break
	_draw_path()

func update_cell(position_3d: Vector3) -> void:
	var local := Vector2(position_3d.x, position_3d.z) + Vector2(ORIGIN)
	var next := Vector2i((local + Vector2.ONE * 0.5).floor())
	if absf(local.x - cell.x) <= 0.5:
		next.x = cell.x
	if absf(local.y - cell.y) <= 0.5:
		next.y = cell.y
	if cell != next:
		if mode == Mode.FULL and not path.is_empty():
			var direction := path[0] - cell
			var opening := _opening()
			for piece in _first:
				piece.position = opening
				piece.rotation = Vector3(-PI / 2, atan2(-direction.x, -direction.y), 0)
		cell = next
		if mode == Mode.SCENT:
			clear()
		elif mode == Mode.SECTION:
			if path.is_empty() or cell != path[0]:
				clear()
			elif path.size() == 1 and cell != destination:
				clear()
				arrived.emit()
			else:
				_trace()
		elif mode == Mode.FULL:
			_trace()
	if mode != Mode.OFF:
		_lead(position_3d)

func _center(at: Vector2i) -> Vector3:
	var point := at - ORIGIN
	return Vector3(point.x, 0.002, point.y)

func _opening() -> Vector3:
	if path.is_empty():
		return _center(destination)
	return (_center(cell) + _center(path[0])) * 0.5

func _draw_path() -> void:
	if mode == Mode.SCENT:
		for size in [0.10, 0.17]:
			_first.append(BOARD.sticker(self, CRUMB, size, BOARD.PAPER))
		var aroma := BOARD.sticker(self, SCENT, 0.10, BOARD.EYE)
		aroma.rotation = Vector3.ZERO
		aroma.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_first.append(aroma)
		return
	_first.clear()
	for source in _segments:
		var visible_here := source == cell or path.has(source)
		if _segments[source][0].visible != visible_here:
			for piece: Sprite3D in _segments[source]:
				piece.visible = visible_here
	var previous := cell
	for i in path.size():
		var next := path[i]
		if not _segments.has(previous):
			var pieces: Array[Sprite3D] = []
			var end := _center(next)
			var start := _center(previous)
			var outgoing := path[i + 1] - next if i + 1 < path.size() else next - previous
			for layer in [BOARD.PAPER, BOARD.EYE]:
				var texture := DASH if layer == BOARD.PAPER else PAW
				var piece := BOARD.sticker(self, texture, 0.30, layer)
				piece.position = (start + end) * 0.5
				piece.rotate_y(atan2(start.x - end.x, start.z - end.z))
				var follower := BOARD.sticker(self, texture, 0.30, layer)
				follower.position = end
				follower.rotate_y(atan2(-outgoing.x, -outgoing.y))
				pieces.append(piece)
				pieces.append(follower)
			_segments[previous] = pieces
		if previous == cell:
			_first.append(_segments[previous][0])
			_first.append(_segments[previous][2])
		previous = next

func _lead(position_3d: Vector3) -> void:
	var target := _opening()
	var start := Vector3(position_3d.x, target.y, position_3d.z)
	if mode == Mode.SCENT:
		_first[0].position = start.lerp(target, 0.55)
		_first[1].position = target
		var distance := minf(start.distance_to(target), 0.65)
		_first[2].position = target + Vector3.UP * (0.445 - distance * 0.21)
		_first[2].scale = Vector3.ONE * distance * 1.5
	elif not path.is_empty():
		for piece in _first:
			piece.position = start.lerp(target, 0.8)
			piece.rotation.y = atan2(start.x - target.x, start.z - target.z)

func turn(eye: Camera3D) -> Turn:
	if mode == Mode.OFF:
		return Turn.NONE
	var half := Vector3.ZERO
	if not path.is_empty():
		var step := path[0] - cell
		half = Vector3(-step.y, 0, step.x) * 0.25
	var center := eye.to_local(_opening())
	var side := eye.global_basis.inverse() * half
	var width := tan(deg_to_rad(eye.fov) * 0.5)
	var low := -1.0
	var high := 1.0
	for sign_x: float in [-1.0, 1.0]:
		var offset := center.z * width + sign_x * center.x
		var slope := side.z * width + sign_x * side.x
		if is_zero_approx(slope):
			if offset > 0:
				low = 2.0
		elif slope > 0:
			high = minf(high, -offset / slope)
		else:
			low = maxf(low, -offset / slope)
	if low <= high:
		return Turn.NONE
	if absf(center.x) < 0.0001:
		return Turn.BACK
	return Turn.LEFT if center.x < 0 else Turn.RIGHT

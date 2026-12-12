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
	for piece in get_children():
		piece.free()

func select(request: Mode, position_3d: Vector3) -> void:
	clear()
	mode = request
	if mode == Mode.OFF:
		return
	var next := cell
	while next != destination:
		next = toward[next]
		path.append(next)
		if mode == Mode.SCENT or (mode == Mode.SECTION and layout.openings[next].size() >= 3):
			break
	_draw_path()
	_lead(position_3d)

func update_cell(position_3d: Vector3) -> void:
	var local := Vector2(position_3d.x, position_3d.z) + Vector2(ORIGIN)
	var next := Vector2i((local + Vector2.ONE * 0.5).floor())
	if absf(local.x - cell.x) <= 0.5:
		next.x = cell.x
	if absf(local.y - cell.y) <= 0.5:
		next.y = cell.y
	if cell != next:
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
				select(mode, position_3d)
		elif mode == Mode.FULL:
			select(mode, position_3d)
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
	var previous := cell
	for i in path.size():
		var next := path[i]
		var end := _center(next)
		var start := _center(previous)
		for layer in [BOARD.PAPER, BOARD.EYE]:
			var piece := BOARD.sticker(self, DASH if layer == BOARD.PAPER else PAW, 0.30, layer)
			piece.position = (start + end) * 0.5
			piece.rotate_y(atan2(start.x - end.x, start.z - end.z))
			if previous == cell:
				_first.append(piece)
			var follower := piece.duplicate() as Sprite3D
			follower.position = end
			if i + 1 < path.size():
				var outgoing := path[i + 1] - next
				follower.rotation = Vector3(-PI / 2, atan2(-outgoing.x, -outgoing.y), 0)
			add_child(follower)
		previous = next
	if mode == Mode.SECTION and previous != destination:
		var ring := BOARD.sticker(self, RING, 0.86, 1)
		ring.position = _center(previous) + Vector3.UP * 0.001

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

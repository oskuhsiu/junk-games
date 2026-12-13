class_name MazeLayout
extends RefCounted

const PLAN := """
+---+---+---+---+---+---+---+---+---+---+---+---+---+
|                           |                   | G |
+   +   +---+---+---+---+   +   +---+---+---+   +   +
|   |                   |   |           |   |   |   |
+---+---+---+---+---+---+   +---+---+   +   +   +   +
|       |                             C |       |   |
+   +   +   +---+   +   +---+---+---+   +---+   +   +
|   |   |       |   |               |   |       |   |
+   +   +---+---+   +---+---+---+---+   +---+---+   +
|   |   |                 B         |               |
+   +---+   +   +---+---+   +   +   +---+   +---+---+
|           |           |   |   |   |       |       |
+---+---+---+---+---+---+   +---+   +   +---+---+   +
|                           |       |           |   |
+   +---+---+   +---+   +   +   +---+---+---+   +   +
|           |   |       |   |   |           |   |   |
+---+---+---+   +---+---+   +---+---+---+   +   +   +
| S           A         |                   |       |
+---+---+---+---+---+---+---+---+---+---+---+---+---+
"""

enum Tier { TUTORIAL, EASY, STANDARD, HARD }
const BASE := Vector2i(13, 9)
const START := Vector2i(0, 8)
const GOAL := Vector2i(12, 0)
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const VERSION := 2
const LIMIT := 32
const MILESTONES := [1, 3, 7, 15, 31]
const GROWTH := [Vector2i.ZERO, Vector2i(2, 0), Vector2i(2, 2), Vector2i(4, 2), Vector2i(6, 4), Vector2i(8, 4)]
const RULES := {
	Tier.TUTORIAL: { "size": BASE, "newest": 35, "steps": Vector2i(20, 28), "turns": 5, "branches": 2, "lures": 0 },
	Tier.EASY: { "size": Vector2i(15, 11), "newest": 59, "steps": Vector2i(30, 44), "turns": 14, "branches": 5, "lures": 2 },
	Tier.STANDARD: { "size": Vector2i(19, 13), "newest": 72, "steps": Vector2i(46, 70), "turns": 24, "branches": 7, "lures": 3 },
	Tier.HARD: { "size": Vector2i(23, 17), "newest": 84, "steps": Vector2i(72, 114), "turns": 40, "branches": 9, "lures": 4 },
}

var tier := Tier.TUTORIAL
var size := BASE
var start: Vector2i:
	get: return Vector2i(0, size.y - 1)
var goal: Vector2i:
	get: return Vector2i(size.x - 1, 0)
var center: Vector2i:
	get: return (size - Vector2i.ONE) / 2
var lures := 0
var puzzle_seed := 0
var attempt := 0
var walls: Dictionary[Vector4i, bool] = {}
var openings: Dictionary[Vector2i, Array] = {}
var route: Array[Vector2i] = []
var marks: Array[Vector2i] = []
var east := true
var score := Vector3i.ZERO
var _state: int
var _distance: Dictionary[Vector2i, int] = {}

func world(cell: Vector2i) -> Vector3:
	var point := cell - center
	return Vector3(point.x, 0, point.y)

static func tutorial() -> MazeLayout:
	var layout := MazeLayout.new()
	var lines := PLAN.split("\n", false)
	for y in BASE.y + 1:
		for x in BASE.x + 1:
			if x < BASE.x and lines[y * 2][x * 4 + 1] == "-":
				layout.walls[Vector4i(x, y, x + 1, y)] = true
			if y < BASE.y and lines[y * 2 + 1][x * 4] == "|":
				layout.walls[Vector4i(x, y, x, y + 1)] = true
	layout.marks = [Vector2i(3, 8), Vector2i(6, 4), Vector2i(9, 2)]
	if not layout._measure():
		push_error("Invalid tutorial maze")
		return null
	return layout

static func stage(level: Tier, cleared: int) -> int:
	return 0 if level == Tier.TUTORIAL else MILESTONES.bsearch(cleared, false)

static func dimensions(level: Tier, cleared := 0) -> Vector2i:
	return RULES[level].size + GROWTH[stage(level, cleared)]

static func generate(level: Tier, initial_seed: int, recent: Array[int] = [], cleared := 0, rules := RULES) -> MazeLayout:
	var settings: Dictionary = rules[level]
	var rank := stage(level, cleared)
	var grid := dimensions(level, cleared)
	for i in LIMIT:
		var layout := MazeLayout.new()
		layout.tier = level
		layout.size = grid
		layout._seed(initial_seed, i)
		layout._grow(settings.newest)
		if not layout._measure():
			push_error("Invalid maze v%d seed %d attempt %d" % [VERSION, initial_seed, i])
			return null
		if layout.walls.hash() not in recent and layout.matches(settings, rank):
			layout._choose_marks()
			return layout
	return null

static func variant(initial_seed: int, recent: Array[int] = []) -> MazeLayout:
	var template := tutorial()
	for i in LIMIT:
		var layout := MazeLayout.new()
		layout._seed(initial_seed, i)
		layout._grow(65, template)
		if not layout._measure():
			push_error("Invalid challenge seed %d" % initial_seed)
			return null
		if layout.walls.hash() not in recent:
			layout.marks = template.marks
			return layout
	return null

func _seed(initial_seed: int, index: int) -> void:
	puzzle_seed = initial_seed
	attempt = index
	_state = maxi(1, (initial_seed + (index + 1) * 2654435769) & 0xffffffff)

func matches(settings: Dictionary, rank: int) -> bool:
	var step_bonus := rank * (6 if tier == Tier.HARD else 4)
	return (settings.steps.x + step_bonus <= score.x and score.x <= settings.steps.y + step_bonus
		and score.y >= settings.turns + (step_bonus >> 1)
		and score.z >= settings.branches + (rank >> 1)
		and lures >= settings.lures + int(rank >= 3))

func _draw(count: int) -> int:
	_state ^= (_state << 13) & 0xffffffff
	_state ^= _state >> 17
	_state ^= (_state << 5) & 0xffffffff
	return _state % count

static func edge(cell: Vector2i, direction: Vector2i) -> Vector4i:
	var corner := cell + direction.max(Vector2i.ZERO)
	return Vector4i(corner.x, corner.y, corner.x + absi(direction.y), corner.y + absi(direction.x))

func _grow(newest: int, template: MazeLayout = null) -> void:
	for y in size.y + 1:
		for x in size.x + 1:
			if x < size.x:
				walls[Vector4i(x, y, x + 1, y)] = true
			if y < size.y:
				walls[Vector4i(x, y, x, y + 1)] = true
	var active: Array[Vector2i] = [start]
	var visited := { start: true }
	if template:
		_keep_challenge_paths(template, visited)
		active = [Vector2i(3, 6), Vector2i(6, 7), Vector2i(3, 4), Vector2i(4, 2), Vector2i(6, 2),
			Vector2i(7, 4), Vector2i(10, 5), Vector2i(11, 2), Vector2i(10, 2), Vector2i(12, 3)]
	var bounds := Rect2i(Vector2i.ZERO, size)
	while not active.is_empty():
		var index := active.size() - 1 if _draw(100) < newest else _draw(active.size())
		var cell := active[index]
		var choices: Array[Vector2i] = []
		for direction: Vector2i in DIRECTIONS:
			var next := cell + direction
			if bounds.has_point(next) and not visited.has(next):
				choices.append(next)
		if choices.is_empty():
			active.remove_at(index)
		else:
			var next := choices[_draw(choices.size())]
			walls.erase(edge(cell, next - cell))
			visited[next] = true
			active.append(next)

func _keep_challenge_paths(template: MazeLayout, visited: Dictionary) -> void:
	var anchors := [GOAL, Vector2i(5, 8), Vector2i(4, 7), Vector2i(6, 7), Vector2i(7, 3), Vector2i(10, 2),
		Vector2i(11, 3), Vector2i(7, 4), Vector2i(3, 4), Vector2i(10, 5)]
	for anchor: Vector2i in anchors:
		while not visited.has(anchor):
			visited[anchor] = true
			for toward: Vector2i in template.openings[anchor]:
				if template._distance[toward] < template._distance[anchor]:
					walls.erase(edge(anchor, toward - anchor))
					anchor = toward
					break

func _measure() -> bool:
	if walls.size() != (size.x + 1) * (size.y + 1):
		return false
	var bounds := Rect2i(Vector2i.ZERO, size)
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary[Vector2i, Vector2i] = {}
	_distance[start] = 0
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		openings[cell] = []
		for direction: Vector2i in DIRECTIONS:
			if walls.has(edge(cell, direction)):
				continue
			var next := cell + direction
			if not bounds.has_point(next):
				return false
			openings[cell].append(next)
			if not _distance.has(next):
				parent[next] = cell
				_distance[next] = _distance[cell] + 1
				queue.append(next)
	if queue.size() != size.x * size.y:
		return false
	east = openings[start].has(start + Vector2i.RIGHT)
	route.append(goal)
	while route.back() != start:
		route.append(parent[route.back()])
	route.reverse()
	score.x = route.size() - 1
	for i in score.x:
		var cell := route[i]
		var incoming := cell - route[i - 1] if i > 0 else Vector2i.ZERO
		var solution := route[i + 1] - cell
		if i > 0 and incoming != solution:
			score.y += 1
		var fork := false
		for branch: Vector2i in openings[cell]:
			if branch == route[i + 1] or branch == cell - incoming or not _deep_enough(branch, cell, 1):
				continue
			fork = true
			var detour := branch - cell
			if detour == incoming or (detour in [Vector2i.UP, Vector2i.RIGHT] and solution in [Vector2i.DOWN, Vector2i.LEFT]):
				lures += 1
				break
		if fork:
			score.z += 1
	return true

func _deep_enough(cell: Vector2i, previous: Vector2i, depth: int) -> bool:
	if depth == 3:
		return true
	for next: Vector2i in openings[cell]:
		if next != previous and _deep_enough(next, cell, depth + 1):
			return true
	return false

func _nearer(a: Vector2i, b: Vector2i) -> bool:
	if _distance[a] != _distance[b]:
		return _distance[a] < _distance[b]
	return a.y < b.y if a.y != b.y else a.x < b.x

func _choose_marks() -> void:
	var junctions: Array[Vector2i] = []
	var bends: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	for cell in openings:
		if cell == start or cell == goal:
			continue
		var exits := openings[cell]
		if exits.size() >= 3:
			junctions.append(cell)
		elif exits.size() == 2 and exits[0] + exits[1] != cell * 2:
			bends.append(cell)
		else:
			others.append(cell)
	for group in [bends, others]:
		if junctions.size() < 3:
			group.sort_custom(_nearer)
			junctions.append_array(group.slice(0, 3 - junctions.size()))
	junctions.sort_custom(_nearer)
	for part in [1, 3, 5]:
		marks.append(junctions[floori(part * junctions.size() / 6.0)])

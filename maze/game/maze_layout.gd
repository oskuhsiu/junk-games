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
const RULES := {
	Tier.EASY: { "newest": 20, "steps": Vector2i(20, 24), "turns": Vector2i(0, 11), "branches": Vector2i(0, 5) },
	Tier.STANDARD: { "newest": 65, "steps": Vector2i(26, 36), "turns": Vector2i(12, 21), "branches": Vector2i(3, 117) },
	Tier.HARD: { "newest": 95, "steps": Vector2i(40, 116), "turns": Vector2i(22, 115), "branches": Vector2i(3, 117) },
}
const BOUNDS := Rect2i(0, 0, 13, 9)
const START := Vector2i(0, 8)
const GOAL := Vector2i(12, 0)
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const VERSION := 1
const LIMIT := 32

var tier := Tier.TUTORIAL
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

static func tutorial() -> MazeLayout:
	var layout := MazeLayout.new()
	var lines := PLAN.split("\n", false)
	for y in range(10):
		for x in range(14):
			if x < 13 and lines[y * 2][x * 4 + 1] == "-":
				layout.walls[Vector4i(x, y, x + 1, y)] = true
			if y < 9 and lines[y * 2 + 1][x * 4] == "|":
				layout.walls[Vector4i(x, y, x, y + 1)] = true
	layout.marks = [Vector2i(3, 8), Vector2i(6, 4), Vector2i(9, 2)]
	if not layout._measure():
		push_error("Invalid tutorial maze")
		return null
	return layout

static func generate(level: Tier, initial_seed: int, previous: Dictionary = {}, rules: Dictionary = RULES) -> MazeLayout:
	var settings: Dictionary = rules[level]
	for i in LIMIT:
		var layout := MazeLayout.new()
		layout.tier = level
		layout.puzzle_seed = initial_seed
		layout.attempt = i
		layout._state = maxi(1, (initial_seed + i * 2654435769) & 0xffffffff)
		layout._grow(settings.newest)
		if not layout._measure():
			push_error("Invalid maze v%d seed %d attempt %d" % [VERSION, initial_seed, i])
			return null
		if layout.walls != previous and layout.matches(settings):
			layout._choose_marks()
			return layout
	return null

func matches(settings: Dictionary) -> bool:
	return (settings.steps.x <= score.x and score.x <= settings.steps.y
		and settings.turns.x <= score.y and score.y <= settings.turns.y
		and settings.branches.x <= score.z and score.z <= settings.branches.y)

func _draw(count: int) -> int:
	_state ^= (_state << 13) & 0xffffffff
	_state ^= _state >> 17
	_state ^= (_state << 5) & 0xffffffff
	return _state % count

static func edge(cell: Vector2i, direction: Vector2i) -> Vector4i:
	var corner := cell + direction.max(Vector2i.ZERO)
	return Vector4i(corner.x, corner.y, corner.x + absi(direction.y), corner.y + absi(direction.x))

func _grow(newest: int) -> void:
	for y in 10:
		for x in 14:
			if x < 13:
				walls[Vector4i(x, y, x + 1, y)] = true
			if y < 9:
				walls[Vector4i(x, y, x, y + 1)] = true
	var active: Array[Vector2i] = [START]
	var visited := { START: true }
	while not active.is_empty():
		var index := active.size() - 1 if _draw(100) < newest else _draw(active.size())
		var cell := active[index]
		var choices: Array[Vector2i] = []
		for direction: Vector2i in DIRECTIONS:
			var next := cell + direction
			if BOUNDS.has_point(next) and not visited.has(next):
				choices.append(next)
		if choices.is_empty():
			active.remove_at(index)
		else:
			var next := choices[_draw(choices.size())]
			walls.erase(edge(cell, next - cell))
			visited[next] = true
			active.append(next)

func _measure() -> bool:
	if walls.size() != 140:
		return false
	var queue: Array[Vector2i] = [START]
	var parent: Dictionary[Vector2i, Vector2i] = {}
	_distance[START] = 0
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		openings[cell] = []
		for direction: Vector2i in DIRECTIONS:
			if walls.has(edge(cell, direction)):
				continue
			var next := cell + direction
			if not BOUNDS.has_point(next):
				return false
			openings[cell].append(next)
			if not _distance.has(next):
				parent[next] = cell
				_distance[next] = _distance[cell] + 1
				queue.append(next)
	if queue.size() != BOUNDS.get_area():
		return false
	east = openings[START].has(START + Vector2i.RIGHT)
	route.append(GOAL)
	while route.back() != START:
		route.append(parent[route.back()])
	route.reverse()
	score.x = route.size() - 1
	for i in score.x:
		var cell := route[i]
		if i > 0 and cell - route[i - 1] != route[i + 1] - cell:
			score.y += 1
		for branch: Vector2i in openings[cell]:
			if not route.has(branch) and _deep_enough(branch, cell, 1):
				score.z += 1
				break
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
		if cell == START or cell == GOAL:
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

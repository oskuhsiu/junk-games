extends SceneTree

const Tier := MazeLayout.Tier
const CLEARS := [0, 1, 3, 7, 15, 31]
const FIRST := [Vector2i(13, 9), Vector2i(15, 11), Vector2i(19, 13), Vector2i(23, 17)]
const LAST := [Vector2i(13, 9), Vector2i(23, 15), Vector2i(27, 17), Vector2i(31, 21)]
const EXAMPLES := [Vector3i(24, 15, 6), Vector3i(32, 17, 7), Vector3i(52, 26, 10), Vector3i(84, 56, 11)]

func _initialize() -> void:
	for tier in Tier.size():
		if not _check_tier(tier):
			push_error("Generation failed for tier %d" % tier)
			quit(1)
			return
	var impossible := MazeLayout.RULES.duplicate(true)
	impossible[Tier.EASY].steps = Vector2i(200, 210)
	if MazeLayout.generate(Tier.EASY, 1, [], 0, impossible) != null:
		push_error("Impossible length accepted")
		quit(1)
		return
	var template := MazeLayout.tutorial()
	var previous := template
	for number in 1000:
		var special := MazeLayout.variant(number, [previous.walls.hash()])
		if not special or special.route != template.route or special.marks != template.marks or special.walls == previous.walls:
			push_error("Challenge route changed or repeated for seed %d" % number)
			quit(1)
			return
		for cell in [Vector2i(5, 8), Vector2i(11, 2), Vector2i(5, 7), Vector2i(6, 3), Vector2i(11, 0)]:
			if special.openings[cell] != template.openings[cell]:
				push_error("Challenge anchor %s changed for seed %d" % [cell, number])
				quit(1)
				return
		if not _check_mechanisms(special):
			push_error("Broken challenge passages for seed %d" % number)
			quit(1)
			return
		previous = special
	print("PASS impossible threshold and 1000 challenge variants with gates and ink loops")
	quit()

func _check_mechanisms(special: MazeLayout) -> bool:
	var gate := MazeLayout.new()
	gate.walls = special.walls.duplicate()
	gate.walls.erase(Vector4i(6, 4, 7, 4))
	gate.walls[Vector4i(6, 3, 6, 4)] = true
	if not gate._measure() or gate.route != special.route or not gate.walls.has(Vector4i(6, 3, 7, 3)):
		return false
	var ink := MazeLayout.new()
	ink.walls = special.walls.duplicate()
	ink.walls.erase(Vector4i(4, 8, 5, 8))
	ink.walls[Vector4i(4, 8, 4, 9)] = true
	if not ink._measure() or ink.route != special.route:
		return false
	for edge in [Vector4i(5, 8, 6, 8), Vector4i(6, 7, 6, 8), Vector4i(4, 7, 5, 7)]:
		if not ink.walls.erase(edge):
			return false
	for loop in ["ULDR", "RULD", "LDRU"]:
		var cell := Vector2i(5, 7)
		for turn in loop:
			var direction: Vector2i = MazeLayout.DIRECTIONS["URDL".find(turn)]
			if ink.walls.has(MazeLayout.edge(cell, direction)):
				return false
			cell += direction
	return true

func _check_tier(tier: MazeLayout.Tier) -> bool:
	var example := MazeLayout.generate(tier, 1)
	if not example or example.score != EXAMPLES[tier] or example.size != FIRST[tier]:
		return false
	var replacement := MazeLayout.generate(tier, 1, [example.walls.hash()])
	if not replacement or replacement.walls == example.walls or replacement.attempt <= example.attempt:
		return false
	var peak := MazeLayout.generate(tier, 1, [], 31)
	var capped := MazeLayout.generate(tier, 1, [], 1000000)
	if not peak or not capped or peak.size != LAST[tier] or peak.walls != capped.walls:
		return false
	var stages := CLEARS.size() if tier != Tier.TUTORIAL else 1
	var routes := {}
	var previous_size := Vector2i.ZERO
	var previous_median := 0
	for rank in stages:
		var cleared: int = CLEARS[rank]
		var size := MazeLayout.dimensions(tier, cleared)
		if rank > 0 and (size.x * size.y <= previous_size.x * previous_size.y or MazeLayout.dimensions(tier, cleared - 1) != previous_size):
			return false
		var distribution := [[], [], [], [], [], []]
		for number in range(rank + 1, 1001, stages):
			var began := Time.get_ticks_usec()
			var maze := MazeLayout.generate(tier, number, [], cleared)
			var elapsed := Time.get_ticks_usec() - began
			var copy := MazeLayout.generate(tier, number, [], cleared)
			if not maze or not copy or maze.size != size or not _valid(maze, copy, rank):
				push_error("Invalid tier %d cleared %d seed %d" % [tier, cleared, number])
				return false
			routes[maze.route] = true
			var metrics := [maze.score.x, maze.score.y, maze.score.z, maze.lures, maze.attempt + 1, elapsed]
			for i in metrics.size():
				distribution[i].append(metrics[i])
		var medians := []
		for values in distribution:
			values.sort()
			medians.append(values[values.size() >> 1])
		var timing: Array = distribution[5]
		print("Tier ", tier, " clears ", cleared, " ", size, " medians L/T/B/lures/draws/us ", medians, " P95 us ", timing[ceili(timing.size() * 0.95) - 1])
		if medians[0] <= previous_median:
			return false
		previous_size = size
		previous_median = medians[0]
	print("PASS 1000 reproducible seeds for tier ", tier, ", distinct solutions ", routes.size())
	return routes.size() == 1000

func _valid(maze: MazeLayout, copy: MazeLayout, rank: int) -> bool:
	var area := maze.size.x * maze.size.y
	if (maze.walls != copy.walls or maze.marks != copy.marks or maze.attempt != copy.attempt
		or maze.attempt >= MazeLayout.LIMIT or not maze.matches(MazeLayout.RULES[maze.tier], rank)
		or maze.walls.size() != (maze.size.x + 1) * (maze.size.y + 1) or maze.openings.size() != area
		or maze.marks.size() != 3 or maze.lures > maze.score.z):
		return false
	if maze.east != maze.openings[maze.start].has(maze.start + Vector2i.RIGHT):
		return false
	if maze.route.front() != maze.start or maze.route.back() != maze.goal or maze.route.size() != maze.score.x + 1:
		return false
	for i in maze.score.x:
		if maze.route[i + 1] not in maze.openings[maze.route[i]]:
			return false
	for mark in maze.marks:
		if mark == maze.start or mark == maze.goal or maze.marks.count(mark) != 1:
			return false
	var passages := 0
	for cell in maze.openings:
		for next in maze.openings[cell]:
			if not maze.openings[next].has(cell) or maze.walls.has(MazeLayout.edge(cell, next - cell)):
				return false
			passages += 1
	return passages == 2 * (area - 1)

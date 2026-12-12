extends SceneTree

const EXAMPLES := {
	MazeLayout.Tier.EASY: [Vector3i(24, 8, 5), 0, [Vector2i(2, 6), Vector2i(3, 2), Vector2i(11, 4)]],
	MazeLayout.Tier.STANDARD: [Vector3i(30, 19, 7), 0, [Vector2i(1, 4), Vector2i(6, 1), Vector2i(9, 4)]],
	MazeLayout.Tier.HARD: [Vector3i(60, 39, 3), 2, [Vector2i(5, 5), Vector2i(8, 3), Vector2i(7, 0)]],
}

func _initialize() -> void:
	for tier in EXAMPLES:
		var example := MazeLayout.generate(tier, 1)
		if [example.score, example.attempt, example.marks] != EXAMPLES[tier] or example.east != (tier != MazeLayout.Tier.HARD):
			push_error("Seed 1 tier %d mismatch: %s %s %s" % [tier, example.score, example.attempt, example.marks])
			quit(1)
			return
		print("PASS seed 1 tier ", tier, " ", example.score, " ", example.marks)
		var replacement := MazeLayout.generate(tier, 1, example.walls)
		if not replacement or replacement.walls == example.walls or replacement.attempt <= example.attempt:
			push_error("Duplicate puzzle accepted for tier %d" % tier)
			quit(1)
			return
		var distribution := [[], [], [], []]
		for number in range(1, 1001):
			var maze := MazeLayout.generate(tier, number)
			var copy := MazeLayout.generate(tier, number)
			if not maze or not copy or not valid(maze, copy):
				push_error("Invalid tier %d seed %d" % [tier, number])
				quit(1)
				return
			for i in 3:
				distribution[i].append(maze.score[i])
			distribution[3].append(maze.attempt + 1)
		var medians := []
		for values in distribution:
			values.sort()
			medians.append((values[499] + values[500]) * 0.5)
		print("PASS 1000/1000 reproducible tier ", tier, " medians L/T/B/draws ", medians, " P95/max draws ", distribution[3][949], "/", distribution[3].back())
	var impossible := MazeLayout.RULES.duplicate(true)
	impossible[MazeLayout.Tier.EASY].steps = Vector2i(200, 210)
	if MazeLayout.generate(MazeLayout.Tier.EASY, 1, {}, impossible) != null:
		quit(1)
		return
	print("PASS impossible threshold returns no maze")
	quit()

func valid(maze: MazeLayout, copy: MazeLayout) -> bool:
	if (maze.walls != copy.walls or maze.marks != copy.marks or maze.attempt != copy.attempt
		or maze.attempt >= 32 or not maze.matches(MazeLayout.RULES[maze.tier])
		or maze.walls.size() != 140 or maze.openings.size() != 117 or maze.marks.size() != 3):
		return false
	if maze.east != maze.openings[MazeLayout.START].has(Vector2i(1, 8)):
		return false
	for mark in maze.marks:
		if mark == MazeLayout.START or mark == MazeLayout.GOAL or maze.marks.count(mark) != 1:
			return false
	var passages := 0
	for cell in maze.openings:
		for next in maze.openings[cell]:
			if not maze.openings[next].has(cell) or maze.walls.has(MazeLayout.edge(cell, next - cell)):
				return false
			passages += 1
	return passages == 232

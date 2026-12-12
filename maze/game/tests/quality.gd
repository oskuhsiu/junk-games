extends SceneTree

var quality := preload("res://quality.gd").new()
var now := 0
var failures := 0
var overloads := 0

func frames(count: int, usec: int) -> void:
	for i in count:
		now += usec
		quality.update(true, now)

func check(expected: Vector3i) -> void:
	if quality.levels != expected:
		failures += 1
		push_error("At %d us expected %s, got %s" % [now, expected, quality.levels])

func _initialize() -> void:
	quality.over_budget.connect(func(_ms): overloads += 1)
	quality.update(true, now)
	frames(160, 25000)
	quality.update(false, now)
	now += 30000000
	quality.update(true, now)
	frames(79, 25000)
	check(Vector3i.ONE)
	frames(1, 25000)
	check(Vector3i(1, 1, 0))
	frames(200, 25000)
	for i in 5:
		frames(160, 25000)
		frames(100, 20000)
		frames(125, 16000)
		frames(100, 20000)
	check(Vector3i(1, 1, 0))
	frames(1250, 16000)
	check(Vector3i.ONE)
	frames(440, 25000)
	check(Vector3i(1, 1, 0))
	frames(200, 25000)
	frames(1250, 16000)
	check(Vector3i(2, 1, 0))
	quality.configure(Vector3i(0, 2, -1))
	quality.update(true, now)
	frames(440, 25000)
	check(Vector3i(0, 2, 0))
	if overloads != 1:
		failures += 1
	quality.new_game()
	check(Vector3i(0, 2, 1))
	quality.configure(quality.AUTO)
	quality.new_game()
	quality.update(true, now)
	for i in 3:
		frames(95, 19500)
		frames(5, 29500)
	check(Vector3i.ONE)
	for i in 3:
		frames(94, 19500)
		frames(6, 28500)
	check(Vector3i(1, 1, 0))
	frames(440, 25000)
	check(Vector3i(1, 0, 0))
	frames(440, 25000)
	check(Vector3i.ZERO)
	print("Quality failures: ", failures)
	quit(int(failures > 0))

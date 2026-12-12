extends SceneTree

const ROUTE := [KEY_D, KEY_W, KEY_D, KEY_W, KEY_A, KEY_W, KEY_D, KEY_S, KEY_D, KEY_W]
const DISTANCES := [3, 2, 3, 2, 2, 2, 5, 2, 3, 4]
const STEERING := [0, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_LEFT, KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_LEFT, KEY_LEFT]

var game
var switches := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool) -> void:
	if not condition:
		push_error("Playthrough failed at line %s" % get_stack()[1].line)
		quit(1)

func key(code: int, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.echo = echo
	root.push_input(event)

func tap(code: int) -> void:
	key(code, true)
	key(code, false)

func toggle() -> void:
	var before: Transform3D = game.mouse.transform
	var overhead: bool = game.paper.current
	tap(KEY_C)
	switches += 1
	check(game.mouse.transform == before and game.paper.current != overhead)

func walk(code: int, frames: int) -> void:
	key(code, true)
	for i in frames:
		await physics_frame
	key(code, false)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	tap(KEY_ENTER)
	await check_switches()
	for mode in ["paper", "eye", "both"]:
		switches = 0
		if mode == "eye":
			tap(KEY_RIGHT)
		if mode == "both":
			tap(KEY_LEFT)
		tap(KEY_ENTER)
		await physics_frame
		check(game.phase == game.Phase.PLAYING)
		check(game.paper.current == (mode != "eye"))
		check(game.mouse.position.is_equal_approx(Vector3(-6, 0, 4)))
		for i in ROUTE.size():
			if not game.paper.current and i > 0:
				await walk(STEERING[i], 45)
			var code: int = ROUTE[i] if game.paper.current else KEY_UP
			key(code, true)
			for tick in DISTANCES[i] * 30:
				if mode == "both" and ((i == 0 and tick == 15) or (i == 3 and tick == 59) or (i == 9 and tick == 109)):
					toggle()
				await physics_frame
			key(code, false)
		check(game.phase == game.Phase.WON)
		check(game.board.cookie.mesh == game.board.bitten)
		var held: Transform3D = game.mouse.transform
		tap(KEY_C)
		check(game.mouse.transform == held and game.phase == game.Phase.WON)
		check(game.mouse.position.distance_to(Vector3(6, 0, -4)) <= 0.35)
		check(switches == (3 if mode == "both" else 0))
		print("PASS ", mode, " switches=", switches, " goal=", game.mouse.position)
		tap(KEY_ENTER)
		await physics_frame
		check(game.phase == game.Phase.CHOOSING and game.board.cookie.mesh == game.board.whole)
	await generated_games()
	quit()

func check_switches() -> void:
	tap(KEY_ENTER)
	var mouse: CharacterBody3D = game.mouse
	key(KEY_D, true)
	for i in 15:
		await physics_frame
	toggle()
	key(KEY_C, true, true)
	check(game.eye.current)
	await physics_frame
	check(absf(mouse.position.x + 5.4667) < 0.001 and absf(mouse.position.z - 4) < 0.001)
	await walk(KEY_A, 45)
	check((-mouse.basis.z).is_equal_approx(Vector3.FORWARD))
	check(game.controls.intent.is_equal_approx(Vector3.FORWARD))
	key(KEY_D, false)
	check(game.controls.intent.is_zero_approx())
	mouse.transform = game.start
	key(KEY_W, true)
	await physics_frame
	toggle()
	check(game.controls.intent.is_equal_approx(Vector3.RIGHT))
	await physics_frame
	key(KEY_W, false)
	key(KEY_W, true)
	check(game.controls.intent == Vector3.FORWARD)
	key(KEY_D, true)
	check(is_equal_approx(game.controls.intent.length(), 1.0))
	tap(KEY_ESCAPE)
	check(game.phase == game.Phase.PAUSED)
	tap(KEY_ESCAPE)
	var before := mouse.transform
	await physics_frame
	check(mouse.transform == before and game.controls.intent.is_zero_approx())
	key(KEY_D, false)
	key(KEY_W, false)
	mouse.transform = game.start
	toggle()
	key(KEY_A, true)
	await physics_frame
	toggle()
	before = mouse.transform
	await physics_frame
	key(KEY_A, false)
	check(mouse.transform == before)
	toggle()
	mouse.transform = game.start
	key(KEY_W, true)
	for i in 175:
		await physics_frame
	before = mouse.transform
	check(absf(mouse.position.x + 0.75) < 0.005)
	toggle()
	await physics_frame
	toggle()
	await physics_frame
	check(before.origin.distance_to(mouse.position) < 0.002)
	key(KEY_W, false)
	key(KEY_S, true)
	toggle()
	await physics_frame
	toggle()
	await physics_frame
	check(mouse.position.x < -0.81 and (-mouse.basis.z).is_equal_approx(Vector3.RIGHT))
	key(KEY_A, true)
	await physics_frame
	check(game.controls.intent.is_equal_approx(mouse.basis.z))
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.phase == game.Phase.PAUSED)
	tap(KEY_ENTER)
	before = mouse.transform
	await physics_frame
	check(mouse.transform == before and game.phase == game.Phase.PLAYING)
	key(KEY_S, false)
	key(KEY_A, false)
	mouse.position = Vector3(5.24, 0, -4)
	for i in 3:
		await physics_frame
	check(game.phase == game.Phase.PLAYING)
	mouse.position = Vector3(6, 0, -3.6)
	for i in 3:
		await physics_frame
	check(game.phase == game.Phase.PLAYING)
	toggle()
	mouse.position = Vector3(6, 0, -3.70)
	tap(KEY_ESCAPE)
	for i in 3:
		await physics_frame
	check(game.phase == game.Phase.PAUSED)
	tap(KEY_ESCAPE)
	check(game.phase == game.Phase.WON)
	tap(KEY_ENTER)
	await physics_frame
	tap(KEY_ENTER)
	await physics_frame
	tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	await physics_frame
	check(game.phase == game.Phase.CHOOSING)
	print("PASS switching, diagonal speed, turning, backing up, pause, focus, wall, false exit, 0.40 clearance")

func generated_games() -> void:
	seed(52)
	tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	await physics_frame
	check(game.phase == game.Phase.PLAYING and game.eye.current)
	check(game.board.layout.tier == MazeLayout.Tier.EASY)
	tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	for i in 3:
		tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(game.phase == game.Phase.CHOOSING)
	for tier in [MazeLayout.Tier.STANDARD, MazeLayout.Tier.HARD, MazeLayout.Tier.EASY]:
		game.new_game(tier, true, 1)
		var puzzle: MazeLayout = game.board.layout
		for mode in ["paper", "eye", "both"]:
			if mode != "paper":
				tap(KEY_ENTER)
				await physics_frame
				check(game.phase == game.Phase.CHOOSING and game.hud.crumbs.get_child_count() == 0)
				tap(KEY_RIGHT if mode == "eye" else KEY_LEFT)
				tap(KEY_ENTER)
			check(game.board.layout == puzzle and game.mouse.transform == game.start)
			check(game.paper.current == (mode != "eye"))
			switches = 0
			var heading := 1 if puzzle.east else 0
			for i in puzzle.score.x:
				var next := MazeLayout.DIRECTIONS.find(puzzle.route[i + 1] - puzzle.route[i])
				if game.eye.current and next != heading:
					await walk(KEY_RIGHT if (next - heading + 4) % 4 == 1 else KEY_LEFT, 45)
				heading = next
				var code: int = [KEY_W, KEY_D, KEY_S, KEY_A][heading] if game.paper.current else KEY_UP
				key(code, true)
				for tick in 30:
					if mode == "both" and tick == 15 and i % 5 == 0:
						toggle()
					await physics_frame
				key(code, false)
			check(game.phase == game.Phase.WON and game.board.layout == puzzle)
			check(game.board.cookie.mesh == game.board.bitten and game.hud.crumbs.get_child_count() == 12)
			print("PASS generated tier ", tier, " seed 1 ", mode, " steps=", puzzle.score.x, " switches=", switches)
		for side in [Vector3.LEFT, Vector3.BACK]:
			tap(KEY_ENTER)
			await physics_frame
			tap(KEY_RIGHT)
			tap(KEY_ENTER)
			check(game.eye.current and game.phase == game.Phase.PLAYING)
			var goal := Vector3(6, 0, -4)
			game.mouse.position = goal + side
			game.mouse.look_at(goal)
			await walk(KEY_W, 18)
			check(absf(game.mouse.position.distance_to(goal) - 0.4) < 0.001)
			check(game.phase == game.Phase.PLAYING)
			check(game.eye.is_position_in_frustum(game.board.cookie.position))
			await walk(KEY_W, 3)
			await physics_frame
			check(game.phase == game.Phase.WON and game.board.layout == puzzle)
		print("PASS seed 1 west and south goal approaches tier ", tier)
		if game.get_node("Sounds").crunch.playing:
			await game.get_node("Sounds").crunch.finished
		var overhead: bool = game.paper.current
		tap(KEY_RIGHT)
		tap(KEY_ENTER)
		await physics_frame
		check(game.phase == game.Phase.PLAYING and game.paper.current == overhead)
		check(game.board.layout.tier == tier and game.board.layout.walls != puzzle.walls)
		check(game.board.layout.puzzle_seed != puzzle.puzzle_seed and game.board.cookie.mesh == game.board.whole)
		check(game.board.collisions.size() == 140 and game.hud.crumbs.get_child_count() == 0)
		for i in 140:
			check(game.board.collisions[i].transform == game.board.segments[i].transform)
		tap(KEY_ESCAPE)
		await process_frame
		await process_frame
		for i in 3:
			tap(KEY_RIGHT)
		tap(KEY_ENTER)
		check(game.phase == game.Phase.CHOOSING)
	print("PASS difficulty picker, same puzzle replay, new puzzle and back to cover")
	var previous: MazeLayout = game.board.layout
	game.new_game(MazeLayout.Tier.EASY, false, 4051)
	check(game.phase == game.Phase.RETRY and game.board.layout == previous)
	tap(KEY_ESCAPE)
	check(game.phase == game.Phase.CHOOSING and game.board.layout == previous)
	game.new_game(MazeLayout.Tier.EASY, false, 4051)
	tap(KEY_ENTER)
	check(game.phase == game.Phase.PLAYING and game.eye.current)
	check(game.board.layout.tier == MazeLayout.Tier.EASY and game.board.layout != previous)
	print("PASS exhausted seed 4051 retains puzzle, cancel and retry")

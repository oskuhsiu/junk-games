extends SceneTree

var record_path := OS.get_temp_dir().path_join("maze-play-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
var game
var switches := 0

func _initialize() -> void:
	call_deferred("run")

func start_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.record.path = record_path
	root.add_child(game)

func _finalize() -> void:
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)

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
	start_game()
	await physics_frame
	await check_switches()
	await generated_games()
	quit()

func check_switches() -> void:
	game._begin(MazeLayout.tutorial(), true)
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
	check(game.record.cleared == 0)
	for tier in MazeLayout.Tier.size():
		game.new_game(tier, true, 1)
		var previous: MazeLayout
		for mode in ["paper", "eye", "both"]:
			if mode != "paper":
				tap(KEY_ENTER)
				await physics_frame
				check(game.phase == game.Phase.CHOOSING and game.hud.crumbs.get_child_count() == 0)
				tap(KEY_RIGHT if mode == "eye" else KEY_LEFT)
				tap(KEY_ENTER)
			var puzzle: MazeLayout = game.board.layout
			var cleared: int = game.record.cleared
			check(puzzle.size == MazeLayout.dimensions(tier, cleared))
			check(not previous or previous.walls != puzzle.walls)
			check(game.mouse.transform == game.start and game.paper.current == (mode != "eye"))
			previous = puzzle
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
			game._finish(game.mouse)
			check(game.record.cleared == cleared + int(tier != MazeLayout.Tier.TUTORIAL))
			check(game.board.cookie.mesh == game.board.bitten and game.hud.crumbs.get_child_count() == 4)
			print("PASS generated tier ", tier, " seed ", puzzle.puzzle_seed, " ", mode, " steps=", puzzle.score.x, " switches=", switches)
	check(game.record.cleared == 9)
	if game.get_node("Sounds").crunch.playing:
		await game.get_node("Sounds").crunch.finished
	print("PASS twelve runs, fresh maps, shared progress and single completion")
	await persistence()

func persistence() -> void:
	game.new_game(MazeLayout.Tier.HARD, true, 17)
	var original: MazeLayout = game.board.layout
	toggle()
	tap(KEY_ESCAPE)
	check(game.board.layout == original and game.record.cleared == 9)
	game.hud.another.pressed.emit()
	check(game.board.layout.walls != original.walls and game.eye.current)
	check(game.hud.crumbs.get_child_count() == 0 and game.record.cleared == 9)
	check(game.board.collisions.size() == game.board.layout.walls.size())
	for i in game.board.collisions.size():
		check(game.board.collisions[i].transform == game.board.segments[i].transform)
	game.new_game(MazeLayout.Tier.EASY, true, 7)
	var easy: MazeLayout = game.board.layout
	game.new_game(MazeLayout.Tier.STANDARD, true, 3)
	game.queue_free()
	await process_frame
	await process_frame
	start_game()
	check(game.record.cleared == 9)
	check(game.hud.progress.text == "第 10 關")
	check(game.hud.levels.get_child(MazeLayout.Tier.EASY).text == "輕鬆\n19 × 13")
	game.new_game(MazeLayout.Tier.EASY, false, 7)
	check(game.board.layout.walls != easy.walls and game.record.cleared == 9)
	var old: MazeLayout = game.board.layout
	game._enter(null, false, "tier_1")
	check(game.phase == game.Phase.RETRY and game.board.layout == old)
	game.hud.retry_button.pressed.emit()
	check(game.phase == game.Phase.PLAYING and game.eye.current)
	check(game.board.layout.size == MazeLayout.dimensions(MazeLayout.Tier.EASY, 9))
	print("PASS shuffle, abandon, restart, saved progress, interleaved repeat seed and retry")
	for tier in [MazeLayout.Tier.EASY, MazeLayout.Tier.STANDARD, MazeLayout.Tier.HARD]:
		for side in [Vector3.LEFT, Vector3.BACK]:
			var puzzle: MazeLayout
			for number in range(1, 33):
				puzzle = MazeLayout.generate(tier, number, [], game.record.cleared)
				if puzzle.goal + Vector2i(side.x, side.z) in puzzle.openings[puzzle.goal]:
					break
			game._begin(puzzle, false)
			await physics_frame
			var goal := puzzle.world(puzzle.goal)
			game.mouse.position = goal + side
			game.mouse.look_at(goal)
			await walk(KEY_W, 18)
			check(absf(game.mouse.position.distance_to(goal) - 0.4) < 0.001)
			check(game.phase == game.Phase.PLAYING)
			check(game.eye.is_position_in_frustum(game.board.cookie.position))
			await walk(KEY_W, 3)
			await physics_frame
			check(game.phase == game.Phase.WON and game.board.layout == puzzle)
		print("PASS west and south goal approaches tier ", tier)
	if game.get_node("Sounds").crunch.playing:
		await game.get_node("Sounds").crunch.finished

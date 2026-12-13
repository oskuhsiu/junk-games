extends "res://tests/playthrough.gd"

const Mode := MazeChallenge.Mode
var challenge: MazeChallenge

func run() -> void:
	start_game()
	await physics_frame
	challenge = game.challenge
	game.hud.bonus.grab_focus()
	tap(KEY_ENTER)
	await process_frame
	await process_frame
	check(game.hud.specials.visible)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(game.selected_mode == Mode.DELIVERY)
	tap(KEY_ENTER)
	await physics_frame
	check(challenge.mode == Mode.DELIVERY)
	tap(KEY_ESCAPE)
	game.hud.back.pressed.emit()
	check(game.phase == game.Phase.CHOOSING and challenge.mode == Mode.NONE)
	for mode in [Mode.PEEK, Mode.DELIVERY, Mode.INK, Mode.CHIPS, Mode.TEAR, Mode.TIMED]:
		for view in 3:
			game.new_challenge(mode, view != 1)
			await physics_frame
			check(challenge.mode == mode and game.phase == game.Phase.PLAYING)
			check(game.paper.current == (view != 1))
			var route: Array[Vector2i] = game.board.layout.route.duplicate()
			var shortcut := route.slice(0, 11)
			shortcut.append(Vector2i(6, 3))
			shortcut.append_array(route.slice(16))
			var returning: bool = mode == Mode.DELIVERY or mode == Mode.TEAR
			if mode == Mode.PEEK:
				var surface: ShaderMaterial = game.board.segments[challenge.gate].material_override
				check(surface.get_shader_parameter("peephole") and route == MazeLayout.tutorial().route)
			if mode == Mode.INK and view == 2:
				_detour(route, 7, [Vector2i(5, 7)])
			if mode == Mode.CHIPS:
				if view == 2:
					_detour(route, 19, [Vector2i(9, 1), Vector2i(8, 1), Vector2i(7, 1), Vector2i(7, 0), Vector2i(8, 0),
						Vector2i(9, 0), Vector2i(10, 0), Vector2i(11, 0), Vector2i(11, 1), Vector2i(11, 2)])
				if view > 0:
					_detour(route, 3, [Vector2i(4, 8), Vector2i(5, 8)])
			if returning and view == 2:
				tap(KEY_H)
				game._select_hint(game.Guide.Mode.FULL)
				check(game.guide.path.back() == MazeLayout.GOAL)
			var through_gate: bool = mode == Mode.TEAR and view != 1
			switches = 0
			await _follow(shortcut if through_gate else route, view == 2)
			if returning:
				check(game.phase == game.Phase.PLAYING and challenge.carrying and not challenge.delivered)
				check(challenge.gate_open == (not through_gate))
				if view == 2:
					check(game.guide.path.back() == MazeLayout.START)
				tap(KEY_ESCAPE)
				await physics_frame
				tap(KEY_ESCAPE)
				check(challenge.carrying and not game.board.cookie.visible)
				var back := shortcut if not through_gate and view != 0 else route
				back.reverse()
				await _follow(back, view == 2)
				check(challenge.delivered)
				check(not challenge.step(0.01, game.mouse))
			if mode == Mode.CHIPS:
				check(challenge.toppings.size() == view)
			if mode == Mode.INK:
				check(challenge.prints.get_child_count() == (6 if view == 2 else 0))
			check(game.phase == game.Phase.WON and (switches > 0) == (view == 2))
			var completed: MazeLayout = game.board.layout
			game._choose(true)
			game._start(true)
			check(game.board.layout.walls != completed.walls and game.record.cleared == 0)
			await physics_frame
			check(challenge.mode == mode and game.board.cookie.visible and not challenge.delivered and not challenge.carrying)
			check(challenge.ink == 0 and challenge.toppings.is_empty() and challenge.gate_open == (mode == Mode.TEAR))
		print("PASS ", MazeChallenge.TITLES[mode], " paper, eye, mixed and replay")
	await _cargo_quality()
	await _edges()
	if game.get_node("Sounds").flip.playing:
		await game.get_node("Sounds").flip.finished
	game.new_game(MazeLayout.Tier.TUTORIAL, true)
	await physics_frame
	check(challenge.mode == Mode.NONE and challenge.get_child_count() == 0)
	for i in 140:
		check(game.board.segments[i].visible and not game.board.collisions[i].disabled)
	print("PASS closed gates, ink recharge, empty station, peephole collision, restored tutorial")
	game.queue_free()
	await process_frame
	await process_frame
	quit()

func _detour(route: Array[Vector2i], index: int, cells: Array) -> void:
	for cell in cells:
		route.insert(index + 1, route[index])
		route.insert(index + 1, cell)
		index += 1

func _follow(route: Array[Vector2i], mixed: bool) -> void:
	for i in range(1, route.size()):
		var toward := MazeLayout.DIRECTIONS.find(route[i] - route[i - 1])
		if game.eye.current:
			var facing := posmod(roundi(-game.mouse.rotation.y * 2.0 / PI), 4)
			var turns := posmod(toward - facing, 4)
			if turns != 0:
				await walk(KEY_LEFT if turns == 3 else KEY_RIGHT, 90 if turns == 2 else 45)
		var code: int = [KEY_W, KEY_D, KEY_S, KEY_A][toward] if game.paper.current else KEY_UP
		key(code, true)
		for tick in 30:
			if mixed and tick == 15 and i % 5 == 1:
				toggle()
			await physics_frame
		key(code, false)

func _edges() -> void:
	var mouse: CharacterBody3D = game.mouse
	game.new_challenge(Mode.PEEK, true)
	tap(KEY_H)
	check(game.phase == game.Phase.PLAYING and not game.hud.nose.visible)
	mouse.position = Vector3(5, 0, -4)
	await walk(KEY_D, 30)
	check(game.phase == game.Phase.PLAYING and absf(mouse.position.x - 5.25) < 0.01)
	game.new_challenge(Mode.INK, true)
	mouse.position = Vector3(-1, 0, 4)
	await walk(KEY_W, 30)
	check(challenge.ink == 6)
	toggle()
	await walk(KEY_A, 45)
	toggle()
	check(challenge.ink == 6)
	await walk(KEY_D, 30)
	check(challenge.ink == 5 and challenge.prints.get_child_count() == 1)
	await walk(KEY_A, 30)
	check(challenge.ink == 6 and challenge.prints.get_child_count() == 0)
	for loop in [[KEY_W, KEY_A, KEY_S, KEY_D], [KEY_D, KEY_W, KEY_A, KEY_S], [KEY_A, KEY_S, KEY_D, KEY_W]]:
		for i in loop.size():
			await walk(loop[i], 30)
			check(challenge.ink == (5 - i if i < 3 else 6))
		check(mouse.position.distance_to(Vector3(-1, 0, 3)) < 0.001)
		check(challenge.prints.get_child_count() == 0)
	for corner in [Vector3(-1.5, 0, 2.5), Vector3(-0.5, 0, 2.5), Vector3(-1.5, 0, 3.5)]:
		check(mouse.test_move(mouse.transform, corner - mouse.position))
	tap(KEY_H)
	game._select_hint(game.Guide.Mode.FULL)
	check(game.guide.path.back() == MazeLayout.GOAL)
	toggle()
	check(game.guide.mode == game.Guide.Mode.FULL)
	print("PASS three four-step loops, solid posts, ink recharge and guidance")
	game.new_challenge(Mode.TIMED, true)
	mouse.position = Vector3(0, 0, -1)
	await walk(KEY_W, 30)
	check(not challenge.gate_open and absf(mouse.position.z + 1.25) < 0.01)
	tap(KEY_ESCAPE)
	for i in 200:
		await physics_frame
	check(not challenge.gate_open)
	tap(KEY_ESCAPE)
	for i in 160:
		await physics_frame
	check(challenge.gate_open)
	await walk(KEY_W, 8)
	for i in 180:
		await physics_frame
	check(challenge.gate_open and challenge._notice.visible)
	for bar in challenge._bars:
		check(not bar.visible)
	await walk(KEY_W, 15)
	check(not challenge.gate_open and not challenge._notice.visible)
	game.new_challenge(Mode.TEAR, true)
	await physics_frame
	mouse.position = Vector3(0, 0, -1)
	await walk(KEY_W, 17)
	toggle()
	await walk(KEY_S, 17)
	check(challenge.gate_open)
	toggle()
	await walk(KEY_W, 30)
	check(not challenge.gate_open and challenge._notice.visible)
	await walk(KEY_S, 30)
	check(absf(mouse.position.z + 1.75) < 0.01)

func _cargo_quality() -> void:
	for mode in [Mode.DELIVERY, Mode.TEAR]:
		game.board.quality.configure(Vector3i(1, 1, 2))
		game.new_challenge(mode, false)
		tap(KEY_ESCAPE)
		game.board.quality.configure(Vector3i(1, 1, 0))
		tap(KEY_ESCAPE)
		game.mouse.position = Vector3(6, 0, -3.6)
		game.mouse.look_at(Vector3(6, 0, -4))
		await walk(KEY_W, 4)
		check(challenge.carrying)
		for level in [0, 2, 1, 0]:
			tap(KEY_ESCAPE)
			game.board.quality.configure(Vector3i(1, 1, level))
			for parcel: MeshInstance3D in challenge._parcel.get_children():
				check(parcel.mesh == game.board.whole)
			tap(KEY_ESCAPE)
			toggle()
		game._choose()
		await physics_frame
	print("PASS delivery and tear parcels follow model changes before and after pickup")

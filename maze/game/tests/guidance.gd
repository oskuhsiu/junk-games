extends "res://tests/playthrough.gd"

const Guide := preload("res://guide.gd")
const CASES := [
	[Vector2i(0, 8), Vector2i.RIGHT, Vector2i(3, 8), 28],
	[Vector2i(5, 8), Vector2i.LEFT, Vector2i(3, 8), 27],
	[Vector2i(6, 4), Vector2i.LEFT, Vector2i(4, 4), 18],
	[Vector2i(9, 2), Vector2i.DOWN, Vector2i(10, 4), 9],
	[Vector2i(11, 0), Vector2i.LEFT, Vector2i(9, 2), 17],
]

func run() -> void:
	start_game()
	await physics_frame
	game._begin(MazeLayout.tutorial(), false)
	var guide: Guide = game.guide
	var mouse: CharacterBody3D = game.mouse
	for test in CASES:
		mouse.position = Vector3(test[0].x - 6, 0, test[0].y - 4)
		await physics_frame
		guide.select(Guide.Mode.SCENT, mouse.position)
		check(guide.path == [test[0] + test[1]])
		guide.select(Guide.Mode.SECTION, mouse.position)
		check(guide.path.back() == test[2])
		guide.select(Guide.Mode.FULL, mouse.position)
		check(guide.path.size() == test[3])
		for i in guide.path.size() - 1:
			var step := guide.path[i + 1] - guide.path[i]
			for marker in [1, 3]:
				var icon := guide.get_child(i * 4 + marker) as Sprite3D
				check(icon.basis.y.is_equal_approx(Vector3(step.x, 0, step.y)))
	check(guide.turn(game.eye) == Guide.Turn.BACK)
	var continuing := guide.get_child(0) as Sprite3D
	var junction := guide.get_child(3) as Sprite3D
	var heading := junction.transform
	mouse.position.z += 1
	await physics_frame
	check(guide.path[0] == Vector2i(11, 0) and guide.path.size() == 18)
	check(is_instance_valid(continuing) and continuing.visible)
	check(is_instance_valid(junction) and junction.transform == heading)
	var original_count := guide.get_child_count()
	var detour := guide.get_child(original_count - 1) as Sprite3D
	check(detour.visible)
	mouse.position.z -= 1
	await physics_frame
	check(guide.path.size() == 17 and continuing.visible and not detour.visible)
	mouse.position.z += 1
	await physics_frame
	check(guide.get_child_count() == original_count and junction.transform == heading and detour.visible)
	tap(KEY_H)
	check(game.phase == game.Phase.HELP)
	tap(KEY_ESCAPE)
	check(guide.mode == Guide.Mode.FULL and game.phase == game.Phase.PLAYING)
	toggle()
	tap(KEY_ESCAPE)
	check(guide.mode == Guide.Mode.FULL and game.phase == game.Phase.PAUSED)
	tap(KEY_ESCAPE)
	toggle()
	guide.clear()
	tap(KEY_H)
	tap(KEY_ENTER)
	check(guide.mode == Guide.Mode.SCENT)
	mouse.position.z -= 1
	await physics_frame
	check(guide.mode == Guide.Mode.OFF)
	mouse.position = Vector3(3, 0, -2)
	await physics_frame
	guide.select(Guide.Mode.SECTION, mouse.position)
	mouse.position.z -= 1
	await physics_frame
	check(guide.mode == Guide.Mode.OFF)
	mouse.position = Vector3(-6, 0, 4.2)
	await physics_frame
	guide.select(Guide.Mode.SECTION, mouse.position)
	for i in 3:
		mouse.position.x = -5.51 + i
		await physics_frame
		check(guide.turn(game.eye) == Guide.Turn.NONE)
	mouse.position.x = -3.5
	await physics_frame
	check(guide.mode == Guide.Mode.SECTION)
	mouse.position.x += 0.01
	await physics_frame
	check(guide.mode == Guide.Mode.OFF and game.hud.ring.modulate.a > 0)
	mouse.position = Vector3(6, 0, -3.6)
	await physics_frame
	for mode in [Guide.Mode.SCENT, Guide.Mode.SECTION, Guide.Mode.FULL]:
		mouse.look_at(mouse.position + Vector3.BACK)
		guide.select(mode, mouse.position)
		check(guide.turn(game.eye) == Guide.Turn.BACK)
		mouse.look_at(mouse.position + Vector3.FORWARD)
		check(guide.turn(game.eye) == Guide.Turn.NONE)
	await walk(KEY_W, 4)
	check(game.phase == game.Phase.WON and guide.mode == Guide.Mode.OFF)
	if game.get_node("Sounds").crunch.playing:
		await game.get_node("Sounds").crunch.finished
	for tier in [MazeLayout.Tier.EASY, MazeLayout.Tier.STANDARD, MazeLayout.Tier.HARD]:
		game.new_game(tier, true, 1)
		for mode in [Guide.Mode.SCENT, Guide.Mode.SECTION, Guide.Mode.FULL]:
			guide.select(mode, mouse.position)
			check(guide.path[0] == game.board.layout.route[1])
			if mode == Guide.Mode.FULL:
				check(guide.path == game.board.layout.route.slice(1))
			guide.select(Guide.Mode.OFF, mouse.position)
			check(guide.get_child_count() == 0)
	print("PASS five landmarks, rerouting, selection, cancel, pause, turn angles, crossing and generated paths")
	if game.sounds.unfold.playing:
		await game.sounds.unfold.finished
	quit()

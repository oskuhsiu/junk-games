extends "res://tests/playthrough.gd"

const Themes := preload("res://themes.gd")

func run() -> void:
	start_game()
	await physics_frame
	game.hud.settings.pressed.emit()
	check(game.picker.visible and not game.hud.visible)
	tap(KEY_ESCAPE)
	check(not game.picker.visible and game.hud.visible)
	game._begin(MazeLayout.tutorial(), false)
	game.mouse.position = Vector3(5, 0, -4)
	await physics_frame
	game._help()
	game._select_hint(game.Guide.Mode.FULL)
	tap(KEY_ESCAPE)
	var pose: Transform3D = game.mouse.transform
	var route: Array = game.guide.path.duplicate()
	var maze: MazeLayout = game.board.layout
	for theme in range(1, Themes.SETS.size() + 1):
		game.hud.pause_settings.pressed.emit()
		check(game.picker.visible)
		var id: int = theme % Themes.SETS.size()
		game.picker._preview(id)
		game.picker._apply(id)
		check(game.board.theme_id == id and game.phase == game.Phase.PAUSED)
		check(game.guide.path == route and game.board.layout == maze)
		check(game.eye.current and game.mouse.transform == pose)
		check(game.guide.turn(game.eye) == game.Guide.Turn.BACK)
	print("PASS theme confirmation at the false exit preserves pose, pause, goal and route")
	for level in 3:
		game.board.quality.configure(Vector3i(level, 1, 0))
		game.new_game(MazeLayout.Tier.TUTORIAL, true)
		var layout: MazeLayout = game.board.layout
		var approach := layout.goal - layout.route[-2]
		game.mouse.position = layout.world(layout.goal) - Vector3(approach.x, 0, approach.y) * 0.4
		await walk(KEY_W if approach == Vector2i.UP else KEY_D, 4)
		check(game.phase == game.Phase.WON and game.board.cookie.mesh == game.board.bitten)
		check(game.hud.crumbs.get_child_count() == [0, 4, 12][level])
		if game.get_node("Sounds").crunch.playing:
			await game.get_node("Sounds").crunch.finished
		game._choose(true)
		check(game.hud.crumbs.get_child_count() == 0)
		await physics_frame
	print("PASS independent UI, material and model locks and 0/4/12 crumbs")
	quit()

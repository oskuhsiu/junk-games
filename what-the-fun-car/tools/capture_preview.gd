extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game := preload("res://scenes/main.tscn").instantiate() as RacingGame
	root.add_child(game)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/start.png")
	game.start_run()
	game.switch_view()
	for frame in range(45):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/chase.png")
	game.switch_view()
	Input.action_press("accelerate")
	for frame in range(150):
		await process_frame
	Input.action_release("accelerate")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/first-person.png")
	game.toggle_pause()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/pause.png")
	print("PASS preview: saved start, chase, first-person, pause")
	quit(0)

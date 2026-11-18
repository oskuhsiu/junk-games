extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const OUTPUT := "res://build/postcard-preview"

var game: RacingGame
var routes: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var directory_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	assert(directory_error == OK)
	var preview_record := OUTPUT.path_join("preview_record.cfg")
	var record_error := ConfigFile.new().save(preview_record)
	assert(record_error == OK)
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = preview_record
	root.add_child(game)
	RenderingServer.render_loop_enabled = false
	await _capture("grid-bay")
	game.hud.event_requested.emit()
	await _drive_course("bay")
	game.hud.selection_requested.emit()
	game.hud.course_requested.emit()
	game.hud.vehicle_requested.emit()
	await _capture("grid-mesa")
	await _drive_course("mesa")
	var manifest := FileAccess.open(OUTPUT.path_join("routes.json"), FileAccess.WRITE)
	manifest.store_string(JSON.stringify(routes, "\t"))
	manifest.close()
	print("PASS preview: captured both grids, physical laps, gate approaches and finish receipts in ", OUTPUT)
	game.queue_free()
	await process_frame
	quit(0)


func _drive_course(prefix: String) -> void:
	var track := game.track
	var points: Array = []
	for index in range(201):
		var p := track.sample_transform(track.track_length * index / 200.0).origin
		points.append([snappedf(p.x, 0.1), snappedf(p.z, 0.1)])
	var locations: Array = []
	for gate in game.gates.centres:
		locations.append([gate.x, gate.z])
	var shots := [0.045, 0.12, 0.182, 0.205, 0.31, 0.43, 0.504, 0.526, 0.63, 0.753, 0.785, 0.865, 0.948]
	var next_shot := 0
	var frames := 0
	game.start_run()
	while not game.finished and frames < 10000:
		var fraction := track.progress_at(game.car.global_position) / track.track_length
		var aim_for_gate := prefix == "bay" or fraction < 0.42 or fraction > 0.59
		Driver.drive(game, aim_for_gate)
		await physics_frame
		frames += 1
		if next_shot < shots.size() and fraction >= shots[next_shot]:
			var chase := next_shot in [1, 3, 4, 5, 7, 8, 10, 12]
			if (game.camera_mode == 1) != chase:
				game.switch_view()
			await _capture("%s-%02d" % [prefix, next_shot])
			next_shot += 1
	Driver.release()
	assert(game.finished and game.splits.size() == 3)
	await _capture(prefix + "-finish")
	routes.append({"course": RacingGame.COURSE_NAMES[game.course_index], "metres": track.track_length,
		"path": points, "gates": locations, "raw": game.lap_time, "official": game.score_time,
		"sectors": game.splits.duplicate(), "stamps": game.stamps})


func _capture(key: String) -> void:
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var error := image.save_png(OUTPUT.path_join(key + ".png"))
	assert(error == OK)

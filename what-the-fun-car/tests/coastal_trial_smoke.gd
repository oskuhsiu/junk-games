extends SceneTree

const Driver := preload("res://tools/circuit_driver.gd")

var game: RacingGame
var failures := 0
var images := OS.get_environment("WTFC_FOG_CAPTURES")


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if ok:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)


func tap(button: Button) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func pause_run() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func select_event(event: int) -> bool:
	for index in 32:
		if game.event_index == event:
			return true
		tap(game.hud._event)
	return false


func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("coastal-trial-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	var normal_density := game._environment.fog_density
	if not select_event(RacingGame.FOG_TRIAL):
		push_error("Garage did not offer the coastal trial")
		quit(1)
		return
	check(game.coastal_fog and game.hud._coastal_weather.is_visible_in_tree() and game._environment.fog_density > normal_density, "Garage offers fixed light fog on Breakwater Bay")
	var camera := game.camera_mode
	var fog_section := game._record_section()
	for weather: String in ["fog", "clear"]:
		var density := game._environment.fog_density
		tap(game.hud._drive_button)
		await physics_frame
		await capture(weather, "start")
		pause_run()
		var paused_at := game.lap_time
		for frame in 20:
			await physics_frame
		check(not game.running and game.lap_time == paused_at and game._environment.fog_density == density, weather + " pause retained time and weather")
		tap(game.hud._resume_button)
		var approach := false
		var finish := false
		for frame in 9500:
			Driver.drive(game, false)
			await physics_frame
			var progress := game.track.progress_at(game.car.global_position)
			if not approach and progress >= game.track.checkpoint_offsets[0] - 30.0:
				approach = true
				await capture(weather, "turn")
			if not finish and progress > game.track.track_length - 17.0:
				finish = true
				await capture(weather, "finish")
			if game.finished:
				break
		Driver.release()
		check(approach and finish and game.finished and game.completed_laps == 1 and game._next_checkpoint == 4 and game.splits.size() == 3 and game.camera_mode == camera, weather + " pickup crossed all ordered gates with the same camera and finished")
		check(game.hud._result_heading.text.contains(weather.to_upper()) and game._record.has_section(game._record_section()), weather + " appears on the result and has its own saved time")
		if not game.finished:
			quit(1)
			return
		tap(game.hud._retry_button)
		check(game.running and game._next_checkpoint == 0 and game._environment.fog_density == density and game.hud._lap.text.contains("01"), weather + " retry retains conditions and resets gates")
		pause_run()
		tap(game.hud._pause_garage)
		tap(game.hud._coastal_weather)
		check(game.coastal_fog == (weather == "clear"), "Garage changes the weather")
	check(fog_section.ends_with("fog_1lap_v1") and game._record.has_section(fog_section.replace("_fog_", "_clear_")), "Both condition-specific records coexist")
	tap(game.hud._drive_button)
	var skip := false
	var crossed_finish := false
	var previous := 0.0
	for frame in 9500:
		Driver.drive(game, false)
		await physics_frame
		var progress := game.track.progress_at(game.car.position)
		if not skip and progress > game.track.checkpoint_offsets[0] - 20.0:
			var pose := game.track.sample_transform(game.track.checkpoint_offsets[0] + 20.0)
			pose.origin.y += 0.75
			game.car.reset_to(pose)
			skip = true
		if skip and previous > game.track.track_length - 10.0 and progress < 10.0:
			crossed_finish = true
			break
		previous = progress
	Driver.release()
	check(crossed_finish and game.running and game.completed_laps == 0 and game._next_checkpoint == 0, "Missing the first gate prevents a finish after driving the rest of the lap")
	pause_run()
	tap(game.hud._pause_garage)
	check(select_event(1) and game.gates != null and game.coastal_trial == null and is_equal_approx(game._environment.fog_density, normal_density) and not game.hud._coastal_weather.visible and is_zero_approx(game._environment.fog_sky_affect), "Stamp Run restores clear Bay lighting and its own gates")
	tap(game.hud._course)
	check(game.course_index == 1 and is_equal_approx(game._environment.fog_density, 0.00135) and game._environment.fog_light_color == Color("f9bf9a"), "Red Mesa retains its own desert lighting")
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)


func capture(weather: String, location: String) -> void:
	check(game.hud._map.has_stamp and game.hud._accelerator.is_visible_in_tree() and game.hud._brake.is_visible_in_tree(), "%s %s shows next gate and both pedals" % [weather, location])
	if images.is_empty():
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	check(frame.save_png(images.path_join("%s-%s.png" % [weather, location])) == OK, "Saved " + weather + " " + location)

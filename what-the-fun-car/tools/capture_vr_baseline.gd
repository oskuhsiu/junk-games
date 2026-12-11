extends SceneTree

const OUTPUT := "res://build/vr-baseline"
const SAMPLE_SECONDS := 20

var output_directory: String
var game: RacingGame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The VR baseline requires a desktop OpenGL window.")
		quit(1)
		return
	root.grab_focus()
	await process_frame
	var window_size := root.size
	var run_name := "%d-%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	output_directory = OUTPUT.path_join("%dx%d" % [window_size.x, window_size.y]).path_join(run_name)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory)) != OK:
		push_error("Cannot create the VR baseline output directory.")
		quit(1)
		return
	var records := DirAccess.create_temp("wtfc-vr-baseline")
	if records == null:
		push_error("Cannot create a temporary Garage record.")
		quit(1)
		return
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = records.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	if not _capture("garage"):
		return
	game.hud._vr_button.pressed.emit()
	game.hud._vr_launch.pressed.emit()
	await process_frame
	if not _capture("countdown"):
		return
	var flight := game.vr_flight
	while flight.paused:
		if game._vr_menu_open():
			game.hud.pause_requested.emit()
		await process_frame

	var departure := flight._location
	var initial_heading := flight._heading
	var first_tick := Engine.get_physics_frames()
	var ticks := Engine.physics_ticks_per_second * SAMPLE_SECONDS
	var last_draw := Engine.get_frames_drawn()
	var previous_frame := Time.get_ticks_usec()
	var frame_intervals: Array[float] = []
	while Engine.get_physics_frames() - first_tick < ticks:
		if game._vr_menu_open():
			push_error("The VR baseline stopped when the game paused.")
			quit(1)
			return
		await process_frame
		if Engine.get_frames_drawn() != last_draw:
			last_draw = Engine.get_frames_drawn()
			var frame := Time.get_ticks_usec()
			frame_intervals.append((frame - previous_frame) / 1000.0)
			previous_frame = frame
	if frame_intervals.is_empty():
		push_error("No desktop frames were rendered during the VR baseline.")
		quit(1)
		return
	if not _capture("sightseeing"):
		return

	var eye_size := game._vr_stereo.flight_viewport.size
	frame_intervals.sort()
	var last := frame_intervals.size() - 1
	var receipt := {
		"godot": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"graphics_adapter": RenderingServer.get_video_adapter_name(),
		"window_pixels": [window_size.x, window_size.y],
		"eye_pixels": [eye_size.x, eye_size.y],
		"physics_hz": Engine.physics_ticks_per_second,
		"sample_seconds": SAMPLE_SECONDS,
		"start_metres": [departure.x, departure.y, departure.z],
		"finish_metres": [flight._location.x, flight._location.y, flight._location.z],
		"yaw_change_degrees": rad_to_deg(angle_difference(initial_heading, flight._heading)),
		"frame_count": frame_intervals.size(),
		"frame_interval_ms": {
			"median": frame_intervals[floori(last * 0.5)],
			"p95": frame_intervals[floori(last * 0.95)],
			"max": frame_intervals.back(),
		},
	}
	game.hud.pause_requested.emit()
	if not _capture("pause"):
		return
	game.hud.vr_garage_requested.emit()
	game.hud._fly_button.pressed.emit()
	game.hud._vehicle_flight_button.pressed.emit()
	await process_frame
	if not _capture("ordinary-fly"):
		return
	var receipt_path := output_directory.path_join("baseline.json")
	var pending_receipt := receipt_path + ".tmp"
	var manifest := FileAccess.open(pending_receipt, FileAccess.WRITE)
	if manifest == null:
		push_error("Cannot open %s: %s" % [pending_receipt, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	var stored := manifest.store_string(JSON.stringify(receipt, "\t") + "\n")
	manifest.close()
	var receipt_error := DirAccess.rename_absolute(pending_receipt, receipt_path) if stored else ERR_FILE_CANT_WRITE
	if receipt_error != OK:
		push_error("Cannot write %s: %s" % [receipt_path, error_string(receipt_error)])
		quit(1)
		return
	print("VR baseline saved to ", output_directory)
	print(JSON.stringify(receipt))
	game.hud.flight_garage_requested.emit()
	game.queue_free()
	await process_frame
	quit(0)


func _capture(label: String) -> bool:
	RenderingServer.force_draw(false)
	var path := output_directory.path_join(label + ".png")
	var result := root.get_texture().get_image().save_png(path)
	if result != OK:
		push_error("Cannot save %s: %s" % [path, error_string(result)])
		quit(1)
		return false
	return true

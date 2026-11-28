extends SceneTree

const SunlitRoom = preload("res://scripts/sunlit_room.gd")
const Props = preload("res://scripts/sunlit_room_props.gd")

var game: RacingGame
var record_path := "res://build/sunlit-room-smoke-%d.cfg" % OS.get_process_id()
var pictures_dir := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures_dir = arg.trim_prefix("--pictures=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	if not pictures_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(pictures_dir)
	var saved := ConfigFile.new()
	saved.save(record_path)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	await _frames(4)
	for scenario: Callable in [
		_verify_picker_and_entry,
		_verify_carpet_tunnel_and_relic,
		_verify_under_desk_and_ramp3,
		_verify_book_climb_to_windowsill,
		_verify_lookout_and_leap,
		_verify_toys_and_restart,
		_verify_aircraft_taxi,
	]:
		if await scenario.call() != true:
			_check(false, "Scenario did not complete: " + scenario.get_method())
			break
	Input.action_release("accelerate")
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Sunlit Room: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_picker_and_entry() -> bool:
	game.hud._free_drive_button.pressed.emit()
	await process_frame
	var picker := game.hud._pages.get("free_drive_select") as Control
	if not _check(picker != null and picker.is_visible_in_tree(), "Free Drive picker opens"):
		return false
	var choices: Array[Button] = []
	for node_name: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "Garage"]:
		var btn := picker.get_node_or_null(NodePath(node_name)) as Button
		if not _check(btn != null and btn.is_visible_in_tree() and not btn.disabled, "Picker exposes %s" % node_name):
			return false
		_check(Rect2(Vector2.ZERO, picker.size).encloses(btn.get_rect()), "%s fits inside picker" % node_name)
		for prev in choices:
			_check(not prev.get_rect().intersects(btn.get_rect()), "%s and %s do not overlap" % [prev.name, btn.name])
		choices.append(btn)
	await _capture("00-free-drive-picker")
	(picker.get_node("SunlitRoom") as Button).pressed.emit()
	await _frames(35)
	_check(game.free_drive and game.running and game.track is SunlitRoom, "Sunlit Room starts Free Drive")
	_check(game.track.name == "SunlitRoom" and game.track.find_child("SunlitRoomTerrain", false, false) is MeshInstance3D, "Sunlit Room loads terrain mesh")
	_check(game.car.position.distance_to(SunlitRoom.SPAWN) < 1.5 and game.car.grounded, "Sunlit Room starts at grounded spawn")
	_check(game.hud._lap.text == "BLOCK CANYON", "Starts in Block Canyon district", {"district": game.hud._lap.text})
	_check(game.hud._map.open_area and game.hud._map.street_lines.size() == 4, "Minimap draws all 4 room route lines")
	await _capture("01-spawn-block-canyon")
	var start_pos := game.car.position
	await _accelerate(110)
	_check(start_pos.z - game.car.position.z > 12.0 and game.car.grounded, "Drives smoothly straight ahead from spawn", {"pos": str(game.car.position)})
	return true


func _verify_carpet_tunnel_and_relic() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(-66.0, 0.76, 38.0), 0.0)
	_check(game.hud._lap.text == "CARPET MEADOW", "Updates district to Carpet Meadow", {"district": game.hud._lap.text})
	await _capture("02-carpet-meadow-tunnel")
	await _accelerate(240)
	_check(game.car.position.z < -4.0 and game.car.grounded, "Drives cleanly through the cardboard arch tunnel", {"pos": str(game.car.position)})
	_check(room.relics_collected >= 1, "Collects Relic #1 in front of the arch tunnel", {"relics": room.relics_collected})
	return true


func _verify_under_desk_and_ramp3() -> bool:
	var room := game.track as SunlitRoom
	var before_relics := room.relics_collected
	await _place_at(Vector3(94.0, 0.76, 36.0), 0.0)
	_check(game.hud._lap.text == "UNDER-DESK VALLEY", "Updates district to Under-Desk Valley", {"district": game.hud._lap.text})
	await _accelerate(110)
	_check(room.relics_collected > before_relics, "Collects Paperclip Badge relic under desk", {"relics": room.relics_collected})
	before_relics = room.relics_collected
	await _place_at(Vector3(74.0, 0.76, 0.0), 0.0)
	await _capture("03-under-desk-lamp-ramp")
	await _accelerate(210)
	await _frames(20)
	_check(game.car.position.y > 4.9 and game.car.position.z < -34.0 and game.car.grounded, "Climbs Ruler Ramp #3 onto Blue Book plateau", {"pos": str(game.car.position)})
	_check(room.relics_collected > before_relics, "Collects Sunlit Lamp Box relic atop Blue Book", {"relics": room.relics_collected})
	return true


func _verify_book_climb_to_windowsill() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(14.0, 0.76, 12.0), 0.0)
	await _capture("04-ruler-ramp-1")
	await _accelerate(225)
	_check(game.car.position.y > 4.9 and game.car.position.z < -22.0 and game.car.grounded, "Climbs Ruler Ramp #1 onto Red Book", {"pos": str(game.car.position)})
	_check(game.hud._lap.text == "BOOK MOUNTAIN RUINS", "Updates district to Book Mountain Ruins", {"district": game.hud._lap.text})
	await _place_at(Vector3(14.0, 5.36, -40.0), PI * 0.5)
	await _accelerate(220)
	_check(game.car.position.y > 7.9 and game.car.position.x < -16.0 and game.car.grounded, "Climbs Book Bridge Ramp onto STAR ATLAS", {"pos": str(game.car.position)})
	await _place_at(Vector3(-34.0, 8.36, -42.0), 0.0)
	await _capture("05-star-atlas-ramp-2")
	await _accelerate(250)
	_check(game.car.position.y > Props.SILL_Y + 0.2 and game.car.position.z < Props.SILL_Z_FRONT and game.car.grounded, "Climbs Ruler Ramp #2 onto Sunlit Windowsill", {"pos": str(game.car.position)})
	_check(game.hud._lap.text == "SUNLIT WINDOWSILL", "Updates district to Sunlit Windowsill", {"district": game.hud._lap.text})
	_check(room.visited_zones.size() == SunlitRoom.TOTAL_ZONES, "Records all 5 zones visited", {"zones": room.visited_zones.keys()})
	await _capture("06-sunlit-windowsill")
	return true


func _verify_lookout_and_leap() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(-24.0, Props.SILL_Y + 0.76, -94.0), -2.35)
	await _frames(8)
	if not game.running:
		game.start_run()
		await _frames(4)
	_check(room.near_lookout(game.car.global_position), "Detects proximity to Windowsill Lookout cone")
	_check(game.hud._work_button.visible and game.hud._work_button.text.contains("PANORAMA"), "Shows PANORAMA context action at lookout", {"button": game.hud._work_button.text})
	await _capture("07-windowsill-panorama")
	game.hud.work_requested.emit()
	await _frames(4)
	_check(game.hud._overlay_kind == "photo" and not game.running, "PANORAMA action opens Photo Mode")
	game.hud.close_orbit()
	await process_frame
	game.start_run()
	await _frames(4)
	await _place_at(Vector3(-24.0, Props.SILL_Y + 0.76, -92.0), PI)
	await _accelerate(160)
	await _frames(60)
	_check(game.car.position.y < 9.0 and game.car.damage < 1.0 and game.car.grounded, "Leaping off the Sunlit Windowsill lands drivable without wrecking", {"pos": str(game.car.position), "damage": game.car.damage})
	return true


func _verify_toys_and_restart() -> bool:
	var room := game.track as SunlitRoom
	var marble := room._loose_toys[0]
	var start_origin := room._loose_toy_starts[0].origin
	await _place_at(Vector3(-2.0, 0.76, 58.0), 0.0)
	await _accelerate(120)
	_check(marble.global_position.distance_to(start_origin) > 1.0, "Car rolls loose glass marble across floor", {"moved_m": marble.global_position.distance_to(start_origin)})
	await _capture_overview()
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.restart_requested.emit()
	await _frames(95)
	_check(game.running and game.car.position.distance_to(SunlitRoom.SPAWN) < 1.5, "Restart returns car to spawn")
	_check(room.relics_collected == 0 and room.visited_zones.size() == 1, "Restart resets relics and zone discovery")
	_check(marble.global_position.distance_to(start_origin) < 0.3 and game.car.damage == 0.0, "Restart restores loose toys and clears car damage")
	return true


func _verify_aircraft_taxi() -> bool:
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.selection_requested.emit()
	await process_frame
	await _capture("09-sunlit-garage-ticket")
	var target := RacingGame.VEHICLE_IDS.find("airfield_plane")
	while game.vehicle_index != target:
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud._drive_button.pressed.emit()
	await _frames(35)
	var before := game.car.global_position
	_check(game.car.is_aircraft and game.car.grounded and before.distance_to(SunlitRoom.AIRFIELD_SPAWN) < 1.5, "Aircraft starts grounded at clear runway floor spawn", {"pos": str(before)})
	await _accelerate(150)
	_check(before.z - game.car.global_position.z > 14.0 and game.car.grounded, "Aircraft taxis smoothly across the room floor", {"dist": before.z - game.car.global_position.z})
	return true


func _capture_overview() -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var saved_cam := game.camera.global_transform
	var saved_fov := game.camera.fov
	game.set_process(false)
	game.camera.fov = 58.0
	game.camera.global_position = Vector3(-92.0, 56.0, 86.0)
	game.camera.look_at(Vector3(10.0, 8.0, -34.0), Vector3.UP)
	await _capture("08-room-overview")
	game.camera.global_transform = saved_cam
	game.camera.fov = saved_fov
	game.set_process(true)


func _place_at(pos: Vector3, yaw: float) -> void:
	if not game.running and game._started:
		game.start_run()
	await physics_frame
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	game._camera_initialized = false
	await _frames(20)


func _accelerate(count: int) -> void:
	if not game.running and game._started:
		game.start_run()
	Input.action_press("accelerate")
	for i in count:
		if not game.running and game._started:
			game.start_run()
		await physics_frame
	Input.action_release("accelerate")


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _capture(key: String) -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(pictures_dir.path_join(key + ".png")) == OK, "Saved capture " + key)


func _check(condition: bool, label: String, details: Dictionary = {}) -> bool:
	checks += 1
	if condition:
		print("PASS ", label, " ", details)
	else:
		failures += 1
		push_error("FAIL %s %s" % [label, details])
	return condition

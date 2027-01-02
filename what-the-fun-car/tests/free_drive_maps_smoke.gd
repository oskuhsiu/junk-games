extends SceneTree

const TownLayout = preload("res://scripts/port_alder_layout.gd")
const Driver = preload("res://tools/road_input.gd")
const RACE_SECTION := "red_mesa_v1/rally_pickup_v1/stamp_run_1lap_v1"
const TRIAL_SECTION := "road_trial/passenger_van/harbor_slalom_v1"
const RACE_BEST := 84.25
const TRIAL_BEST := "00:31.40"
const DESTINATIONS := {
	"CopperBasin": {
		"spawn": Vector2(-256, 216),
		"district": "SCALE HOUSE",
		"next_district": "QUARRY FLOOR",
		"district_point": Vector2(0, 0),
		"hill": Vector2(-256, 116),
		"wall_runup": Vector2(-260, 110),
		"wall": &"QuarryScaleHouse",
	},
	"PinePass": {
		"spawn": Vector2(-104, 232),
		"district": "TRAILHEAD",
		"next_district": "HIGH PASS",
		"district_point": Vector2(232, -144),
		"hill": Vector2(-104, 157),
		"wall_runup": Vector2(-103, 132),
		"wall": &"RangerLodge",
	},
}

var game: RacingGame
var record_path := "res://build/free-drive-maps-smoke-%d.cfg" % OS.get_process_id()
var record_before := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute("res://build") != OK:
		push_error("Could not create the Free Drive smoke test output directory")
		quit(1)
		return
	var saved := ConfigFile.new()
	saved.set_value(RACE_SECTION, "best_lap_seconds", RACE_BEST)
	saved.set_value(TRIAL_SECTION, "summary", TRIAL_BEST)
	if saved.save(record_path) != OK:
		push_error("Could not create isolated Free Drive records")
		quit(1)
		return
	record_before = FileAccess.get_file_as_string(record_path)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	await process_frame
	for scenario: Callable in [_verify_picker_and_port, _verify_market_radio, _verify_new_destinations, _verify_alder_vale, _verify_zhushan, _verify_aircraft, _verify_scooter_exit]:
		if await scenario.call() != true:
			_check(false, "Scenario did not complete: " + scenario.get_method())
			break
	_check(FileAccess.get_file_as_string(record_path) == record_before, "Race and Road Trial records remain byte-for-byte intact")
	Input.action_release("accelerate")
	DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("Free Drive maps: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_picker_and_port() -> bool:
	await _frames(4)
	_check(game.free_drive and not game.running and game.hud._overlay_kind == "start", "The game opens in the Garage")
	_check(game.audio.score._garage.playing and game.audio.score._garage.bus == &"Music", "The original Garage score plays on Music")
	var original_track := game.track
	var picker := await _open_picker()
	if picker == null:
		return false
	_check(game.free_drive and game.track == original_track, "Opening the picker leaves the current map loaded")
	var choices: Array[Button] = []
	for node_name: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "MetroCity", "AlderValeRailway", "ZhushanStreets", "Garage"]:
		var choice := picker.get_node_or_null(NodePath(node_name)) as Button
		if not _check(choice != null and choice.is_visible_in_tree() and not choice.disabled and choice.focus_mode != Control.FOCUS_NONE, "Picker exposes %s as an enabled, keyboard-focusable button" % node_name):
			return false
		_check(Rect2(Vector2.ZERO, picker.size).encloses(choice.get_rect()), "%s button fits inside the picker" % node_name)
		for previous in choices:
			_check(not previous.get_rect().intersects(choice.get_rect()), "%s and %s have separate hit regions" % [previous.name, choice.name])
		choices.append(choice)
	var metro_details := picker.get_node("MetroCityDetails") as Label
	var alder_choice := picker.get_node("AlderValeRailway") as Button
	_check(metro_details.get_visible_line_count() == 2 and metro_details.get_rect().end.y <= alder_choice.position.y, "Both lines of Metro City details fit above the Alder Vale button", {"details_bottom": metro_details.get_rect().end.y, "button_top": alder_choice.position.y})
	var focused := root.gui_get_focus_owner()
	_check(focused in choices, "Keyboard focus starts on a visible picker button")
	await _key(KEY_TAB)
	_check(root.gui_get_focus_owner() in choices and root.gui_get_focus_owner() != focused, "Tab moves keyboard focus through the picker")
	await _key(KEY_ESCAPE)
	_check(game.hud._overlay_kind == "start" and game.track == original_track and not game.running, "Escape returns to the unchanged Garage")
	picker = await _open_picker()
	if picker == null:
		return false
	await _touch(choices.back())
	_check(game.hud._overlay_kind == "start" and game.free_drive and game.track == original_track, "A touch on the Garage button returns to the Garage")
	game.hud.free_drive_requested.emit()
	await _frames(35)
	_check(game.free_drive and game.running and _point(game.car.position).distance_to(_point(TownLayout.SPAWN)) < 1.5, "The existing Free Drive signal still starts default Port Alder")
	if not await _return_to_garage():
		return false
	picker = await _open_picker()
	if picker == null or not await _choose(picker, "PortAlder"):
		return false
	_check(game.car.position.distance_to(TownLayout.SPAWN) < 1.5 and game.car.grounded, "Port Alder retains its ground vehicle spawn")
	_check(game.hud._lap.text == "MARKET SQUARE" and game.hud._map.course_bounds == TownLayout.BOUNDS, "Port Alder retains its town district and minimap bounds")
	for route: Array in TownLayout.AIRFIELD_MAP_LINES:
		_check(game.hud._map.streets.has(route), "Port Alder retains airfield map line %s" % [route])
	return true


func _verify_market_radio() -> bool:
	var market := _point(TownLayout.MARKET_SIGN)
	var radio := game.audio.market_radio
	var caption := game.hud._market_caption
	var master := AudioServer.get_bus_index(&"Master")
	_check(game.audio.score._drive.playing and game.audio.score._drive.bus == &"Music", "The original road score plays on Music")
	_check(not AudioServer.is_bus_mute(master) and not game._market_radio_played and not radio.playing and not caption.is_visible_in_tree(), "The unmuted run starts outside the market broadcast")
	await _place(Vector2(-2.0, 56.0))
	if not _check(await _drive_to_market(), "Driving across the sign's 25 m radius starts the broadcast"):
		return false
	_check(_point(game.car.position).distance_to(market) <= 25.0 and game._market_caption_remaining > 7.9 and radio.playing and caption.is_visible_in_tree(), "Entering the radius plays the one-shot ident and displays the eight-second caption")
	var label := caption.get_child(0) as Label
	_check(label.get_line_count() == 2 and label.text.contains("fish stall"), "The caption contains the station and the lost-and-found notice on two lines")
	var bounds := caption.get_global_rect()
	var telemetry_clear := not bounds.intersects(game.hud._map.get_global_rect()) and not bounds.intersects(game.hud._timing.get_global_rect())
	var pedals_clear := true
	for pedal: TouchScreenButton in [game.hud._brake, game.hud._accelerator]:
		pedals_clear = pedals_clear and pedal.is_visible_in_tree() and not bounds.intersects(Rect2(pedal.position, pedal.texture_normal.get_size() * pedal.scale))
	var road_ahead := game.car.global_position - game.car.global_basis.z * 10.0
	_check(telemetry_clear and pedals_clear and not bounds.has_point(game.camera.unproject_position(road_ahead)) and caption.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The caption leaves the map, road ahead, telemetry and pedals clear")
	OS.delay_msec(150)
	await process_frame
	_check(radio.get_playback_position() > 0.0, "The unmuted radio stream advances on the Master bus")
	if not await _pause():
		return false
	var remaining := game._market_caption_remaining
	OS.delay_msec(80)
	await process_frame
	var position := radio.get_playback_position()
	OS.delay_msec(200)
	await _frames(20)
	var paused_position := radio.get_playback_position()
	_check(radio.stream_paused and absf(paused_position - position) < 0.04, "Pausing freezes the radio playback position", {"before": position, "after": paused_position})
	_check(game._market_caption_remaining == remaining and not caption.is_visible_in_tree(), "Pausing freezes the caption clock behind the pause menu")
	await _key(KEY_P)
	OS.delay_msec(130)
	await _frames(8)
	_check(not radio.stream_paused and radio.get_playback_position() > position and game._market_caption_remaining < remaining and caption.is_visible_in_tree(), "Resuming continues both the ident and the caption")
	var motion := game.car.global_position
	await _accelerate(12)
	_check(game.car.global_position.distance_to(motion) > 0.2 and caption.is_visible_in_tree(), "Driving continues while the caption is visible")

	await _place(Vector2(-2.0, 43.0))
	_check(game._market_radio_played and _point(game.car.position).distance_to(market) > 25.0, "The car can leave the broadcast radius")
	var deadline := game._market_caption_remaining
	await _accelerate(135)
	_check(_point(game.car.position).distance_to(market) <= 25.0 and game._market_caption_remaining < deadline - 1.5, "Same-run reentry keeps the original caption deadline", {"distance_m": _point(game.car.position).distance_to(market), "before_s": deadline, "after_s": game._market_caption_remaining})
	await _frames(maxi(1, floori(game._market_caption_remaining * 60.0) - 12))
	_check(caption.is_visible_in_tree(), "The caption remains until its original deadline")
	await _frames(20)
	_check(game._market_caption_remaining == 0.0 and not caption.is_visible_in_tree(), "The caption clears after eight seconds of driving")

	await _key(KEY_R)
	_check(not game._market_radio_played and not radio.playing and not caption.is_visible_in_tree(), "Restart clears the previous broadcast")
	RaceAudio.set_volume(0.0)
	await _place(Vector2(-2.0, 56.0))
	_check(await _drive_to_market() and AudioServer.is_bus_mute(master) and caption.is_visible_in_tree(), "Restart permits another trigger and muted audio still shows the caption")
	RaceAudio.set_volume(1.0)
	if not await _pause():
		return false
	var picker := await _open_picker(true)
	if picker == null or not await _choose(picker, "CopperBasin"):
		return false
	_check(not game._market_radio_played and not radio.playing and not caption.is_visible_in_tree(), "Changing maps clears the audio and caption")
	if not await _pause():
		return false
	picker = await _open_picker(true)
	if picker == null or not await _choose(picker, "PortAlder"):
		return false
	await _place(Vector2(-2.0, 56.0))
	if not await _drive_to_market() or not await _pause() or not _open_destination_garage():
		return false
	_check(not game._market_radio_played and not radio.playing and not caption.is_visible_in_tree(), "Returning to the destination Garage immediately clears the broadcast")
	await _frames(30)
	_check(game.audio.score._garage.playing, "Garage music still plays after the market broadcast")
	if not _press(game.hud._drive_button, "Destination Drive"):
		return false
	await _frames(35)
	return true


func _drive_to_market() -> bool:
	Input.action_press("accelerate_third")
	for frame in 200:
		if game._market_radio_played:
			break
		await physics_frame
	Input.action_release("accelerate_third")
	await process_frame
	return game._market_radio_played


func _verify_new_destinations() -> bool:
	var previous_lines: Array = game.hud._map.street_lines.duplicate()
	for destination: String in DESTINATIONS:
		if not await _pause():
			return false
		var origin_track := game.track
		var car_pose := game.car.global_transform
		var trip := game.distance_driven
		var picker := await _open_picker(true)
		if picker == null or not _press(picker.get_node_or_null("Garage") as Button, "Back"):
			return false
		_check(game.hud._overlay_kind == "pause" and game.track == origin_track and not game.running and game.car.global_transform.is_equal_approx(car_pose) and game.distance_driven == trip, "Canceling Change Map preserves the current paused drive")
		var from_garage := destination == "PinePass"
		if from_garage and not _open_destination_garage():
			return false
		picker = await _open_picker(not from_garage)
		if picker == null or not await _choose(picker, destination):
			return false
		var map: Dictionary = DESTINATIONS[destination]
		var spawn := game.track.get_spawn_transform()
		_check(_point(spawn.origin).distance_to(map.spawn) < 0.1 and game.car.position.distance_to(spawn.origin) < 1.5 and game.car.grounded, "%s starts at its own grounded car spawn" % destination)
		_check(game.track.name == destination and game.track.find_child(destination + "Terrain", false, false) is MeshInstance3D, "%s loads the destination terrain geometry" % destination)
		_check(game.hud._lap.text == map.district, "%s shows its starting district" % destination, {"district": game.hud._lap.text})
		var bounds: Rect2 = game.hud._map.course_bounds
		var lines: Array = game.hud._map.street_lines
		_check(lines != previous_lines and bounds.has_point(map.spawn) and lines.size() >= 2, "%s draws its own route network within its bounds" % destination, {"bounds": str(bounds), "lines": lines.size()})
		previous_lines = lines.duplicate()
		var first := game.car.position
		var marker: Vector2 = game.hud._map.car_position
		await _accelerate(165)
		var travelled := _point(game.car.position).distance_to(_point(first))
		_check(first.z - game.car.position.z > 17.0 and absf(game.car.position.x - first.x) < 3.0 and game.car.grounded, "%s supports live straight-road driving from spawn" % destination, {"distance_m": travelled, "position": str(game.car.position)})
		_check(absf(game.distance_driven - travelled) < 3.0 and game.hud._time.text == "%.2f KM" % (game.distance_driven / 1000.0) and game.hud._map.car_position.distance_to(_point(game.car.position)) < 2.0 and game.hud._map.car_position.distance_to(marker) > 17.0 and game.hud._map.heading.dot(Vector2.UP) > 0.95, "%s updates distance, minimap marker and heading while driving" % destination, {"distance_m": game.distance_driven, "hud": game.hud._time.text})
		_check(game.lap_time == 0.0, "%s driving does not advance event scoring" % destination)
		var shoulder: Vector2 = map.spawn + Vector2(13, -5)
		await _place(shoulder)
		first = game.car.position
		await _accelerate(140)
		_check(first.z - game.car.position.z > 12.0 and absf(game.car.position.x - first.x) < 4.0 and game.car.grounded, "%s has a physically drivable shoulder beside the road" % destination, {"distance_m": first.z - game.car.position.z, "position": str(game.car.position)})
		await _place(map.hill)
		first = game.car.position
		await _accelerate(210)
		_check(first.z - game.car.position.z > 22.0 and game.car.position.y - first.y > 1.0 and game.car.grounded, "%s climbs the road and keeps ground contact" % destination, {"distance_m": first.z - game.car.position.z, "climb_m": game.car.position.y - first.y, "position": str(game.car.position)})
		await _place(map.district_point)
		_check(game.hud._lap.text == map.next_district, "%s updates its district label across the map" % destination, {"district": game.hud._lap.text})
		if not await _verify_impact_and_restart(destination, map):
			return false
	return await _return_to_garage()


func _verify_impact_and_restart(destination: String, map: Dictionary) -> bool:
	var cone_point: Vector2 = map.spawn + Vector2(8, -48)
	var cone: RigidBody3D
	var prop_start: Transform3D
	for index in game.track.road_props.size():
		if _point(game.track._prop_starts[index].origin).distance_to(cone_point) < 0.15:
			cone = game.track.road_props[index]
			prop_start = game.track._prop_starts[index]
			break
	if not _check(cone != null and cone.has_method(&"apply_crash_impact"), "%s has a breakable roadside cone at the approach" % destination):
		return false
	await _place(cone_point + Vector2(0, 20))
	var hits: Array[float] = []
	var watch := func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body == cone:
			hits.append(strength)
	game.car.free_drive_impact.connect(watch)
	await _accelerate(175)
	game.car.free_drive_impact.disconnect(watch)
	_check(not hits.is_empty() and cone.get(&"broken") and cone.get(&"wreck_mesh") != null and cone.global_position.distance_to(prop_start.origin) > 0.45, "%s car contact breaks and moves the cone" % destination, {"hits": hits, "cone_moved_m": cone.global_position.distance_to(prop_start.origin)})
	await _verify_car_damage(destination, map.wall_runup, map.wall)
	var original_track := game.track
	if not await _pause() or not _press(_button_with_text(game.hud._pages["pause"], "RESTART"), "Restart"):
		return false
	await _frames(35)
	_check(game.running and game.free_drive and game.track == original_track and game.car.position.distance_to(game.track.get_spawn_transform().origin) < 1.5, "%s restarts at the same destination and spawn" % destination)
	_check(not cone.get(&"broken") and cone.get(&"wreck_mesh") == null and cone.get(&"collider").shape == cone.get(&"intact_shape") and cone.position.distance_to(prop_start.origin) < 0.5, "%s restart restores cone mesh, collider and placement" % destination)
	_check(game.car.damage == 0.0 and not game.hud._best.visible and game.distance_driven < 1.0 and game.hud._time.text == "0.00 KM", "%s restart clears damage and distance" % destination)
	return true


func _verify_alder_vale() -> bool:
	var original_vehicle: String = RacingGame.VEHICLE_IDS[game.vehicle_index]
	for vehicle: String in ["city_hatch", "concrete_mixer"]:
		await _select_vehicle(vehicle)
		var picker := await _open_picker()
		if picker == null:
			return false
		var button := picker.get_node_or_null("AlderValeRailway") as Button
		if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Alder Vale Railway is available for " + vehicle):
			return false
		if vehicle == "city_hatch":
			button.grab_focus()
			await _key(KEY_ENTER)
		else:
			await _touch(button)
		await _frames(35)
		var crossing := game.track.get_node_or_null("LevelCrossings/OrchardLane") as Node3D
		if not _check(game.running and game.free_drive and game.railway == null and crossing != null, "The Free Drive picker launches Alder Vale road mode"):
			return false
		var spawn := game.track.get_spawn_transform().origin
		var before := crossing.to_local(game.car.global_position)
		var map := game.hud._map
		_check(RacingGame.VEHICLE_IDS[game.car.vehicle_index] == vehicle and game.car.grounded and _point(spawn).distance_to(_point(game.car.global_position)) < 1.0 and before.x < -30.0 and absf(before.z) < 2.5, vehicle + " starts grounded on its Orchard Lane approach", {"spawn_in_crossing": str(before)})
		_check(map.course_bounds.has_point(_point(spawn)) and game.hud._lap.text == "ORCHARD LANE" and game.hud._speed_group.is_visible_in_tree() and map.is_visible_in_tree(), "The road HUD shows the crossing and map from spawn")
		if vehicle == "city_hatch":
			await physics_frame
			var connector: Array = map.streets.back()
			var supported := true
			for point: Vector2 in connector:
				var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, 1.0, point.y), Vector3(point.x, 0.0, point.y))
				var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
				supported = supported and not hit.is_empty()
			var second_crossing := game.track.get_node("LevelCrossings/SunbrookRd") as Node3D
			_check(supported and connector.size() > 2 and absf(crossing.to_local(Vector3(connector[0].x, 0.0, connector[0].y)).x - 66.0) < 1.0 and absf(second_crossing.to_local(Vector3(connector[-1].x, 0.0, connector[-1].y)).x - 82.0) < 1.0, "The mapped connector joins both grade crossings and every sample has road collision")
		var input: InputEvent
		if vehicle == "city_hatch":
			var key := InputEventKey.new()
			key.physical_keycode = KEY_W
			input = key
		else:
			var touch := InputEventScreenTouch.new()
			touch.index = 1
			var pedal := game.hud._accelerator
			touch.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
			input = touch
		_alder_accelerator(input, true)
		_check(Input.is_action_pressed("accelerate"), vehicle + " receives accelerator input")
		var on_deck := false
		var airborne_frames := 0
		var crossed_in_lane := true
		for frame in 700:
			await physics_frame
			var position := crossing.to_local(game.car.global_position)
			if absf(position.x) < 4.0:
				on_deck = true
				airborne_frames += int(not game.car.grounded)
				crossed_in_lane = crossed_in_lane and absf(position.z) < 3.8
			if position.x > 16.0:
				break
		_alder_accelerator(input.duplicate(), false)
		await process_frame
		var after := crossing.to_local(game.car.global_position)
		_check(on_deck and crossed_in_lane and airborne_frames <= 3 and after.x > 16.0 and absf(after.z) < 3.8 and game.car.grounded and game.car.damage == 0.0, vehicle + " drives across Orchard Lane and remains supported by the road", {"crossing_local": str(after), "airborne_frames": airborne_frames})
		_check(game.hud._speed.text.to_int() > 0 and map.heading.dot(_point(crossing.global_basis.x)) > 0.95 and map.car_position.distance_to(_point(game.car.global_position)) < 2.0 and map.car_position.distance_to(_point(spawn)) > 45.0, "The speed and minimap track the live crossing")
		if not await _pause():
			return false
		var paused_pose := game.car.global_transform
		var trip := game.distance_driven
		await _frames(10)
		_check(game.car.global_transform.is_equal_approx(paused_pose) and is_equal_approx(game.distance_driven, trip), "Pause holds the car and odometer beyond the crossing")
		await _touch(game.hud._resume_button)
		await _frames(8)
		_check(game.running and game.distance_driven > trip and game.car.global_position.distance_to(paused_pose.origin) > 0.1, "Touch Resume restores road driving from the paused position")
		if not await _pause() or not _press(_button_with_text(game.hud._pages["pause"], "RESTART"), "Restart Alder Vale"):
			return false
		await _frames(35)
		_check(game.running and game.car.grounded and _point(game.car.global_position).distance_to(_point(spawn)) < 1.0 and game.distance_driven < 1.0 and RacingGame.VEHICLE_IDS[game.car.vehicle_index] == vehicle, "Restart returns the selected vehicle to its original road spawn")
		if vehicle == "city_hatch":
			if not await _pause() or not _open_destination_garage():
				return false
			await _verify_alder_garage_title()
			if not _press(game.hud._drive_button, "Explore Alder Vale again"):
				return false
		if not await _return_to_garage():
			return false
	_check(game.hud._start_line_one.get_theme_font_size("font_size") == 92, "The Garage retains the fitted Alder Vale title")
	await _select_vehicle(original_vehicle)
	return true


func _verify_alder_garage_title() -> void:
	var language := AppLocale.mode
	var first := game.hud._start_line_one
	var second := game.hud._start_line_two
	await process_frame
	_check(first.text == "ALDER VALE" and second.text == "RAILWAY" and first.get_rect().end.x <= 440.0, "The full English Alder Vale heading fits inside the Garage title width", {"first_line_right": first.get_rect().end.x})
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	game.hud.refresh_language()
	await process_frame
	_check(first.text + second.text == AppLocale.t("Alder Vale Railway") and first.get_theme_font_size("font_size") == 74 and second.get_theme_font_size("font_size") == 76, "Changing to Traditional Chinese preserves the full map heading and its title sizes")
	AppLocale.set_mode(language)
	game.hud.refresh_language()
	await process_frame
	_check(first.text == "ALDER VALE" and second.text == "RAILWAY" and first.get_rect().end.x <= 440.0, "Switching back to English restores the fitted two-line heading")


func _alder_accelerator(input: InputEvent, pressed: bool) -> void:
	input.set(&"pressed", pressed)
	if input is InputEventScreenTouch:
		root.push_input(input, true)
	else:
		Input.parse_input_event(input)
		Input.flush_buffered_events()


func _verify_car_damage(destination: String, runup: Vector2, wall: StringName) -> void:
	await _place(runup, -PI * 0.5)
	var impacts: Array[float] = []
	var watch := func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body is StaticBody3D and body.name == wall:
			impacts.append(strength)
	game.car.free_drive_impact.connect(watch)
	await _accelerate(220)
	game.car.free_drive_impact.disconnect(watch)
	_check(not impacts.is_empty() and game.car.damage > 0.0 and game.hud._best.visible, "%s car takes damage from a native fixed-object impact" % destination, {"damage": game.car.damage, "target": wall, "impacts": impacts, "position": str(game.car.position)})


func _verify_zhushan() -> bool:
	var picker := await _open_picker()
	if picker == null or not await _choose(picker, "ZhushanStreets"):
		return false
	var start := game.car.position
	_check(game.car.grounded and game.hud._lap.text == "ZHUSHAN ROAD" and (-game.car.global_basis.z).dot(Vector3(0.84, 0, -0.54)) > 0.99, "Zhushan starts facing northeast along the one-way market street")
	var bounds := game.hud._map.course_bounds
	_check(bounds.has_point(Vector2(-995, 282)) and bounds.has_point(Vector2(897, -558)) and bounds.has_point(Vector2(-244, 723)), "The minimap covers Jianguo Second Road, the eastern junction of Route 3 and Dazhi Bridge")
	await _accelerate(285)
	_check(game.car.grounded and game.car.position.x > 0 and game.car.damage == 0.0 and game.hud._lap.text == "ZHUSHAN ROAD", "The pickup can drive through the Xiaheng intersection to Lianxing Temple")
	var frontage := PhysicsRayQueryParameters3D.create(Vector3(3, 2, 13), Vector3(-3, 2, 1))
	var wall := game.get_world_3d().direct_space_state.intersect_ray(frontage)
	_check(not wall.is_empty() and absf(wall.normal.y) < 0.1 and frontage.from.distance_to(wall.position) > 4.0, "The temple wall is solid and set back from the carriageway")
	await _place(Vector2(-159.8, 643.5), atan2(1.0, -0.98))
	await _accelerate(245)
	_check(game.car.position.x < -199 and game.car.grounded and game.car.damage == 0.0, "The pickup crosses Dazhi Bridge 1 in the right lane without hitting the railing")
	await _place(Vector2(425, 221), atan2(1.0, 1.0))
	await _accelerate(240)
	_check(game.car.position.x < 386 and game.car.grounded and game.car.damage == 0.0 and game.hud._lap.text == "DATONG STREET", "Datong Street is open from the Dazhi junction")
	await _place(Vector2(166, -457), atan2(1.0, -0.09))
	await _accelerate(325)
	_check(game.car.position.x < 79 and game.car.grounded and game.car.damage == 0.0 and game.hud._lap.text == "DAMING ROAD", "Westbound Route 3 continues across Yuying Bridge onto Daming Road")
	await _place(Vector2(-983, 284.5), atan2(-1.0, -0.163))
	await _accelerate(275)
	_check(game.car.position.x > -910 and game.car.grounded and game.car.damage == 0.0 and game.hud._lap.text == "JIANGUO ROAD 2", "The western extension is drivable along Jianguo Second Road")
	game.restart_run()
	await _frames(35)
	_check(game.car.position.distance_to(start) < 1.0 and game.car.grounded and game.distance_driven < 1.0, "Restart returns to Zhushan Road and resets the odometer")
	return await _return_to_garage()


func _verify_aircraft() -> bool:
	await _select_vehicle("airfield_plane")
	if not _check(game.car.is_aircraft, "Garage selects the aircraft used for road taxiing"):
		return false
	for destination: String in ["PortAlder", "CopperBasin", "PinePass"]:
		var change_map := game.running
		if change_map and not await _pause():
			return false
		var picker := await _open_picker(change_map)
		if picker == null or not await _choose(picker, destination):
			return false
		var is_town := destination == "PortAlder"
		var expected_point := _point(TownLayout.AIRFIELD_SPAWN) if is_town else Vector2(DESTINATIONS[destination].spawn)
		var expected_heading := Vector3.RIGHT if is_town else Vector3.FORWARD
		var before := game.car.global_position
		_check(_point(before).distance_to(expected_point) < 1.0 and (-game.car.global_basis.z).dot(expected_heading) > 0.95 and game.car.grounded, "%s aircraft starts grounded with the expected taxi heading" % destination, {"position": str(before), "heading": str(-game.car.global_basis.z)})
		if is_town:
			_check(TownLayout.RUNWAY.has_point(_point(before)) and game.hud._lap.text == "ALDER AIRFIELD", "Port Alder keeps the established runway placement and district")
			_check(game.hud._start_line_one.get_theme_font_size("font_size") == 103, "Port Alder keeps the full-size English Garage title after visiting Alder Vale")
		await _accelerate(150)
		var distance := (game.car.global_position - before).dot(expected_heading)
		_check(distance > 12.0 and game.car.grounded and game.flight == null, "%s aircraft taxis on live ground physics" % destination, {"distance_m": distance})
	return await _return_to_garage()


func _verify_scooter_exit() -> bool:
	var scooter := RacingGame.VEHICLE_IDS.find("delivery_scooter")
	for entry: String in ["Garage Change Map", "Pause Change Map", "Garage Drive"]:
		await _select_vehicle("delivery_scooter")
		if not _check(game.car.is_scooter, entry + " begins with the scooter selected"):
			return false
		if entry == "Garage Drive":
			if not _press(game.hud._drive_button, entry):
				return false
		else:
			var from_pause := entry == "Pause Change Map"
			if from_pause:
				if not _press(game.hud._metro_duty_button, "Meal pickup"):
					return false
				_check(game.running and not game.free_drive and game.car.is_scooter and game.duty is RacingGame.ScooterPickup, "Metro Duty starts scooter pickup")
				if not await _pause():
					return false
			var metro_picker := await _open_picker(from_pause)
			if metro_picker == null or not _press(metro_picker.get_node("MetroCity"), "Metro City"):
				return false
		await _frames(35)
		_check(game.running and game.free_drive and game.track is RacingGame.MetroCity and game.duty == null
			and game.car.vehicle_index == scooter and game.vehicle_index == scooter and game.car.grounded and game.track.actors.equivalent_count == 77,
			entry + " starts Metro City Free Drive on the scooter", {"vehicle": game.car.vehicle_index, "traffic": game.track.actors.equivalent_count})
		if not await _return_to_garage():
			return false
	await _select_vehicle("delivery_scooter")
	if not _press(game.hud._metro_duty_button, "Meal pickup") or not await _pause():
		return false
	var picker := await _open_picker(true)
	if picker == null or not await _choose(picker, "PinePass"):
		return false
	_check(game.track.name == &"PinePass" and game.car.vehicle_index == scooter and game.car.grounded, "Changing map during scooter duty keeps the scooter in Pine Pass")
	if not await _return_to_garage():
		return false
	await _select_vehicle("delivery_scooter")
	game.hud.selected_free_drive_map = DrivingHud.Destination.PINE_PASS
	game.hud.destination_trial_requested.emit()
	await _frames(5)
	_check(game.destination_trial != null and game.car.vehicle_index == 0 and game.track.name == &"PinePass", "The timed challenge replaces the scooter with the pickup")
	return await _return_to_garage()


func _return_to_garage() -> bool:
	return await _pause() and _open_destination_garage()


func _open_destination_garage() -> bool:
	if not _press(_button_with_text(game.hud._pages["pause"], "GARAGE"), "Pause Garage"):
		return false
	return _check(game.hud._overlay_kind == "start" and game.free_drive and not game.running, "Pause Garage opens the current destination's vehicle Garage")


func _open_picker(from_pause := false) -> Control:
	var entry := game.hud._free_drive_button
	if from_pause:
		entry = _button_with_text(game.hud._pages["pause"], "CHANGE MAP")
	var context := "Pause" if from_pause else "Garage"
	if not _press(entry, "Picker entry in " + context):
		return null
	await process_frame
	var picker := game.hud._pages.get("free_drive_select") as Control
	if not _check(picker != null and picker.name == &"FreeDriveSelection" and picker.is_visible_in_tree() and game.hud._overlay_kind == "free_drive_select", "The map picker opens from " + context):
		return null
	return picker


func _choose(picker: Control, destination: String) -> bool:
	if not _press(picker.get_node_or_null(NodePath(destination)) as Button, destination):
		return false
	await _frames(35)
	return _check(game.free_drive and game.running and game.hud._overlay_kind == "hidden" and game.duty == null and game.destination_trial == null, "%s starts Free Drive with no event systems" % destination)


func _pause() -> bool:
	if not _press(_button_with_text(game.hud._top_actions, "PAUSE"), "Pause"):
		return false
	await process_frame
	return _check(game.hud._overlay_kind == "pause" and not game.running and game.car.freeze, "Pause freezes the current drive")


func _select_vehicle(id: String) -> void:
	var target := RacingGame.VEHICLE_IDS.find(id)
	var count := RacingGame.VEHICLE_IDS.size()
	var forward := posmod(target - game.vehicle_index, count)
	var backward := posmod(game.vehicle_index - target, count)
	for step in mini(forward, backward):
		if forward <= backward:
			game.hud.vehicle_requested.emit()
		else:
			game.hud.vehicle_previous_requested.emit()
		await process_frame


func _place(point: Vector2, yaw := 0.0) -> void:
	await physics_frame
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, 240, point.y), Vector3(point.x, -30, point.y))
	query.exclude = [game.car.get_rid()]
	var ground := game.get_world_3d().direct_space_state.intersect_ray(query)
	if not _check(not ground.is_empty() and ground.normal.dot(Vector3.UP) > 0.65, "Native ground collision supports %s" % str(point)):
		return
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), ground.position + Vector3.UP * 0.76)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	await _frames(30)


func _accelerate(count: int) -> void:
	var throttle := Driver.cruise_action(game.car)
	Input.action_press(throttle)
	await _frames(count)
	Input.action_release(throttle)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.physical_keycode = code
		input.pressed = pressed
		root.push_input(input)
		await process_frame


func _touch(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var input := InputEventScreenTouch.new()
		input.position = center
		input.pressed = pressed
		root.push_input(input, true)
		await process_frame


func _press(button: Button, label: String) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, label + " is an available button"):
		return false
	button.pressed.emit()
	return true


func _button_with_text(parent: Node, caption: String) -> Button:
	for child: Button in parent.find_children("*", "Button", true, false):
		if child.text == caption:
			return child
	return null


func _point(world_point: Vector3) -> Vector2:
	return Vector2(world_point.x, world_point.z)


func _check(condition: bool, label: String, details: Dictionary = {}) -> bool:
	checks += 1
	if condition:
		print("PASS ", label, " ", details)
	else:
		failures += 1
		push_error("FAIL %s %s" % [label, details])
	return condition

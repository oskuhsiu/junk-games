extends SceneTree

const Network := preload("res://scripts/alder_rail_network.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const STEP := 1.0 / 60.0
const UNDERGROUND_IDS := ["metro_west", "metro_library", "metro_central", "metro_lantern", "metro_garden", "metro_east"]
const LAYOUT_VIEWPORTS := [Vector2i(1280, 720), Vector2i(1024, 768)]

var game: Node
var rail: Node
var failures := 0
var observations: Array[Dictionary] = []
var metrics := {}
var capture_dir := ""
var record_path := ""
var language_mode := AppLocale.LanguageMode.EN


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument == "--language=zh":
			language_mode = AppLocale.LanguageMode.ZH_TW
	_run.call_deferred()


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	if not capture_dir.is_empty():
		_check(DirAccess.make_dir_recursive_absolute(capture_dir) == OK, "Capture directory exists")
	metrics["language"] = "zh-TW" if language_mode == AppLocale.LanguageMode.ZH_TW else "en"
	_check(_geometry() == true, "Unified geometry checks completed")
	_check(await _operation() == true, "Unified railway operation completed")
	if is_instance_valid(game):
		game.audio.score.update_score(&"silent", 0.0, 0.0)
		game.queue_free()
	await _frames(3)
	OS.delay_msec(120)
	await process_frame
	if not record_path.is_empty() and FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	var report_dir := "res://build" if capture_dir.is_empty() else capture_dir
	var report := FileAccess.open(report_dir.path_join("metro-railway-smoke.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"failures": failures, "metrics": metrics, "observations": observations}, "\t"))
		report.close()
	else:
		_check(false, "Smoke report is writable")
	print("Unified railway metrics: ", JSON.stringify(metrics))
	print("%s Metro Railway: %d observations, %d failures" % ["PASS" if failures == 0 else "FAIL", observations.size(), failures])
	quit(1 if failures > 0 else 0)


func _geometry() -> bool:
	var network := Network.new()
	var underground_ids: Array[String] = []
	var station_report: Array[Dictionary] = []
	var last_hall_end := Network.DESCENT_END
	var minimum_gap := INF
	for station in network.stations:
		if station.kind != "metro_underground":
			continue
		underground_ids.append(station.id)
		var hall_start := station.stop_m - Network.METRO_HALL_BEFORE_STOP
		var hall_end := station.stop_m + Network.METRO_HALL_AFTER_STOP
		var level := true
		for metre in range(roundi(hall_start), roundi(hall_end) + 1):
			var frame := network.metro_frame(float(metre))
			level = level and absf(frame.origin.y + 7.0) < 0.001 and absf(frame.basis.z.y) < 0.001
		var data := {"id": station.id, "en": station.label, "zh-TW": AppLocale.EXACT_ZH[station.label.to_upper()], "stop_m": station.stop_m, "hall_start_m": hall_start, "hall_end_m": hall_end}
		station_report.append(data)
		_check(station.edge == Network.METRO_EDGE and level and hall_start > Network.DESCENT_END and hall_end < Network.ASCENT_START and hall_start > Network.PORTAL_IN and hall_end < Network.PORTAL_OUT, "The full 92 m hall lies on level track strictly inside both portals and grades", data)
		if underground_ids.size() > 1:
			var gap := hall_start - last_hall_end
			minimum_gap = minf(minimum_gap, gap)
			_check(gap > 0.0 and not network.inside_metro_hall((last_hall_end + hall_start) * 0.5), "A narrow tunnel separates consecutive halls", {"station": station.id, "gap_m": gap})
		last_hall_end = hall_end
	_check(underground_ids == UNDERGROUND_IDS and network.stations.size() - underground_ids.size() == 12 and network.curves.size() == 18, "Unified graph includes twelve surface and six distinct underground stations")
	_check(network.shuttle_station_ids("underground") == UNDERGROUND_IDS and network.shuttle_station_ids("cross_vale") == ["alder"] + UNDERGROUND_IDS + ["east"], "Both tunnel shuttles serve all six underground stations in order")
	_check(network.shuttle_station_ids("surface") == ["alder", "orchard", "sunbrook", "meadow", "east"], "Surface shuttle retains its five stations")
	var grade := 0.0
	var curvature := 0.0
	var minimum_y := INF
	var closest_error := 0.0
	var minimum_separation := INF
	var samples := PackedVector2Array()
	var length := network.lengths[Network.METRO_EDGE]
	var previous := network.metro_frame(0.0)
	for sample in range(1, ceili(length / 0.25)):
		var distance := sample * 0.25
		var current := network.metro_frame(distance)
		var delta := current.origin - previous.origin
		grade = maxf(grade, absf(delta.y) / Vector2(delta.x, delta.z).length())
		curvature = maxf(curvature, rad_to_deg(current.basis.z.angle_to(previous.basis.z)) / 0.25)
		minimum_y = minf(minimum_y, current.origin.y)
		if sample % 16 == 0:
			closest_error = maxf(closest_error, absf(network.metro_mileage(current.origin) - distance))
			var point := Vector2(current.origin.x, current.origin.z)
			for index in maxi(0, samples.size() - 14):
				minimum_separation = minf(minimum_separation, samples[index].distance_to(point))
			samples.append(point)
		previous = current
	_check(grade <= 0.035 and absf(minimum_y + 7.0) < 0.001, "Shared underground edge reaches -7 metres within 3.5 percent grade", {"grade": grade, "minimum_y": minimum_y})
	_check(curvature < 5.0, "Underground edge turns by less than five degrees per metre", {"degrees_per_metre": curvature})
	_check(closest_error < 0.01 and minimum_separation > 20.0, "Metro mileage is unique and distant rail sections are well separated", {"closest_error_m": closest_error, "separation_m": minimum_separation})
	var metro_crossings := [Network.METRO_OVERPASS_START, Network.METRO_OVERPASS_END]
	for index in metro_crossings.size():
		var metro := network.metro_frame(metro_crossings[index]).origin
		var overpass := network.edge_frame(Network.OVERPASS_EDGE, Network.OVERPASS_CENTRES[1 - index]).origin
		var error := Vector2(metro.x, metro.z).distance_to(Vector2(overpass.x, overpass.z))
		_check(error < 0.02 and not network.inside_tunnel(metro_crossings[index]), "An overpass centre aligns with its open approach crossing", {"metro_mileage": metro_crossings[index], "horizontal_error_m": error})
	for shuttle_id: String in Network.SHUTTLES:
		var ids: Array[String] = network.shuttle_station_ids(shuttle_id)
		network.configure(ids[0], shuttle_id)
		var edges: Array = Network.SHUTTLES[shuttle_id].edges
		var connected := true
		for index in edges.size() - 1:
			connected = connected and Network.EDGE_END[edges[index]] == Network.EDGE_START[edges[index + 1]]
		_check(connected, "Shuttle uses connected edges in the real graph", {"service": shuttle_id})
		network.move_train(100000.0)
		var terminal := network.station_for_id(ids.back())
		_check(network.location_at().is_equal_approx(Vector2(terminal.edge, terminal.stop_m)), "Forward movement caps exactly at shuttle terminal", {"service": shuttle_id})
		network.move_train(-100000.0)
		terminal = network.station_for_id(ids[0])
		_check(network.location_at().is_equal_approx(Vector2(terminal.edge, terminal.stop_m)), "Reverse movement caps exactly at shuttle origin", {"service": shuttle_id})
	network.configure("metro_central", "underground")
	_check(network.next_station(false).station_id == "metro_lantern" and network.next_station(true).station_id == "metro_library", "Shared-edge next station chooses the nearest stop in either direction")
	metrics.merge({"maximum_grade": grade, "maximum_curvature_deg_per_m": curvature, "minimum_height_m": minimum_y, "underground_edge_length_m": length, "minimum_tunnel_between_halls_m": minimum_gap, "underground_stations": station_report})
	return true


func _operation() -> bool:
	root.size = LAYOUT_VIEWPORTS[0]
	game = load("res://scenes/main.tscn").instantiate()
	record_path = "res://build/metro-smoke-%d.cfg" % OS.get_process_id()
	var preferences := ConfigFile.new()
	preferences.set_value("driving", "language", language_mode)
	_check(preferences.save(record_path) == OK, "Smoke language preference is writable")
	game.record_path = record_path
	root.add_child(game)
	await _frames(3)
	var original_environment: Environment = game.get_world_3d().environment
	var original_fog := original_environment.fog_density
	_tap(game.hud._railway_button)
	_check(game.hud._overlay_kind == "rail_select", "Garage enters one unified railway settings page")
	_tap(game.hud._rail_start_button)
	_check(game.hud._overlay_kind == "rail_stations" and game.hud._rail_station_buttons.size() == 18, "The starting-station picker lists all eighteen stations together")
	for viewport: Vector2i in LAYOUT_VIEWPORTS:
		root.size = viewport
		await _frames(2)
		_verify_picker_layout(viewport)
		if not capture_dir.is_empty():
			await _capture("00b-all-start-stations" if viewport == LAYOUT_VIEWPORTS[0] else "00c-all-start-stations-4x3")
	root.size = LAYOUT_VIEWPORTS[0]
	await _frames(2)
	_tap(game.hud._rail_station_buttons.back())
	_check(game.hud._overlay_kind == "rail_select" and game.hud.rail_start_id == "metro_east", "Selecting a listed underground station returns to settings")
	for click in 5:
		if game.hud.selected_train_id == Stock.TrainId.METRO_EMU3000:
			break
		_tap(game.hud._rail_train_button)
	_tap(game.hud._rail_route_button)
	_check(game.hud.rail_shuttle_id == "underground", "Route selector chooses the underground shuttle")
	_tap(game.hud._rail_start_button)
	_check(game.hud._rail_station_buttons[0].disabled and not game.hud._rail_station_buttons.back().disabled, "The shuttle starting-station picker disables off-route stops")
	_key(KEY_ESCAPE)
	_check(game.hud._overlay_kind == "rail_select", "Escape closes the station picker to railway settings")
	_tap(game.hud._rail_underground_button)
	_check(game.hud.rail_start_id == "metro_west" and game.railway == null, "Underground quick choice selects a station before explicit launch")
	_tap(game.hud._rail_direction_button)
	if not capture_dir.is_empty():
		await _capture("00-unified-railway-settings")
	_tap(game.hud._rail_launch_button)
	await _frames(3)
	rail = game.railway
	_check(rail != null and rail.train_id == Stock.TrainId.METRO_EMU3000, "Explicit launch boards the fifth train on the shared network")
	if rail == null:
		return false
	rail.set_physics_process(false)
	rail.set_process(false)
	_check(rail.network.stations.size() == 18 and rail.network.shuttle_id == "underground", "Runtime uses the eighteen-station shuttle network")
	_check(rail.service_reversed and rail.reverse and rail.network.location_at().y == rail.network.station_for_id("metro_west").stop_m, "Garage departure honours the selected station and reverse direction")
	_check(rail.stock.cars.size() == 4 and rail._train_spec.notch_kph[11] == 65.0, "Metro livery is a four-car 65 km/h stock choice")
	_check(rail.camera.environment != null and rail.camera.environment != original_environment, "Underground environment belongs to the railway camera")
	_verify_landscape()
	_check(await _underground_service() == true, "Underground shuttle transports both directions")
	if not capture_dir.is_empty():
		rail.look.yaw = 0.45
		rail._update_camera()
		await _capture("01-underground-reversed-platform")
		rail.look.center()
	_check(_all_stock_clearance() == true, "All five stock types fit the shared underground line")
	_check(await _portal_cases() == true, "Both shared-line portals retain safe camera and audio transitions")
	_check(await _map_and_lifecycle() == true, "Shared map and operation lifecycle checks completed")
	rail.hud.garage_requested.emit()
	await _frames(3)
	_check(game.railway == null and game.get_viewport().get_camera_3d() == game.camera, "Garage restores its original camera")
	_check(game.camera.environment == null and is_equal_approx(original_environment.fog_density, original_fog), "Garage restores its outdoor environment")
	await _cross_vale_service()
	return true


func _verify_picker_layout(viewport: Vector2i) -> void:
	var picker: Control = game.hud._pages["rail_stations"]
	var bounds := picker.get_global_rect()
	var occupied: Array[Rect2] = []
	var fits := true
	for control: Control in picker.get_children():
		if control is Label or control is Button:
			var rect := control.get_global_rect()
			var minimum := control.get_minimum_size()
			fits = fits and bounds.grow(0.1).encloses(rect) and control.size.x >= minimum.x and control.size.y >= minimum.y
			for other in occupied:
				fits = fits and not other.intersects(rect.grow(-0.1))
			occupied.append(rect)
	var rows: Array[float] = []
	for button: Button in game.hud._rail_station_buttons.slice(12):
		if button.position.y not in rows:
			rows.append(button.position.y)
	_check(root.size == viewport and fits and rows.size() == 3 and occupied.size() == 22, "Station buttons, their headings and Back fit without overlap", {"viewport": str(viewport), "underground_rows": rows.size()})


func _verify_landscape() -> void:
	var landscape: Node3D = rail.landscape
	var within_shore := true
	var underground_samples_excluded := true
	for step in range(0, ceili(rail.network.lengths[Network.METRO_EDGE]), 4):
		var frame: Transform3D = rail.network.metro_frame(float(step))
		for side in [-5.0, 11.0]:
			var point := frame * Vector3(side, 0, 0)
			within_shore = within_shore and Geometry2D.is_point_in_polygon(Vector2(point.x, point.z), landscape._shore)
		if rail.network.inside_tunnel(float(step)):
			var point := Vector2(frame.origin.x, frame.origin.z)
			var cell := Vector2i((point / landscape.CLEARANCE_CELL).floor())
			underground_samples_excluded = underground_samples_excluded and point not in landscape._clearance_grid.get(cell, [])
	_check(within_shore, "Metro corridor stays within the island shoreline")
	_check(underground_samples_excluded, "Buried track adds no points to the surface clearance grid")
	var surface_footprints_only := true
	for footprints: Array in landscape._footprint_grid.values():
		for footprint: Dictionary in footprints:
			var frame: Transform3D = footprint.inverse.affine_inverse()
			surface_footprints_only = surface_footprints_only and frame.origin.y >= 0.0
	_check(surface_footprints_only, "Underground platform footprints leave surface scenery available")
	for metres in [Network.PORTAL_IN - 46.0, Network.PORTAL_OUT + 46.0]:
		var point: Vector3 = rail.network.metro_frame(metres).origin
		point.y = 0.0
		_check(not landscape._clearance(point, 5.0), "An open approach retains its surface scenery clearance", {"metres": metres})


func _underground_service() -> bool:
	var position: Vector2 = rail.network.location_at()
	rail.set_drive_notch(8)
	_step(60)
	_check(rail.speed_mps == 0.0 and rail.network.location_at().is_equal_approx(position), "Outward throttle at the terminal cannot escape the shuttle")
	_key(KEY_V)
	_check(not rail.service_reversed, "V switches service ends at a stopped terminal")
	_serve_underground_stop("metro_west")
	_check(not rail.service.onboard.is_empty(), "West underground station boards passengers through its original-side door")
	var forward_fares: Dictionary[String, int] = {}
	for id: String in UNDERGROUND_IDS.slice(1, -1):
		_check(_drive_station(id), "Forward throttle and brake reach the next underground station", {"station": id})
		if id == "metro_central":
			rail.hud.reverse_requested.emit()
			_check(not rail.service_reversed, "Switch Ends rejects a stationary middle station")
		var earned := _serve_underground_stop(id)
		if earned > 0:
			forward_fares[id] = earned
	_check(_drive_terminal(), "Forward service stops automatically at the east terminal")
	var terminal: Vector2 = rail.network.location_at()
	_check(terminal.y == rail.network.station_for_id("metro_east").stop_m and rail.speed_mps == 0.0 and rail.drive_notch == 0, "Automatic east terminal arrival selects zero notch and exactly zero speed")
	rail.hud.reverse_requested.emit()
	_check(rail.service_reversed and rail.speed_mps == 0.0, "East terminal switches ends while fully stopped")
	var east_fare := _serve_underground_stop("metro_east")
	if east_fare > 0:
		forward_fares["metro_east"] = east_fare
	rail.set_drive_notch(8)
	_step(540)
	_check(rail.reverse and rail.speed_mps * 3.6 > 60.0 and rail.network.location_at().y < terminal.y, "Positive F throttle drives at full reverse service speed after switching ends")
	if not capture_dir.is_empty():
		rail.hud._process(3.0)
		await _capture("01b-moving-reverse-driving-hud")
	rail.hud.reverse_requested.emit()
	_check(rail.service_reversed, "Switch Ends rejects a moving train")
	var reverse_fares: Dictionary[String, int] = {}
	for index in range(UNDERGROUND_IDS.size() - 2, 0, -1):
		var id: String = UNDERGROUND_IDS[index]
		_check(_drive_station(id), "Reverse service reaches the next underground station", {"station": id})
		var earned := _serve_underground_stop(id)
		if earned > 0:
			reverse_fares[id] = earned
	_check(_drive_terminal(), "Reverse service automatically stops at the west terminal")
	_check(rail.network.location_at().y == rail.network.station_for_id("metro_west").stop_m and rail.speed_mps == 0.0 and rail.drive_notch == 0, "Automatic west terminal arrival selects zero notch and exactly zero speed")
	var west_fare := _serve_underground_stop("metro_west")
	if west_fare > 0:
		reverse_fares["metro_west"] = west_fare
	_check(forward_fares.size() >= 2 and reverse_fares.size() >= 2, "Both directions deliver timely fares at multiple underground stations", {"forward": forward_fares, "reverse": reverse_fares})
	metrics["two_way_fares"] = rail.service.fare_total
	metrics["underground_fares_by_direction"] = {"forward": forward_fares, "reverse": reverse_fares}
	return true


func _serve_underground_stop(id: String) -> int:
	var before: int = rail.service.fare_total
	rail.hud.door_requested.emit()
	_check(rail.service.current_station_id == id and rail.service.boarding_aligned and rail.stock.door_sill.global_position.distance_to(rail.landscape.queue_mouth(id)) < 8.5, "The service door aligns with the underground platform", {"station": id, "reverse": rail.service_reversed})
	_step(300)
	rail.hud.door_requested.emit()
	return rail.service.fare_total - before


func _drive_station(id: String) -> bool:
	var target: Network.Station = rail.network.station_for_id(id)
	for tick in 12000:
		var location: Vector2 = rail.network.location_at()
		var remaining := target.stop_m - location.y if int(location.x) == target.edge else INF
		if rail.service_reversed:
			remaining = -remaining if remaining != INF else INF
		var stop_distance: float = rail.speed_mps * rail.speed_mps / (2.0 * rail._train_spec.brake)
		rail.set_drive_notch(1 if remaining < 8.0 else 8)
		_step(1, 1.0 if remaining <= stop_distance + 0.15 else 0.0)
		if remaining < 0.4 and rail.speed_mps == 0.0:
			return absf(target.stop_m - rail.network.location_at().y) < 1.0
	return false


func _drive_terminal() -> bool:
	var stayed_on_route := true
	for tick in 30000:
		rail.set_drive_notch(8)
		_step(1)
		stayed_on_route = stayed_on_route and rail.network.edge_at() in Network.SHUTTLES[rail.network.shuttle_id].edges
		if rail.network.remaining_to_terminal(rail.service_reversed) < 0.001 and rail.speed_mps == 0.0:
			return stayed_on_route
	return false


func _all_stock_clearance() -> bool:
	_place(rail.network.station_for_id("metro_central").stop_m, false)
	var roof_heights: Array[float] = []
	for train_id in Stock.train_count():
		rail.select_train(train_id)
		_step(3)
		var maximum := 0.0
		for part: MeshInstance3D in rail.stock.find_children("*", "MeshInstance3D", true, false):
			var bounds := part.mesh.get_aabb()
			for corner in 8:
				var point := part.global_transform * bounds.get_endpoint(corner)
				maximum = maxf(maximum, point.y + 7.0)
		roof_heights.append(maximum)
		_check(maximum < 5.55, "Selected stock roof clears the underground ceiling", {"train_id": train_id, "height_m": maximum})
	rail.select_train(Stock.TrainId.METRO_EMU3000)
	metrics["stock_roof_heights_m"] = roof_heights
	var space: PhysicsDirectSpaceState3D = rail.get_world_3d().direct_space_state
	var overpass_clearance: Array[float] = []
	for centre: float in [Network.METRO_OVERPASS_START, Network.METRO_OVERPASS_END]:
		var clearance := INF
		var hits := 0
		for offset in range(-8, 9):
			var frame: Transform3D = rail.network.metro_frame(centre + offset)
			for lateral: float in [-1.5, 0.0, 1.5]:
				var rail_point := frame * Vector3(lateral, 0, 0)
				var query := PhysicsRayQueryParameters3D.create(rail_point, rail_point + Vector3.UP * 10.0, rail.landscape.CAMERA_MASK)
				var result := space.intersect_ray(query)
				if not result.is_empty():
					hits += 1
					clearance = minf(clearance, result.position.y - rail_point.y)
		_check(hits > 0 and clearance > 5.55, "Physical overpass underside clears every stock type", {"chainage": centre, "clearance_m": clearance})
		overpass_clearance.append(clearance)
	metrics["overpass_clearance_m"] = overpass_clearance
	return true


func _portal_cases() -> bool:
	rail.shuttle_id = ""
	rail.network.configure("metro_central", "")
	rail.hud.setup(rail.network, rail.crossings.crossings)
	rail.service.reset(rail.network.stations)
	_place(110.0, false)
	rail.cab_view = true
	_step(20)
	_key(KEY_V)
	_check(rail.service_reversed and rail.reverse and rail.speed_mps == 0.0, "Free run switches ends at a stationary non-station location")
	rail.set_drive_notch(8)
	_step(45)
	var moving_metres: float = rail.network.location_at().y
	_key(KEY_V)
	_check(rail.service_reversed and rail.speed_mps > 0.0 and moving_metres < 110.0, "Free run rejects switching ends while F8 travels backwards")
	_step(120, 1.0)
	_key(KEY_V)
	_check(not rail.service_reversed and not rail.reverse and rail.speed_mps == 0.0, "Free run can switch ends again after braking to zero")
	_place(110.0, false)
	rail.hud._process(3.0)
	_key(KEY_C)
	_step(45)
	_check(not rail.cab_view and not rail.metro_camera.effective_cab, "Uncovered approach permits the preferred chase view")
	rail.set_drive_notch(8)
	var maximum_fade := 0.0
	var compressed := false
	var switch_m := INF
	var captured := false
	for tick in 1800:
		_step(1)
		compressed = compressed or rail.metro_camera.compression > 0.25
		maximum_fade = maxf(maximum_fade, rail.metro_camera.fade_amount)
		if rail.metro_camera.effective_cab and switch_m == INF:
			switch_m = rail.network.location_at().y
		if not capture_dir.is_empty() and not captured and rail.metro_camera.fade_amount > 0.25 and rail.metro_camera.fade_amount < 0.85:
			await _capture("03-moving-camera-fade")
			captured = true
		if rail.network.location_at().y > Network.PORTAL_IN + 15.0:
			break
	_check(compressed and maximum_fade >= 0.95 and switch_m < Network.PORTAL_IN, "Moving approach compresses and fades to the driving eye before the shared portal", {"fade": maximum_fade, "switch_m": switch_m})
	for portal: float in [Network.PORTAL_IN, Network.PORTAL_OUT]:
		_place(portal + 15.0, true)
		rail.set_drive_notch(-2)
		_step(480)
		_check(rail.reverse and rail.network.location_at().y < portal and rail.metro_camera.effective_cab, "Reverse movement passes the shared portal safely", {"portal": portal})
		_step(180, 1.0)
		_check(rail.speed_mps == 0.0, "Portal braking reaches exact zero", {"portal": portal})
		_place(portal - 2.0, false)
		rail.set_drive_notch(-1)
		_step(180)
		_step(90, 1.0)
		rail.set_drive_notch(1)
		_step(360)
		_check(not rail.reverse and rail.metro_camera.effective_cab, "Portal stop, reverse and re-entry reuse the safe driving eye", {"portal": portal})
	_place(Network.PORTAL_IN - 6.0, false)
	_step(90)
	_check(rail.metro_atmosphere.enclosure > 0.05 and rail.metro_atmosphere.enclosure < 0.95, "Actual camera position blends both sides of the portal")
	_place(Network.PORTAL_IN + 20.0, false)
	_check(rail.metro_atmosphere.consist_coverage > 0.0 and rail.metro_atmosphere.consist_coverage < 1.0, "Tunnel echo weights partial consist enclosure")
	if not capture_dir.is_empty():
		for shot in [[Network.METRO_OVERPASS_START - 23.0, "03b-approach-under-overpass"], [Network.PORTAL_IN - 40.0, "04-descent-portal"], [Network.PORTAL_IN + 21.0, "05-tunnel"], [Network.PORTAL_OUT - 25.0, "07-exit-daylight"]]:
			_place(shot[0], false)
			await _capture(shot[1])
		for index in UNDERGROUND_IDS.size():
			var station: Network.Station = rail.network.station_for_id(UNDERGROUND_IDS[index])
			_place(station.stop_m - 35.0, false)
			rail.look.yaw = 0.42
			rail._update_camera()
			await _capture("06-%d-%s-platform" % [index + 1, station.label.to_lower().replace(" ", "-")])
			rail.look.center()
	return true


func _map_and_lifecycle() -> bool:
	rail.shuttle_id = "underground"
	rail.network.configure("metro_central", "underground")
	rail.hud.setup(rail.network, rail.crossings.crossings)
	var central: Network.Station = rail.network.station_for_id("metro_central")
	_place(central.stop_m, false)
	_tap(rail.hud._map)
	_check(rail.hud.map_open, "Touching the minimap opens the large route map")
	_check(rail.hud._detail_map.station_positions.size() == 18 and rail.hud._detail_map.projected_lines.size() == 18, "Large map includes all eighteen stations and the shared eighteen-edge network")
	_check(rail.hud._detail_map._portals.size() == 2, "Large map identifies both underground portals")
	_check(rail.hud._detail_map.next_station_id == "metro_lantern", "Large map highlights the actual next shuttle station")
	for viewport: Vector2i in LAYOUT_VIEWPORTS:
		root.size = viewport
		await _frames(2)
		_verify_map_layout(viewport)
		if not capture_dir.is_empty():
			await _capture("08-all-stations-route-map" if viewport == LAYOUT_VIEWPORTS[0] else "08b-all-stations-route-map-4x3")
	root.size = LAYOUT_VIEWPORTS[0]
	await _frames(2)
	_tap(rail.hud._map_close)
	_check(not rail.hud.map_open, "The map close button restores the driving HUD")
	_key(KEY_M)
	_check(rail.hud.map_open, "M opens the large route map")
	_key(KEY_M)
	_check(not rail.hud.map_open, "M closes the route map")
	_place(central.stop_m, false)
	rail.set_paused(true)
	var location: Vector2 = rail.network.location_at()
	var elapsed: float = rail.service.elapsed
	_step(120)
	_check(rail.network.location_at() == location and rail.service.elapsed == elapsed, "Pause holds train and passenger clocks")
	rail.hud.restart_requested.emit()
	_step(30)
	_check(not rail.paused and rail.speed_mps == 0.0 and rail.drive_notch == 0 and rail.service.onboard.is_empty(), "Restart resets the selected unified operation")
	return true


func _verify_map_layout(viewport: Vector2i) -> void:
	var legend: Control = rail.hud._map_legend
	var footer: Label = rail.hud._map_key
	var map = rail.hud._detail_map
	var legend_bounds := Rect2(Vector2.ZERO, legend.size)
	var map_bounds := Rect2(Vector2.ZERO, map.size)
	var occupied: Array[Rect2] = []
	var fits := true
	var text: Array[String] = []
	for label: Label in legend.get_children():
		var rect := Rect2(label.position, label.size)
		var minimum := label.get_minimum_size()
		fits = fits and legend_bounds.grow(0.1).encloses(rect) and rect.size.x >= minimum.x and rect.size.y >= minimum.y
		for other in occupied:
			fits = fits and not other.intersects(rect.grow(-0.1))
		occupied.append(rect)
		text.append(label.text)
	var expected: Array[String] = []
	for index in rail.network.stations.size():
		var english: String = rail.network.stations[index].label
		expected.append_array([str(index + 1), english, AppLocale.EXACT_ZH[english.to_upper()]])
	_check(root.size == viewport and text == expected and fits and legend.get_global_rect().end.y <= footer.get_global_rect().position.y, "All 18 bilingual rows and numbers fit above the map footer", {"viewport": str(viewport), "labels": text.size()})
	var markers: PackedVector2Array = map._markers
	var clear := markers.size() == 18
	for index in markers.size():
		var badge := markers[index]
		clear = clear and map_bounds.encloses(Rect2(badge - Vector2(12, 12), Vector2(24, 24)))
		for other in index:
			clear = clear and badge.distance_to(markers[other]) >= 28.0
		for point: Vector2 in map.station_positions:
			clear = clear and badge.distance_to(point) >= 18.0
		for portal: Vector2 in map._portals:
			clear = clear and badge.distance_to(portal) >= 21.0
		for segment: Dictionary in map._segments:
			if not segment.underground:
				continue
			for dashes: PackedVector2Array in [segment.projected, segment.highlight]:
				for dash in range(0, dashes.size(), 2):
					var nearest := Geometry2D.get_closest_point_to_segment(badge, dashes[dash], dashes[dash + 1])
					clear = clear and nearest.distance_to(badge) >= 14.0
	_check(clear, "All 18 map badges avoid station symbols, other badges, portals and tunnel dashes", {"viewport": str(viewport)})


func _cross_vale_service() -> void:
	_tap(game.hud._railway_button)
	game.hud.rail_shuttle_id = "cross_vale"
	game.hud.rail_start_id = "alder"
	game.hud.rail_start_reverse = false
	game.hud._refresh_rail_selection()
	_tap(game.hud._rail_entry_button)
	_check(game.hud.rail_start_id == "alder", "Quick Entry selects the shared surface entrance station")
	if not capture_dir.is_empty():
		await _capture("09-cross-vale-settings")
	_tap(game.hud._rail_launch_button)
	await _frames(3)
	rail = game.railway
	rail.set_physics_process(false)
	rail.set_process(false)
	_check(rail.network.shuttle_id == "cross_vale", "Cross-Vale launches on the shared points graph")
	if not capture_dir.is_empty():
		await _capture("10-surface-station")
		_key(KEY_M)
		await _capture("10b-cross-vale-highlighted-map")
		_key(KEY_M)
	_check(_drive_terminal(), "Cross-Vale traverses real points and stops at the east terminal")
	rail.hud.reverse_requested.emit()
	_check(rail.service_reversed, "Cross-Vale terminal permits switching ends")
	if not capture_dir.is_empty():
		await _capture("11-cross-vale-reversed-hud")
	_check(_drive_terminal(), "Cross-Vale returns through the same graph to its origin")
	rail.hud.garage_requested.emit()
	await _frames(3)


func _place(metres: float, reversing: bool) -> void:
	rail.service.close()
	rail.stock.set_doors_open(false)
	rail.speed_mps = 0.0
	rail.drive_notch = 0
	rail.service_reversed = false
	rail.reverse = reversing
	var location: Vector2 = rail.network.location_at()
	if int(location.x) != Network.METRO_EDGE:
		rail.network.configure("metro_central", "")
		location = rail.network.location_at()
	rail.network.move_train(metres - location.y)
	rail._sync_train()
	_step(45)


func _step(count: int, brake := 0.0) -> void:
	for tick in count:
		rail.controls.brake = brake
		rail._physics_process(STEP)
		rail._process(STEP)


func _capture(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		_check(false, "GPU capture requires a graphical renderer")
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(capture_dir.path_join(file_name + ".png")) == OK, "GPU capture saved", {"image": file_name, "size": str(image.get_size())})


func _tap(button: Control) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 1
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(condition: bool, message: String, data: Dictionary = {}) -> void:
	observations.append({"check": message, "passed": condition, "data": data})
	if not condition:
		failures += 1
		push_error("%s %s" % [message, JSON.stringify(data)])

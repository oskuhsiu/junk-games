extends "res://tests/dispatch_shift_smoke.gd"

const Roads = preload("res://scripts/metro_city_roads.gd")
const Actors = preload("res://scripts/metro_city_actors.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Driver = preload("res://tools/road_input.gd")
const FRONT := {"city_bus": 3.25, "mobile_crane": 3.125, "jet_airliner": 4.85, "family_sedan": 2.27}


func _run() -> void:
	var storage := DirAccess.create_temp("metro-rules-vehicles")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(prefs)
	game.metro_wallet.points = 1
	game.metro_wallet.earn(1, "duty", 20)
	for id: String in FRONT:
		if id == "jet_airliner":
			await _jet_show()
			_key(KEY_R)
			await _frames(10)
		else:
			await _start_metro_drive(id)
		await _diagonal(id, false)
		_key(KEY_R)
		await _frames(10)
		await _diagonal(id, true)
	await _rail_return()
	await _crane()
	await _fork_alignment()
	await _other_modes()
	Driver.release()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro rules vehicles: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _place(pos: Vector2, heading: Vector2) -> void:
	var basis := Basis.looking_at(Vector3(heading.x, 0.0, heading.y))
	game.car.reset_to(Transform3D(basis, Vector3(pos.x, 0.76, pos.y)))
	await _frames(15)


func _lane(junction: String, edge: String) -> Dictionary:
	for item in Roads.signal_intersections():
		if item.id == junction:
			for entry: Dictionary in item.approaches:
				if entry.edge_id == edge:
					return entry
	assert(false, "Missing signal at " + edge)
	return {}


func _pedal(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _jet_show() -> void:
	_select_vehicle("jet_airliner")
	game._shift_random.seed = 5
	var before := game.metro_wallet.balance
	_tap(game.hud._metro_duty_button)
	await _frames(16)
	var order := game.duty
	if not _check(order != null and game.metro_rules_active and game.hud._metro_wallet_bar.is_visible_in_tree(), "Jet challenge starts with the road rules wallet"):
		return
	var pedal := game.hud._accelerator
	var touch := InputEventScreenTouch.new()
	touch.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	touch.pressed = true
	root.push_input(touch, true)
	for frame in 1400:
		if order.completed:
			break
		await process_frame
	touch.pressed = false
	root.push_input(touch, true)
	_check(order.completed and order.work_done == 4 and game.metro_wallet.balance == before + 8, "Touch taxis through all four gates and earns one challenge payment")


func _diagonal(id: String, red: bool) -> void:
	var city := game.track as City
	var wallet := game.metro_wallet
	var balance := wallet.balance
	var lane := _lane("mid_e", "mid_e__harbor_inner")
	var heading: Vector2 = -lane.dir
	var line: Vector2 = lane.stop_pos + Roads.right_of(heading) * 2.0
	city.actors.elapsed = 2.0 if red else 13.0
	await _place(line - heading * 12.0, heading)
	if red:
		_key(KEY_C)
		_key(KEY_N)
		await _frames(2)
	var active := game.metro_rules_active
	var signal_text := game.hud._rules_signal_text.text if active else "Disabled"
	_check(game.hud._rules_signal.is_visible_in_tree() == active
			and (not active or signal_text == ("Red · 9 s" if red else "Green · 6 s")), id + " sees the correct directional countdown " + signal_text)
	var changed := false
	var first_ticket := INF
	var centre := -12.0
	_pedal(true)
	for frame in 360:
		await process_frame
		centre = (Vector2(game.car.position.x, game.car.position.z) - line).dot(heading)
		var nose: float = centre + FRONT[id]
		if not red and not changed and nose > 0.5:
			city.actors.elapsed = 2.0
			changed = true
		if not wallet.pending.is_empty() and is_inf(first_ticket):
			first_ticket = nose
		if centre > 9.0 or game._road_crash.active:
			break
	_pedal(false)
	Input.action_press("brake")
	await _frames(12)
	Input.action_release("brake")
	print(id, " ", signal_text, " centre=", centre, " first_ticket=", first_ticket, " pending=", wallet.pending.size())
	_check(centre > 9.0 and game.car.grounded and not game._road_crash.active, id + " clears the diagonal with its tail")
	if red and active:
		_check(wallet.pending.size() == 1 and wallet.pending[0].kind == "camera" and wallet.pending[0].location == "mid_e" and first_ticket > 2.0 and first_ticket < 3.1
				and wallet.balance == balance and not city.route_assist_enabled, id + " receives one pending photo after two metres despite switching view and disabling GPS")
	else:
		_check((red or changed) and wallet.pending.is_empty() and wallet.balance == balance, id + " incurs no charge after lawful entry or with rules off")


func _rail_return() -> void:
	var wallet := game.metro_wallet
	var car := game.car
	var city := game.track as City
	await _place(Layout.RAIL_ENTRY.get_center(), Vector2.RIGHT)
	var parked := car.global_position
	var safe := wallet.safe_metres
	var balance := wallet.balance
	_tap(game.hud._work_button)
	if not _check(game.city_rail == city.elevated_rail and car.freeze and not game.hud.visible, "Road controls give way to city rail with mail pending"):
		return
	var start := city.actors.elapsed
	_key(KEY_W)
	for frame in 1400:
		if city.actors.elapsed - start > 21:
			break
		await process_frame
	_check(city.actors.elapsed - start > 20 and game.city_rail.speed_mps > 1.0 and wallet.safe_metres == safe
			and wallet.pending.size() == 1 and wallet.balance == balance, "Over 20 seconds of train driving neither delivers a fine nor earns safe road metres")
	_key(KEY_P)
	_tap(game.city_rail.hud.find_child("ReturnToRoad", true, false))
	_pedal(true)
	await _frames(25)
	_pedal(false)
	_check(game.city_rail == null and game.car == car and car.position.distance_to(parked) > 0.3 and game.hud._driving_enabled
			and game.hud._metro_wallet_bar.is_visible_in_tree() and wallet.pending.size() == 1, "The original car drives again with the same pending ticket")


func _crane() -> void:
	var city := game.track as City
	var wallet := game.metro_wallet
	await _place(Vector2(-62, 185), Vector2.DOWN)
	var wall := city.get_node("RepairStations/Midtown/BackWall") as StaticBody3D
	game.car.resolve_free_drive_impact(game.car.mass * 20.0, wall, Vector3.FORWARD)
	var safe := wallet.safe_metres
	var balance := wallet.balance
	if not _check(wallet.pending.size() == 1 and wallet.pending[0].kind == "camera", "The photograph is still pending at the tow request"):
		return
	var remaining: float = wallet.pending[0].remaining
	city.actors.elapsed = 8.0
	_key(KEY_K)
	if not _check(game._metro_crane != null, "Manual recovery starts with a ticket still pending"):
		return
	var line: Vector2 = _lane("south_w", "core_w_s__south_w").stop_pos
	var crossed := false
	for frame in 3500:
		if game._metro_crane == null:
			break
		if absf(game.car.position.x - line.x) < 2.0 and absf(game.car.position.z - line.y) < 0.5:
			crossed = game.car.freeze and city.actors.signal_state(0, 0) == Actors.SignalColor.RED
		await process_frame
	_check(crossed and game._metro_crane == null and city.encloses_repair_footprint(game.car.road_footprint()), "The suspended sedan crosses the red southbound line and reaches repair")
	_check(wallet.balance == balance and wallet.pending.size() == 1 and absf(wallet.pending[0].remaining - remaining) < 0.1
			and wallet.safe_metres == safe, "Tow adds no ticket, advances no letter clock and gives no safe mileage")


func _fork_alignment() -> void:
	_select_vehicle("forklift")
	_tap(game.hud._metro_duty_button)
	await _frames(16)
	var city := game.track as City
	await _place(city.nav_target_pos, Vector2.RIGHT)
	_key(KEY_F)
	var line: Vector2 = _lane("mid_e", "core_e_s__mid_e").stop_pos + Vector2.DOWN * 3.0
	var stop := line + Vector2.RIGHT * (2.35 - 1.675)
	var offset := stop - city.nav_target_pos
	game.duty.position += Vector3(offset.x, 0, offset.y)
	city.actors.elapsed = 13.0
	await _place(line - Vector2.RIGHT * 2.25, Vector2.RIGHT)
	game.car.linear_velocity = Vector3.RIGHT * 1.25
	for frame in 160:
		if game.car.position.x + 1.675 - line.x > 1.05:
			break
		await process_frame
	Input.action_press("brake")
	await _frames(12)
	Input.action_release("brake")
	var before := game.car.position
	var safe := game.metro_wallet.safe_metres
	_check(game.hud._rules_signal.is_visible_in_tree() and game.hud._rules_signal_text.text.begins_with("Red")
			and game.hud._duty_detail.text == "Ready to adjust forks", "The test rack is reachable inside the red-light buffer")
	_tap(game.hud._work_button)
	await _frames(6)
	_check(game.car.freeze and game.car.position.x - before.x > 1.0 and game.car.position.x + 1.675 - line.x > 2.0
			and game.metro_wallet.pending.is_empty() and game.metro_wallet.safe_metres == safe, "Automatic rack alignment across the red boundary is exempt")


func _other_modes() -> void:
	_select_vehicle("family_sedan")
	var hud := game.hud
	var wallet := game.metro_wallet
	var before := wallet.history.size()
	var safe := wallet.safe_metres
	_tap(hud._fly_button)
	_tap(hud._pages["flight_select"].get_node("FlightMapMetroCity"))
	_tap(hud._vehicle_flight_button)
	await _frames(35)
	_check(game.flight != null and game.flight.world is City and not game.metro_rules_active and not hud._metro_wallet_bar.is_visible_in_tree(), "Flying above Metro City has no road enforcement")
	_key(KEY_P)
	_tap(hud._pages["flight_pause"].get_node("Garage"))
	await _frames(3)
	_tap(hud._free_drive_button)
	_tap(hud._destination_buttons[DrivingHud.Destination.PORT_ALDER])
	await _frames(15)
	_pedal(true)
	await _frames(35)
	_pedal(false)
	_check(game.car.speed_kph > 1 and not game.metro_rules_active and not hud._metro_wallet_bar.is_visible_in_tree(), "Port Alder driving leaves Metro rules inactive")
	await _start_metro_drive("family_sedan")
	_key(KEY_P)
	_tap(hud._pages["pause"].get_node("PauseSettings"))
	_tap(hud._preference_groups[&"Controls"].get_node("metro_rules_decrease"))
	_tap(hud._preference_apply)
	_key(KEY_R)
	await _frames(8)
	_check(not game.metro_rules_active, "Restart picks up the disabled rule selection")
	await _diagonal("family_sedan", true)
	_check(wallet.safe_metres == safe and wallet.history.size() == before and wallet.points == 1, "Flight, another map and rules-off driving leave all receipts and points untouched")

extends "res://tests/dispatch_shift_smoke.gd"

const Rules = preload("res://scripts/metro_traffic_rules.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Actors = preload("res://scripts/metro_city_actors.gd")
const Shift = preload("res://tests/metro_shift_check.gd")
const CAMERAS := ["core_w_n", "fin_e_n", "mid_e", "transit_w", "transit_arts"]

var _captured_at := 0.0


func _run() -> void:
	var storage := DirAccess.create_temp("metro-traffic-rules")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(4)
	game._shift_random.seed = 111
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(prefs)
	game.metro_wallet.earn(1, "duty", 8)
	await _start_metro_drive("family_sedan")
	_verify_lines(game.track as City)
	_verify_fronts()
	await _letters()
	await _escort()
	await _taxi_wait()
	await _redispatch()
	await _trailer_and_notices()
	_key(KEY_P)
	game.hud.open_preferences(game._driving_preferences)
	game.hud._adjust_preference(&"metro_rules", -1)
	game.hud._apply_preferences()
	_key(KEY_R)
	await _frames(8)
	_check(not game.hud._rules_signal.is_visible_in_tree() and not (game.track as City).guidance.has_node("RulesSigns"), "Restart with rules off hides enforcement")
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro traffic rules: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _verify_lines(city: City) -> void:
	var actors := city.actors
	var rules := Rules.new(game.car)
	var signs := city.guidance.get_node("RulesSigns")
	_check(signs.get_child_count() == 40, "Each signal approach has an enforcement sign")
	for junction in Roads.signal_intersections():
		for lane: Dictionary in junction.approaches:
			var heading: Vector2 = -lane.dir
			var line := Vector2(lane.stop_pos) + Roads.right_of(heading) * 3.0
			var label: String = junction.id + "_" + lane.edge_id
			var shift := 0.0 if junction.signal_group == lane.axis else 11.0
			actors.elapsed = 14.0 - shift
			rules.reset_approach()
			rules.sample(line - heading * 26, heading, 15, actors)
			var sign := signs.get_node(label) as Sprite3D
			var camera: bool = junction.id in CAMERAS
			_check(rules.location == junction.id and rules.color == Actors.SignalColor.RED and rules.seconds == 8
				and rules.camera == camera and sign.texture == DrivingHud.rules_icon(camera), label + " matches inbound light and roadside icon")
			for distance: float in [-1.0, 0.0, 1.5, 2.0, 2.1, 3.0, -1.0, 3.0]:
				var ticket := rules.sample(line + heading * distance, heading, 5, actors)
				_check(ticket == (distance == 2.1), label + " 2 m grace, one ticket per traversal at %.1f" % distance)
			rules.reset_approach()
			rules.sample(line - heading, heading, 25, actors)
			_check(rules.sample(line + heading * 3, heading.rotated(0.8), 25, actors), label + " single-step crossing during a turn")
			rules.reset_approach()
			var turn := heading.rotated(deg_to_rad(65))
			rules.sample(line - heading * 8, heading, 15, actors)
			rules.sample(line - heading * 0.25, turn, 15, actors)
			_check(rules.sample(line + heading * 2.1 + turn * 2.0, turn, 15, actors), label + " keeps its approach through a sharp turn")
			rules.reset_approach()
			rules.sample(line - heading, heading, 0, actors)
			rules.defer_after_push()
			_check(not rules.sample(line + heading * 4, heading, 6, actors), label + " pushed across the line")
			rules.reset_approach()
			actors.elapsed = 9.9 - shift
			rules.sample(line - heading, heading, 30, actors)
			actors.elapsed += 0.2
			_check(not rules.sample(line + heading * 3, heading, 30, actors), label + " amber entry interpolated before red")
			rules.reset_approach()
			rules.sample(line - heading, heading, 3, actors)
			rules.sample(line + heading * 1.5, heading, 0, actors)
			actors.elapsed = 22.1 - shift
			rules.sample(line + heading * 1.5, heading, 0, actors)
			actors.elapsed += 0.2
			_check(not rules.sample(line + heading * 3, heading, 7, actors), label + " waiting inside the grace zone is legal")
			for wrong: Vector2 in [-heading, Roads.right_of(heading)]:
				rules.reset_approach()
				actors.elapsed = 14.0 - shift
				rules.sample(line - heading, wrong, 10, actors)
				_check(not rules.sample(line + heading * 4, wrong, 10, actors), label + " reverse and transverse movements exempt")
	rules.reset_approach()
	rules.sample(Vector2(62, 85), Vector2.UP, 20, actors)
	_check(rules.color < 0 and not rules.sample(Vector2(62, 40), Vector2.UP, 20, actors), "Unsignaled street crossing is exempt")


func _verify_fronts() -> void:
	for id: String in ["city_hatch", "city_bus", "forklift", "baggage_tug", "jet_airliner"]:
		var car := ArcadeCar.new()
		car.vehicle_index = RacingGame.VEHICLE_IDS.find(id)
		car.freeze = true
		root.add_child(car)
		var rules := Rules.new(car)
		var nose := rules.front_position(car)
		if not car.is_aircraft:
			var end := car.road_footprint().position.y
			_check(is_equal_approx(nose.y, end), id + " uses front bumper, not centre")
		else:
			_check(nose.y < -2.0, "Aircraft nose uses the forward hull")
		car.set_work_pose(1.0)
		_check(rules.front_position(car) == nose, id + " equipment state does not move the trigger")
		car.free()


func _approach_red(city: City) -> void:
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(-56.5, 0.76, -33)))
	city.actors.elapsed = 12.0
	await _frames(20)
	_check(game.hud._rules_signal.is_visible_in_tree() and game.hud._rules_signal_text.text.begins_with("Red"), "Approach presents the red countdown")


func _drive_through(city: City) -> bool:
	await _approach_red(city)
	Input.action_press("accelerate")
	for frame in 240:
		if not game.metro_wallet.pending.is_empty():
			break
		await process_frame
	Input.action_release("accelerate")
	Input.action_press("brake")
	_captured_at = city.actors.elapsed
	var hit := _check(game.metro_wallet.pending.size() == 1 and game.hud._camera_notice.is_visible_in_tree() and game.audio._cues["camera"].playing,
		"Physical red crossing triggers one photographed ticket")
	await _frames(25)
	Input.action_release("brake")
	return hit


func _letters() -> void:
	var city := game.track as City
	var wallet := game.metro_wallet
	_key(KEY_N)
	var post := city.actors.signal_root.get_node("Signal_core_w_n_0") as Actors.BreakableSignalPost
	post.apply_crash_impact(8000, Vector3.FORWARD, post.global_position)
	if not await _drive_through(city):
		return
	_check(post.broken and not city.route_assist_enabled and wallet.balance == 8 and wallet.pending[0].location == "core_w_n", "Broken signal and disabled GPS still yield a notice, without immediate debit")
	for frame in 2400:
		if city.actors.elapsed - _captured_at >= 19.0:
			break
		await process_frame
	_check(wallet.balance == 8 and wallet.pending.size() == 1, "Ticket is still pending at 19 seconds")
	_key(KEY_P)
	await _frames(75)
	_check(wallet.balance == 8 and wallet.pending.size() == 1, "Pause freezes the pending ticket")
	_key(KEY_P)
	await _frames(66)
	_check(wallet.balance == 6 and wallet.pending.is_empty() and game.hud._camera_notice.is_visible_in_tree()
		and game.hud._camera_detail.text.contains("$6"), "Letter arrives with the new balance")
	await _drive_through(city)
	_key(KEY_R)
	await _frames(10)
	_check(wallet.balance == 4 and wallet.pending.is_empty(), "Restart settles a pending letter once")
	await _drive_through(city)
	_key(KEY_P)
	_tap(game.hud._pause_garage)
	_check(wallet.balance == 2 and wallet.pending.is_empty(), "Leaving for the Garage settles a pending letter once")


func _escort() -> void:
	await _start_metro_drive("patrol_car")
	var order := game.duty as Patrol
	await _park(order._call_bay)
	_key(KEY_F)
	for frame in 320:
		if order.stage == Patrol.Phase.TRANSPORT:
			break
		await process_frame
	await _drive_through(game.track as City)
	_check(order.quality == 1 and game.metro_wallet.pending.size() == 1, "Witness escort records exactly one fault and one fine")


func _taxi_wait() -> void:
	await _start_metro_drive("metro_taxi")
	var city := game.track as City
	var taxi := city.taxi_service
	var pickup: Vector2 = taxi.hailers[0].pickup.pos
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(pickup.x, 0.76, pickup.y)))
	await _frames(58)
	_check(taxi.is_occupied(), "Taxi has a passenger")
	await _approach_red(city)
	var before := taxi.trip_remaining
	await _frames(55)
	_check(before > 0 and before == taxi.trip_remaining, "The taxi deadline freezes at a red light")
	city.actors.elapsed = 0.0
	await _frames(10)
	_check(taxi.trip_remaining < before, "Green restores the taxi clock")


func _redispatch() -> void:
	await _start_metro_drive("mail_van")
	var city := game.track as City
	var balance := game.metro_wallet.balance
	if not await _drive_through(city):
		return
	for card in 3:
		var pos := city.nav_target_pos
		game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.76, pos.y)))
		await _frames(10)
		_key(KEY_F)
		await _frames(43)
	_check(await Shift.next_order(game) and game.metro_wallet.pending.size() == 1 and game.metro_wallet.balance == balance + 8, "A new order preserves the pending ticket and completed earnings")


func _trailer_and_notices() -> void:
	await _start_metro_drive("baggage_tug")
	var city := game.track as City
	var order := game.duty as RacingGame.MetroBaggageDuty
	var wallet := game.metro_wallet
	var hud := game.hud
	var reach := game._traffic_rules.front_position(game.car).distance_to(Vector2(game.car.position.x, game.car.position.z))
	for i in 2:
		await _park(order._bays[i])
		_key(KEY_F)
		await _frames(60)
	if not _check(order.work_done == 2 and order.action_label == "UNCOUPLE", "Both carts are coupled before testing the stop line"):
		return
	if not await _drive_through(city):
		return
	var center := Vector2(game.car.position.x, game.car.position.z)
	_check(absf(game._traffic_rules.front_position(game.car).distance_to(center) - reach) < 0.01
		and order._items[1].global_position.distance_to(game.car.position) > 4.0, "The moving trailer changes neither the nose position nor the ticket count")
	await _frames(160)
	var letter := wallet.settle(wallet.pending[0].id)
	hud.show_camera_letter(letter)
	wallet.earn(wallet.last_income_id + 1, "bus", 1)
	var balance := wallet.balance
	var id := wallet.open_case("camera", -2, "fin_e_n", {"remaining": 20.0, "vehicle_id": "baggage_tug"})
	hud.show_camera_capture(wallet.pending[0], false, game.car.model)
	wallet.earn(wallet.last_income_id + 1, "bus", 1)
	await _frames(2)
	_check(hud._camera_title.text.begins_with("Red light") and hud._camera_detail.text.begins_with("#%d " % letter.id)
		and hud._camera_detail.text.contains("$%d" % letter.balance), "A same-tick capture preserves the first letter and its balance")
	var now := city.actors.elapsed
	for frame in 500:
		if city.actors.elapsed - now > 4.1:
			break
		await process_frame
	_check(hud._camera_notice.is_visible_in_tree() and hud._camera_title.text.begins_with("Captured")
		and hud._camera_detail.text.begins_with("#%d " % id) and hud._camera_detail.text.contains("$%d" % balance), "The queued capture retains its own ID and original balance")

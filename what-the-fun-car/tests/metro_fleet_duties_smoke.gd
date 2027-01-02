extends "res://tests/dispatch_shift_smoke.gd"

const Shift = preload("res://tests/metro_shift_check.gd")
const VEHICLES := [
	"rally_pickup_v1", "comet_gt_v1", "road_roller", "parade_tank", "alder_locomotive",
	"airfield_plane", "biplane", "twin_turboprop", "jet_airliner", "mail_van", "baggage_tug",
	"snowplow", "concrete_mixer", "farm_tractor", "broadcast_truck", "offroad_pickup",
]


func _run() -> void:
	var storage := DirAccess.create_temp("metro-fleet-duties")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var hud := game.hud
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	for id: String in VEHICLES:
		_select_vehicle(id)
		game._shift_random.seed = 1447 + game.vehicle_index
		if not _check(hud._metro_duty_button.is_visible_in_tree()
				and hud._metro_duty_button.text != hud._metro_duty_button.get_meta("_l10n_en"), id + " has a translated Garage job"):
			break
		_tap(hud._metro_duty_button)
		await _frames(25)
		var order := game.duty
		if not _check(game.running and game.track is City and order != null and order.district.is_empty() and not game.free_drive and game.car.grounded
				and not hud._map.nav_path.is_empty() and not hud._duty_objective.text.is_empty(), id + " starts the inner-city order with a grounded vehicle, HUD and route"):
			break
		match id:
			"mail_van", "baggage_tug":
				await _transport(id)
			"road_roller", "farm_tractor", "snowplow":
				await _surface(id)
			"broadcast_truck", "concrete_mixer":
				await _equipment(id)
			"parade_tank":
				await _balloons()
			_:
				await _lights(id)
		if not _check(order.completed and game._shift_jobs_completed == 1 and not game.car.freeze and game.track.nav_target_name.is_empty(),
				id + " hands over once and clears the route"):
			break
		_check(await Shift.next_order(game) and game.duty.district in City.Facilities.DISTRICTS
			and game.track.district_at(game.track.nav_target_pos) == game.duty.district,
			id + " continues with a different variant and GPS in the assigned outer district without respawning")
		if RacingGame.METRO_CHALLENGES.get(id) == RacingGame.MetroFestivalDuty:
			_select_vehicle(id)
			_tap(hud._drive_button)
			await _frames(12)
			_check(game.running and game.free_drive and game.track is City and game.duty == null
				and not hud._duty_panel.visible and game.track.nav_target_name.is_empty() and hud._map.nav_path.is_empty(),
				id + " Drive clears the challenge and keeps Metro City in Free Drive")
	for id: String in ["passenger_van", "family_suv", "city_hatch", "family_sedan"]:
		_select_vehicle(id)
		_check(not hud._metro_duty_button.visible, id + " stays available for ordinary driving")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro fleet duties: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _place(point: Vector2, offset: Vector2) -> void:
	var pos := point + offset
	game.car.reset_to(Transform3D(Basis(Vector3.UP, deg_to_rad(122)), Vector3(pos.x, 0.76, pos.y)))
	await _frames(22)


func _slow_for_work() -> void:
	game.car.linear_velocity = game.car.global_basis.z * 5.0
	await _frames(3)
	_key(KEY_F)
	_check(not game.car.freeze and game.hud._duty_detail.text.contains("15"), "A fast approach keeps the speed cue visible")
	game.car.linear_velocity = game.car.global_basis.z * 4.28
	await _frames(3)
	_check(game.hud._speed.text == "15", "The speedometer shows 15 km/h while rolling into the bay")


func _transport(id: String) -> void:
	var mail := id == "mail_van"
	var destination: Vector2 = game.track.nav_target_pos
	if mail:
		_key(KEY_L)
		_check(destination != game.track.nav_target_pos, "Mail GPS can skip to a different box")
	_key(KEY_F)
	await _frames(75)
	_check(game.duty.stage == 0, id + " rejects work far from the destination")
	for step in 3:
		var offset := Vector2(-4, 3)
		if not mail:
			var bay: Node3D = game.duty._bays[step]
			var world_offset := bay.global_basis * Vector3(-2, 0, 4)
			offset = Vector2(world_offset.x, world_offset.z)
		await _place(destination if step == 0 else game.track.nav_target_pos, offset)
		if step == 0 and not mail:
			await _slow_for_work()
		_tap(game.hud._work_button)
		_key(KEY_F)
		await _frames(75)
		if not _check(game.duty.stage == step + 1 and not game.car.freeze, id + " accepts an angled stop only once at stage %d" % step):
			return
		if step == 0 and mail:
			_key(KEY_F)
			await _frames(45)
			_check(game.duty.stage == 1, "Returning to a delivered mailbox cannot post again")


func _surface(id: String) -> void:
	var order := game.duty
	var start: Vector2 = game.track.nav_target_pos
	await _place(start, Vector2.ZERO)
	_check(order.work_done == 0, id + " cannot work with the tool raised")
	await _place(start + Vector2(0, 16), Vector2.ZERO)
	_tap(game.hud._work_button)
	await _frames(3)
	_key(KEY_F)
	var count := order.work_done
	await _place(start, Vector2.ZERO)
	_check(order.work_done == count, id + " preserves progress while stowed")
	_key(KEY_F)
	await _frames(3)
	for patch in 18:
		if order.completed or order.action_label == "LIFT / TEST":
			break
		count = order.work_done
		await _place(game.track.nav_target_pos, Vector2(2.7, 2.7))
		if not _check(order.work_done > count, id + " allows overlapping patches and returns to missed sections"):
			return
	if id == "snowplow":
		_check(not order.completed and game.hud._work_button.text.begins_with("收鏟試行"), "Clearing the lane unlocks the test run")
		_key(KEY_F)
		await _frames(155)


func _equipment(id: String) -> void:
	for step in 2:
		await _place(game.track.nav_target_pos, Vector2(-5.2, 5.2))
		if step == 0:
			await _slow_for_work()
		_tap(game.hud._work_button)
		if not _check(game.car.freeze, id + " engages from a rolling approach or an angled stop"):
			return
		if id == "concrete_mixer":
			await _frames(211)
			_check(game.hud._work_button.text.begins_with("停止澆灌"), "Pour allows a generous manual stop after the green mark")
			if step == 0:
				_key(KEY_F)
			await _frames(125)
			_check(game.duty.quality == step, "Only a missed stop affects the score")
		else:
			var go := game.hud._duty_detail.text.begins_with("按住油門")
			var pedal := game.hud._accelerator if go else game.hud._brake
			var touch := InputEventScreenTouch.new()
			touch.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
			touch.pressed = true
			root.push_input(touch, true)
			await _frames(230)
			_check(game.car.freeze and game.hud._duty_detail.text == "請鬆開踏板" and game.duty.work_done == step,
				"Holding the tuning pedal locks the signal and waits for release")
			touch.pressed = false
			root.push_input(touch, true)
			await _frames(45)
			_check(game.car.freeze and game.duty.work_done == step, "Release starts a full recording interval")
			await _frames(50)
		_check(not game.car.freeze and game.duty.work_done == step + 1, id + " finishes the operation and returns control")


func _balloons() -> void:
	_key(KEY_F)
	await _frames(25)
	_check(game.duty.work_done == 0, "A parade shot outside the firing zone scores nothing")
	for wave in 3:
		await _place(game.track.nav_target_pos, Vector2(7, -5))
		var cue := "現在開砲" if wave > 0 else "可開砲"
		for frame in 260:
			if game.hud._duty_detail.text.begins_with(cue):
				break
			await process_frame
		_tap(game.hud._work_button)
		if wave == 0:
			_key(KEY_P)
			await _frames(30)
			_check(game.duty.work_done == 0, "Pause suspends the balloon shot")
			_key(KEY_P)
			await _frames(24)
			_check(game.duty.work_done == 1, "A spread group leaves two balloons")
			_key(KEY_F)
		await _frames(24)
		_check(game.duty.work_done == (wave + 1) * 3 and game.duty.quality == 1, "A follow-up or a chain clears the whole group")


func _lights(id: String) -> void:
	for gate in 6:
		if game.duty.completed:
			break
		var point: Vector2 = game.track.nav_target_pos
		if id == "alder_locomotive":
			await _place(point, Vector2(0, 23))
			_tap(game.hud._work_button)
		await _place(point, Vector2(3.5, 3.5))
		_check(game.duty.work_done == gate + 1, id + " passes the gate from an angle")
	if id == "alder_locomotive":
		_check(game.duty.quality == 0, "Signal grants gold on every gate")

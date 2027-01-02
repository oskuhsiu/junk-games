extends "res://tests/vr_ble_command_smoke.gd"

const Command = Protocol.CommandCode
const Interaction = Protocol.Interaction
const GO := Protocol.ACCELERATOR_HELD
const BRAKE := Protocol.BRAKE_HELD
const WIRE_VEHICLES := [
	"rally_pickup_v1", "comet_gt_v1", "patrol_car", "fire_engine", "ambulance",
	"box_truck", "road_roller", "city_bus", "parade_tank", "alder_locomotive", "airfield_plane",
	"biplane", "twin_turboprop", "jet_airliner",
	"passenger_van", "family_suv", "city_hatch", "family_sedan",
	"flatbed_tow", "mail_van", "baggage_tug", "refuse_truck",
	"street_sweeper", "snowplow", "bucket_truck", "mobile_crane",
	"concrete_mixer", "excavator", "forklift", "farm_tractor",
	"broadcast_truck", "offroad_pickup", "metro_taxi", "metro_bus", "delivery_scooter",
]

var _remote := Protocol.ControlInput.new()


func _exercise(_vectors: Dictionary) -> void:
	_game.hud.vehicle_previous_requested.emit()
	if not _check(_game.car.is_scooter, "Garage previews the scooter before VR selection"):
		return
	if not _press(_game.hud, "VRFlight"):
		return
	_game.vr_ble_host.set_connected(true)
	_remote.flags = Protocol.FLIGHT_INPUT_ENABLED | Protocol.TILT_CALIBRATED
	_send(Command.SET_SUBJECT, Protocol.CAR_SUBJECT)
	var selection := _latest_state()
	if not _check(selection != null and selection.phase == Protocol.Phase.SELECTION
			and selection.subject == Protocol.CAR_SUBJECT and selection.vehicle == 20
			and RacingGame.VEHICLE_IDS[selection.vehicle] == "baggage_tug", "VR Drive opens on the baggage tug"):
		return
	var expected := selection.vehicle
	for direction: int in [1, -1]:
		for step in WIRE_VEHICLES.size():
			expected = posmod(expected + direction, WIRE_VEHICLES.size())
			_send(Command.CYCLE_CHOICE, int(direction > 0))
			var state := _latest_state()
			var vehicle: String = WIRE_VEHICLES[expected]
			if not _check(state != null and state.phase == Protocol.Phase.SELECTION
					and state.subject == Protocol.CAR_SUBJECT and state.vehicle == expected
					and _snapshots.back()[9] == expected and RacingGame.VEHICLE_IDS[state.vehicle] == vehicle
					and _game._vr_overlay._vehicle == AppLocale.t(RacingGame.VEHICLE_NAMES[expected]),
					"VR cycle %+d selects wire slot %d / %s" % [direction, expected, vehicle]):
				return
			if direction < 0:
				continue
			_send(Command.START)
			if not _check(_game.vr_ble_host.connected and _latest_state().phase == Protocol.Phase.COUNTDOWN and _latest_state().vehicle == expected
					and _game.vr_drive != null and _game.car.vehicle_index == expected,
					"VR launches wire slot %d / %s" % [expected, vehicle]):
				return
			_send(Command.RETURN_TO_SELECTION)
			await process_frame
			if not _check(_latest_state().phase == Protocol.Phase.SELECTION and _latest_state().vehicle == expected,
					"VR returns to slot %d" % expected):
				return
	for id: String in ["baggage_tug", "mail_van", "broadcast_truck", "ambulance", "patrol_car", "delivery_scooter"]:
		if id == "ambulance" and not _press(_game.hud, "StereoVR"):
			return
		if id == "patrol_car" and not _press(_game.hud, "SingleView"):
			return
		var slot := RacingGame.VEHICLE_IDS.find(id)
		var offset := slot - _latest_state().vehicle
		for step in absi(offset):
			_send(Command.CYCLE_CHOICE, int(offset > 0))
		_send(Command.START)
		if not _check(_latest_state().phase == Protocol.Phase.COUNTDOWN and _game.vr_drive != null
				and _game.track is RacingGame.MetroCity and _game.car.vehicle_index == slot
				and _game.duty != null and not _game.track.nav_target_name.is_empty(), id + " starts a Metro order in VR"):
			return
		await _pedals(_remote, 0, 210)
		if not _check(_latest_state().phase == Protocol.Phase.FLIGHT and not _game.vr_drive.paused, id + " countdown ends"):
			return
		var five_gears := id in ["mail_van", "ambulance", "patrol_car", "delivery_scooter"]
		_check(bool(_latest_state().flags & 16) == five_gears, id + " advertises its gear count to the controller")
		var buttons := [1, 17, 5, 33, 9] if five_gears else [1, 5, 9]
		for index in buttons.size():
			await _pedals(_remote, buttons[index], 3)
			_check(_game.vr_drive.gear() == "D%d" % (index + 1), "%s receives gear %d" % [id, index + 1])
		await _pedals(_remote, BRAKE, 12)
		match id:
			"baggage_tug": await _baggage()
			"mail_van": await _mail()
			"broadcast_truck": await _broadcast()
			"ambulance", "patrol_car": await _siren(id)
			"delivery_scooter": await _delivery()
		_send(Command.RETURN_TO_SELECTION)
		await process_frame
		_check(not (_latest_state().flags & 16), "Selection releases the active gearbox")
		if not _check(_game.vr_ble_host.connected and _game.vr_drive == null and _game.duty == null
				and _latest_state().phase == Protocol.Phase.SELECTION and _latest_state().vehicle == slot,
				id + " returns to selection with the same vehicle and BLE connection"):
			return
		_check(not _game.audio._siren.playing, id + " leaves the selection screen quiet")


func _siren(id: String) -> void:
	var siren := _game.audio._siren
	var initial := _game.duty.wants_siren
	_check(_game.vr_drive.single_view == (id == "patrol_car") and siren.playing == initial, id + " starts with its assigned siren state")
	await _pedals(_remote, 0, 3)
	await _pedals(_remote, BRAKE, 299)
	_check(siren.playing == initial, id + " leaves the siren unchanged before five seconds")
	await _pedals(_remote, BRAKE, 2)
	_check(siren.playing != initial, id + " toggles its siren after a five-second brake hold")
	await _pedals(_remote, BRAKE, 310)
	_check(siren.playing != initial, id + " toggles only once per hold")
	await _pedals(_remote, 0, 3)
	await _pedals(_remote, BRAKE, 301)
	_check(siren.playing == initial, id + " toggles back after releasing and holding again")
	if id != "patrol_car":
		return
	await _pedals(_remote, 0, 3)
	await _pedals(_remote, GO | BRAKE, 310)
	_check(siren.playing, "Holding both pedals does not toggle the patrol siren")
	for step in range(1, 11):
		_remote.flags = step << 4
		await _pedals(_remote, 0, 30)
	_remote.flags = Protocol.FLIGHT_INPUT_ENABLED | Protocol.TILT_CALIBRATED
	_check(siren.playing, "Wheel calibration does not toggle the patrol siren")
	_game.vr_ble_host.set_connected(false)
	await _pedals(_remote, 0, 310)
	_check(siren.playing, "Automatic braking after disconnect does not toggle the siren")
	_game.vr_ble_host.set_connected(true)
	await _pedals(_remote, BRAKE, 180)
	_send(Command.SET_PAUSE, 1)
	_check(_game.vr_drive.paused and not siren.playing, "Pausing silences the patrol siren")
	_send(Command.SET_PAUSE, 0)
	await _pedals(_remote, 0, 210)
	await _pedals(_remote, BRAKE, 180)
	_check(not _game.vr_drive.paused and siren.playing, "Resume restores the siren and starts a fresh brake hold")


func _place_at_stop(approach := 0.0) -> void:
	var point: Vector2 = _game.track.nav_target_pos
	var direction: Vector2 = MetroCityRoads.distance_to_roads(point).tangent
	point -= direction * approach
	var heading := Basis.looking_at(Vector3(direction.x, 0, direction.y))
	_game.car.reset_to(Transform3D(heading, Vector3(point.x, 0.76, point.y)))
	await _pedals(_remote, 0, 25)


func _stop_for_work() -> bool:
	await _pedals(_remote, BRAKE, 45)
	if not _check(_game.car.speed_kph < 1.0 and _latest_state().interaction == Interaction.READY,
			"Stopping with the brake in the marked bay enables Work"):
		return false
	await _pedals(_remote, 0, 5)
	return _check(_latest_state().interaction == Interaction.READY, "Work stays available after releasing the brake")


func _baggage() -> void:
	var tug := _game.car
	var order := _game.duty
	var pickup := order.target_position
	await _pedals(_remote, BRAKE, 301)
	_check(not _game.siren_on and not _game.audio._siren.playing, "A baggage tug has no siren to toggle")
	await _pedals(_remote, 0, 5)
	_send(Command.OPERATE)
	_check(_latest_state().interaction == Interaction.NORMAL and not tug.freeze and order.stage == 0,
		"Braking and requesting work away from the pickup leaves the pedals active")
	var start := tug.global_position
	for tick in 480:
		await _pedals(_remote, GO, 1)
		if tug.global_position.distance_to(pickup) < 5.0:
			print("Tug approach in %d ticks, %.2f m driven, %.2f km/h" % [tick + 1, start.distance_to(tug.global_position), tug.speed_kph])
			break
	await _pedals(_remote, BRAKE, 3)
	if not _check(tug.global_position.distance_to(pickup) < 5.0 and tug.speed_kph > 1.0
			and _latest_state().interaction == Interaction.NORMAL, "Braking inside the bay at %.2f km/h keeps Work disabled" % tug.speed_kph):
		return
	if not await _stop_for_work():
		return
	var parked := tug.global_position
	print("Tug stop after 48 brake ticks, %.2f m driven, %.2f km/h" % [start.distance_to(parked), tug.speed_kph])
	_send(Command.CANCEL_WORK)
	_send(Command.OPERATE)
	await _pedals(_remote, GO, 22)
	_check(_latest_state().interaction == Interaction.NORMAL and order.stage == 0 and tug.global_position.distance_to(parked) > 0.1,
		"Cancel rejects a stale Work press and lets the tug reposition")
	for stop in 3:
		if stop > 0:
			await _place_at_stop()
			_check(_latest_state().interaction == Interaction.NORMAL, "Parking without braking keeps the accelerator available")
		if not await _stop_for_work():
			return
		_send(Command.OPERATE)
		await _pedals(_remote, 0, 3)
		_check(_latest_state().interaction == Interaction.BUSY and tug.freeze, "The tug parks during cart transfer")
		await _pedals(_remote, 0, 75)
		if not _check(order.stage == stop + 1 and not tug.freeze and _latest_state().interaction == Interaction.NORMAL,
				"Transfer %d advances once and returns control" % (stop + 1)):
			return
	_check(order.completed and _game.track.nav_target_name.is_empty(), "Unloading completes the order and clears the route")
	await _pedals(_remote, 0, 380)
	_check(_game.car == tug and not _game.duty.completed and _game.duty.stage == 0
		and _game.duty.target_position != pickup and not _game.track.nav_target_name.is_empty(),
		"Dispatch sends the same VR tug to a different pickup")


func _mail() -> void:
	for stop in 3:
		await _place_at_stop(14.0)
		for step in 30:
			await _pedals(_remote, GO, 6)
			if _game.duty.work_done > stop:
				break
		if not _check(_game.duty.work_done == stop + 1 and _game.car.speed_kph > 1.0 and not _game.car.freeze,
				"Mailbox %d receives a card in motion without a brake or Work press" % (stop + 1)):
			return
	_check(_game.duty.completed, "The mail route completes")


func _broadcast() -> void:
	for stop in 2:
		await _place_at_stop()
		if not await _stop_for_work():
			return
		_send(Command.OPERATE)
		await _pedals(_remote, 0, 4)
		if not _check(_latest_state().interaction == Interaction.TOOL and _game.car.freeze, "Raising the dish routes the pedals to the locked tool"):
			return
		var parked := _game.car.global_position
		var pedal := GO if _game.duty.detail.begins_with("Hold GO") else BRAKE
		await _pedals(_remote, pedal, 120)
		_check(_game.car.global_position.is_equal_approx(parked) and _game.car.freeze and _latest_state().interaction == Interaction.TOOL
			and _game.duty.detail == "Release pedals", "Signal lock keeps reading the tuning pedal")
		await _pedals(_remote, pedal, 95)
		_check(_game.duty.work_done == stop and _game.car.freeze, "Holding the tuning pedal cannot record a clip")
		await _pedals(_remote, 0, 45)
		_check(_game.duty.work_done == stop and _game.car.freeze, "A half-recorded clip keeps the truck stationary")
		await _pedals(_remote, 0, 50)
		if not _check(_game.duty.work_done == stop + 1 and not _game.car.freeze and _latest_state().interaction == Interaction.NORMAL,
				"Recording finishes clip %d and returns the pedals to driving" % (stop + 1)):
			return
		_check(_game.car.global_position.distance_to(parked) < 0.05 and _game.car.speed_kph < 1.0,
			"The truck stays parked through recording")
		await _pedals(_remote, 0, 5)
		await _pedals(_remote, GO, 24)
		_check(_game.car.speed_kph > 1.0, "A fresh accelerator press drives again")
	_check(_game.duty.completed, "Both clips complete the broadcast order")


func _delivery() -> void:
	var bike := _game.car
	var order := _game.duty as RacingGame.ScooterPickup
	var camera := _game._vr_stereo.flight_viewport.get_camera_3d()
	_check(absf((camera.global_position - bike.global_position).dot(bike.global_basis.x)) < 0.05, "Remote scooter follow camera is centered")
	for stage in 2:
		var bay := order.bay
		bike.reset_to(Transform3D(bay.global_basis, bay.global_position + Vector3.UP * 0.76))
		await _pedals(_remote, 0, 25)
		if not await _stop_for_work():
			return
		_send(Command.OPERATE)
		await _pedals(_remote, 0, 5)
		if not _check(_latest_state().interaction == Interaction.BUSY and bike.freeze and bike.scooter.handoff_active and is_equal_approx(camera.fov, 46.0),
				"Remote delivery stage %d starts handoff and exterior framing" % (stage + 1)):
			return
		for tick in 900:
			await _pedals(_remote, 0, 1)
			if not bike.scooter.handoff_active:
				break
		if not _check(not bike.scooter.handoff_active and not bike.freeze and _latest_state().interaction == Interaction.NORMAL
				and is_equal_approx(camera.fov, 64.0) and not _game.hud._driving_enabled,
				"Remote delivery stage %d finishes handoff without exposing touch pedals" % (stage + 1)):
			return
	_check(order.completed and _game.track.nav_target_name.is_empty(), "Remote delivery completes the meal order")
	await _pedals(_remote, 0, 380)
	_check(_game.car == bike and _game.duty is RacingGame.ScooterPickup and not _game.duty.completed
		and not _game.track.nav_target_name.is_empty(), "Remote delivery dispatches the next order")
	_send(Command.RETURN_TO_SELECTION)
	await process_frame
	if not _press(_game.hud, "StereoVR"):
		return
	_send(Command.START)
	await _pedals(_remote, 0, 210)
	_check(_latest_state().phase == Protocol.Phase.FLIGHT and _game.car.is_scooter and not _game.vr_drive.single_view
		and bool(_latest_state().flags & 16), "Stereo VR launches the 5-gear scooter delivery")

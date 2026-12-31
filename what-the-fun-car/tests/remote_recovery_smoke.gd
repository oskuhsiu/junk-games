extends "res://tests/remote_single_smoke.gd"


func _exercise(_vectors: Dictionary) -> void:
	if not _press(_game.hud, "VRFlight"):
		return
	_game.vr_ble_host.set_connected(true)
	_input_packet.flags = Protocol.FLIGHT_INPUT_ENABLED | Protocol.TILT_CALIBRATED
	await process_frame
	_send(Command.SET_SUBJECT, Protocol.CAR_SUBJECT)
	for id: String in ["mail_van", "family_sedan", "box_truck"]:
		var offset := RacingGame.VEHICLE_IDS.find(id) - _latest_state().vehicle
		for step in absi(offset):
			_send(Command.CYCLE_CHOICE, int(offset > 0))
		for mode: String in ["StereoVR", "SingleView"]:
			_tap(_game.find_child(mode, true, false))
			_send(Command.START)
			await _wait_for_start()
			var car := _game.car
			_check(_single_view_state() == (mode == "SingleView") and RacingGame.VEHICLE_IDS[car.vehicle_index] == id,
				mode + " starts with " + id)
			await _hit_wall(14.0)
			if mode == "StereoVR":
				_check(car.damage == 0.0 and _game._metro_crane == null, id + " stays undamaged in stereo")
			else:
				_check(car.damage > 0.0 and car.damage < 1.0 and not car.freeze, id + " takes partial damage in single view")
				await _hit_wall(34.0)
				var towing := _game._metro_crane != null and car.damage == 1.0 and car.freeze and _latest_state().interaction == Protocol.Interaction.BUSY
				_check(towing, id + " automatically calls a crane and locks remote controls at full damage")
				if towing and id != "box_truck":
					await _verify_repair()
			_send(Command.RETURN_TO_SELECTION)
			await process_frame
			_check(_game.vr_drive == null and _game._metro_crane == null and _game.vr_ble_host.connected,
				id + " returns to selection without a pending tow")


func _hit_wall(speed: float) -> void:
	var car := _game.car
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(62, 0.76, 283)))
	await _pedals(_input_packet, 0, 24)
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 3, 0.4)
	collider.shape = shape
	wall.add_child(collider)
	wall.position = car.global_position + Vector3.FORWARD * 6.0
	root.add_child(wall)
	var impacts: Array[float] = []
	var record := func(impact: float, normal: Vector3) -> void:
		if absf(normal.z) > 0.9:
			impacts.append(impact)
	car.collision_event.connect(record)
	car.linear_velocity = Vector3.FORWARD * speed
	await _pedals(_input_packet, 0, 30)
	car.collision_event.disconnect(record)
	_check(not impacts.is_empty() and impacts.max() > 0.8 * speed, "The vehicle strikes the test wall at speed")
	wall.queue_free()


func _verify_repair() -> void:
	var car := _game.car
	var duty := _game.duty
	var crane := _game._metro_crane
	_send(Command.SET_PAUSE, 1)
	var pose := crane.global_transform
	await _pedals(_input_packet, 1, 35)
	_check(crane.global_transform == pose and car.freeze, "Pause holds the recovery in place")
	_send(Command.SET_PAUSE, 0)
	await _wait_for_start()
	var carried := false
	for tick in 3600:
		await _pedals(_input_packet, 1, 1)
		if _game._metro_crane == null:
			break
		carried = carried or (car.global_position.y > 1.4 and car.freeze and car.speed_kph == 0.0)
	_check(carried and _game._metro_crane == null and _game.track.encloses_repair_footprint(car.road_footprint()),
		"The crane delivers the disabled vehicle to a repair bay")
	await _pedals(_input_packet, 1, 170)
	_check(car.damage == 1.0 and _latest_state().interaction == Protocol.Interaction.BUSY, "Controls remain locked during repairs")
	await _pedals(_input_packet, 1, 40)
	_check(_game.car == car and _game.duty == duty and car.damage == 0.0 and not car.freeze and car.speed_kph < 1.0,
		"Automatic repair restores the same vehicle and job without applying a held pedal")
	await _pedals(_input_packet, 0, 5)
	await _pedals(_input_packet, 1, 30)
	_check(car.speed_kph > 5.0, "A fresh accelerator press drives the repaired vehicle")

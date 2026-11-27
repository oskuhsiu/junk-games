extends SceneTree

const Haul = preload("res://scripts/haul_duty.gd")
const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var duty: Haul
var record_path := "res://build/haul-%d.cfg" % OS.get_process_id()
var id := ""
var travelled := 0.0
var cart_angle := 0.0
var problem := false
var cart_step := 0.0
var deck_clearance := INF


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	var filter := OS.get_cmdline_user_args()
	_open()
	for vehicle: String in Haul.CALLS:
		if not filter.is_empty() and not filter.has(vehicle):
			continue
		id = vehicle
		travelled = 0
		while RacingGame.VEHICLE_IDS[game.vehicle_index] != id:
			game.hud.vehicle_requested.emit()
		check(game.duty is Haul, "Garage selected the duty")
		game.hud.event_previous_requested.emit()
		check(game.duty == null, "Garage selected the test drive")
		game.hud.start_requested.emit()
		Input.action_press("accelerate")
		await frames(45)
		check(game.car.speed_kph > 2, "Test drive moves on the accelerator")
		var camera := game.camera_mode
		game.hud.view_requested.emit()
		check(game.camera_mode != camera, "View switched")
		Driver.release()
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		game.hud.event_requested.emit()
		game.hud.start_requested.emit()
		duty = game.duty as Haul
		await frames(3)
		press()
		check(duty.work_done == 0 and duty.stage == 0, "Grid work cannot advance")
		match id:
			"city_bus":
				for i in 3:
					await park(duty._bays[i].global_position)
					press()
					check(duty.park_lock and duty._door_open, "Open doors hold bus on platform")
					if i == 0:
						Input.action_press("accelerate")
						await frames(20)
						Driver.release()
						check(duty.quality == 2 and duty.stage == 0, "One open-door departure fault")
					await finished_action()
					check(not duty._items[i].visible and duty._exiting[i].visible and duty.locked, "Platform passenger exchange")
					press()
					await finished_action()
			"box_truck":
				await park(duty._bays[0].global_position)
				await work()
				check(duty._load == 2 and duty.drive_factor < 0.8, "Two consignments loaded")
				await strike_barrier()
				var previous := duty.quality
				await park(duty._bays[2].global_position)
				press()
				check(duty.work_done == 0 and duty.quality == previous + 1, "Wrong dock rejects cargo")
				for i in [1, 2]:
					await park(duty._bays[i].global_position)
					await work()
			"flatbed_tow":
				await park(duty._bays[0].global_position)
				await work()
				check(duty._load == 1 and game.car.center_of_mass.z > 0.35, "Recovered coupe shifts weight to rear")
				press()
				check(duty._load == 1 and duty.quality == 2, "Outside garage keeps the coupe aboard")
				await park(duty._bays[1].global_position)
				check(duty._items[0].global_position.distance_to(game.car.global_position) < 2.0, "Coupe physically rides the bed")
				await work()
			"mail_van":
				await park(duty._bays[1].global_position)
				press()
				check(duty.work_done == 0 and duty.quality == 2, "Wrong box keeps first card")
				for bay in duty._bays:
					await park(bay.global_position)
					await work()
			"baggage_tug":
				await park(duty._bays[0].global_position)
				press()
				press()
				check(duty._coupled == 2, "Both drawbars coupled")
				press()
				check(duty._coupled == 1 and duty.quality == 1, "Second cart released outside gate")
				press()
				await park(duty._bays[1].to_global(Vector3(0, 0, 6.4)))
				press()
				check(duty._coupled == 2 and duty.work_done == 0 and not duty.locked, "Front alone cannot check in")
				check(cart_angle > 0.035, "Carts articulated through the curve")
				await park(duty._bays[1].to_global(Vector3(0, 0, -3.1)))
				await work()
			"refuse_truck":
				for i in 2:
					await park(duty._bays[i].global_position)
					await work()
				await park(duty._bays[2].global_position)
				await frames(60)
				check(duty._load == 2 and duty.work_done == 0, "Parking at third bin retains load")
				press()
				check(duty._collected == 2 and duty.quality == 1, "Full body rejects the third bin")
				for i in [3, 2, 3]:
					await park(duty._bays[i].global_position)
					await work()
		check(duty.completed and game.finished and not game.running, "Shift reached normal results")
		var section := game._record_section()
		var saved := ConfigFile.new()
		check(saved.load(record_path) == OK, "Result saved")
		var quality := roundi(duty.quality)
		check(saved.get_value(section, "quality", -1) == quality, "Correct quality recorded")
		var elapsed := game.lap_time
		check(is_equal_approx(saved.get_value(section, "elapsed_seconds", -1), elapsed), "Elapsed time recorded")
		check(duty._tool_samples.size() >= 2 and not duty._tool_player.playing, "Separate tool sounds fired and settled")
		print("HAUL %s / %s / %s / %.1f m / %.2f s / sounds %s" % [id, duty.work_label, duty.quality_label, travelled, elapsed, duty._tool_samples.keys()])
		game.hud.restart_requested.emit()
		duty = game.duty as Haul
		check(game.running and duty.stage == 0 and duty.work_done == 0 and duty.quality == 0 and duty._load == 0 and duty._coupled == 0 and not duty.locked and not duty._tool_player.playing, "Retry resets equipment, objectives and audio")
		check(duty._items[0].visible, "First set of cargo restored")
		press()
		await park(duty._bays[0].global_position)
		press()
		await frames(8)
		var previous_duty := duty
		game.hud.restart_requested.emit()
		duty = game.duty as Haul
		check(not previous_duty.is_inside_tree() and duty.stage == 0 and duty._items[0].visible and not duty.locked and not duty._tool_player.playing, "Retry during work resets the scene and operation sound")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		game.queue_free()
		await process_frame
		_open()
		while RacingGame.VEHICLE_IDS[game.vehicle_index] != id:
			game.hud.vehicle_requested.emit()
		check(game._record.get_value(section, "quality", -1) == quality and is_equal_approx(game._record.get_value(section, "elapsed_seconds", -1.0), elapsed) and game.hud._menu_best.text.begins_with("BEST"), "Unfinished retry preserves record after reload")
		if id == "baggage_tug":
			await _reverse_trial()
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	DirAccess.remove_absolute(record_path)
	quit(1 if problem else 0)


func _reverse_trial() -> void:
	game.hud.event_requested.emit()
	game.hud.start_requested.emit()
	for attempt in 3:
		duty = game.duty
		var cart := duty._items[0]
		var original := cart.global_transform
		check(duty.reversing_trial and duty.stage == 0 and duty._coupled == 0 and duty.quality == 0, "New reversing attempt starts with empty uncoupled cart")
		press()
		check(duty.stage == 0, "Misaligned hitch rejected")
		var eye := cart.to_global(Vector3(0, 0, -1.70))
		await _drive_axle(game.car, game.car.global_position + eye - game.car.work_tip_world(), true, 0)
		press()
		check(duty.stage == 1 and duty._coupled == 1, "Stopped aligned hitch coupled")
		var before := cart.global_position
		await frames(2)
		cart_step = before.distance_to(cart.global_position)
		deck_clearance = INF
		await _drive_axle(cart, duty._bays[1].global_position, false, 0)
		press()
		check(duty.stage == 1 and not game.finished, "Forward parking before pull-up line rejected")
		await _drive_axle(cart, duty._bays[0].to_global(Vector3(0, 0, -0.5)), false, 0)
		check(duty.stage == 2, "Cart crosses pull-up line straight")
		if attempt == 0:
			Input.action_press("reverse")
			Input.action_press("steer_right")
			for f in 500:
				if game.finished:
					break
				await physics_frame
			Input.action_release("reverse")
			Driver.release()
			check(game.finished and not duty.completed and duty.quality > 60 and game.hud._result_title.text == "TRY AGAIN", "Over 60 degrees stops run and offers retry")
			check(not game._record.has_section(game._record_section()), "Failed attempt does not set a record")
			print("APRON jackknife ", duty.quality, " degrees, result ", game.hud._result_title.text)
		else:
			await _drive_axle(cart, duty._bays[1].to_global(Vector3(0, 0, -2.0)), true, 0)
			press()
			check(duty._coupled == 1 and not game.finished and not duty._cart_in_bay(), "Straddling cart cannot be released")
			await _drive_axle(cart, duty._bays[1].global_position, true, attempt - 1)
			press()
			check(game.finished and duty.completed and duty._coupled == 0 and game.car.speed_kph < 1 and duty._cart_in_bay(), "Stopped cart fully reversed inside and uncoupled")
			check(game.hud._result_splits[1].text.contains("max hitch angle") and game.hud._result_time.text == game.hud.format_time(game.lap_time), "Result reports elapsed time and maximum angle")
			check(cart_step < 0.22 and deck_clearance > 0, "Continuous cart position and separated vehicle bodies")
			if attempt == 2:
				check(duty.quality > 0.5, "Countersteer run exercises articulation")
			print("APRON ", ["fold", "straight", "countersteer"][attempt], " time ", game.lap_time, " max angle ", duty.quality, " max step m ", cart_step, " minimum tug/deck clearance m ", deck_clearance)
		if attempt < 2:
			game.hud.restart_requested.emit()
			duty = game.duty
			check(duty._items[0].global_transform.is_equal_approx(original), "Retry restores parked empty trailer")
	game.hud.selection_requested.emit()


func _drive_axle(body: Node3D, target: Vector3, reverse: bool, correction: int) -> void:
	var pedal := "reverse" if reverse else "accelerate"
	var frame := duty._bays[1].global_basis
	var cart := duty._items[0]
	var previous := cart.global_position
	var moving_check := false
	for tick in 1200:
		var remaining := (target - body.global_position).dot(frame.z) * (1.0 if reverse else -1.0)
		var speed := game.car.speed_kph / 3.6
		if remaining < 0.10 and speed < 0.12:
			if reverse and target == duty._bays[1].global_position:
				check(moving_check, "Attempted moving release with all cart corners inside")
			Input.action_release(pedal)
			Driver.release()
			return
		if duty._coupled == 1:
			cart_step = maxf(cart_step, previous.distance_to(cart.global_position))
			previous = cart.global_position
			for side: float in [-0.775, 0.775]:
				var corner := game.car.to_local(cart.to_global(Vector3(side, 0.38, -1.125)))
				deck_clearance = minf(deck_clearance, corner.z - 1.39)
		if not moving_check and speed > 0.3 and duty.stage == 2 and duty._cart_in_bay():
			press()
			check(not game.finished and duty._coupled == 1, "Moving cart inside bay rejected")
			moving_check = true
		var steer := 0.0
		if correction > 0:
			steer = 0.26 if tick < 35 else (-0.35 if tick < 73 else 0.0)
		Input.action_press("steer_right", maxf(0.0, steer))
		Input.action_press("steer_left", maxf(0.0, -steer))
		var pace := clampf(remaining * 1.1, 0, 1.6)
		Input.action_press(pedal, clampf((pace - speed) * 1.4, 0, 1))
		Input.action_press("brake", clampf((speed - pace) * 1.1, 0.4 if remaining < 0.10 else 0.0, 1.0))
		await physics_frame
		if game.finished:
			break
	Input.action_release(pedal)
	Driver.release()
	check(false, "Axle missed target %s at %s with %.2f degree hitch" % [target, body.global_position, duty.quality])


func _open() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = record_path
	root.add_child(game)


func check(ok: bool, message: String) -> void:
	if not ok:
		problem = true
		push_error("%s: %s" % [id, message])
		quit(1)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func press() -> void:
	game.hud.work_requested.emit()


func work() -> void:
	press()
	check(duty.locked and duty._tool_player.playing, "Work starts parked with tool sound")
	await finished_action()


func finished_action() -> void:
	for i in 200:
		if duty._phase.is_empty():
			return
		await physics_frame
	check(false, "Equipment failed to finish")


func strike_barrier() -> void:
	var barrier := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 2.0, 0.8)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	barrier.add_child(collider)
	root.add_child(barrier)
	barrier.global_transform = game.car.global_transform.translated_local(Vector3(0, 0, -12))
	var before := duty.quality
	Input.action_press("accelerate")
	for i in 400:
		await physics_frame
		if duty._cargo_hits > 0:
			break
	Driver.release()
	check(duty._cargo_hits == 1 and duty.quality == before + 1, "Physical collision registered in cargo condition and score")
	barrier.queue_free()
	await frames(4)


func park(point: Vector3) -> void:
	var track := game.track
	var target_offset := track.progress_at(point)
	var first := track.progress_at(game.car.global_position)
	var reversing := target_offset < first - 2 and first < track.track_length - 10
	var pedal := "reverse" if reversing else "accelerate"
	var direction := -1.0 if reversing else 1.0
	var lane := track.sample_transform(target_offset).affine_inverse() * point
	var last := game.car.global_position
	for i in 3600:
		var car := game.car
		if duty._coupled == 2:
			cart_angle = maxf(cart_angle, duty._items[0].global_basis.z.angle_to(duty._items[1].global_basis.z))
		var position := car.global_position
		travelled += position.distance_to(last)
		last = position
		var offset := track.progress_at(position)
		if offset > track.track_length - 10:
			offset -= track.track_length
		var remaining := (target_offset - offset) * direction
		var speed := car.speed_kph / 3.6
		if remaining <= 0.58 and speed < 0.24:
			Input.action_release(pedal)
			Driver.release()
			await frames(3)
			return
		var ahead := clampf(5.0 + speed * 0.6, 5.0, 11.0)
		var center := track.sample_transform(offset + ahead * direction)
		var aim := (center.origin + center.basis.x * lane.x - position).slide(Vector3.UP)
		var steering := clampf(2.0 * aim.dot(car.global_basis.x) * maxf(speed, 4.5) / maxf(aim.length_squared(), 1.0) / 0.60, -1, 1)
		var wanted := clampf(remaining * 0.67, 0, 3.1 if reversing else 11.0)
		Input.action_press(pedal, clampf((wanted - speed) * 0.87, 0, 1))
		Input.action_press("brake", clampf((speed - wanted) * 0.70, 0.3 if remaining <= 0.58 else 0, 0.85))
		Input.action_press("steer_right", maxf(steering, 0))
		Input.action_press("steer_left", maxf(-steering, 0))
		await physics_frame
	Input.action_release(pedal)
	Driver.release()
	check(false, "Parking timed out at %s for %s" % [game.car.global_position, point])

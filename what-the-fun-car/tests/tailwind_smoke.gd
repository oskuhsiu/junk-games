extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var failures := 0
var collected := {}
var activated := {}
var cpu_straights := true
var record_path := OS.get_temp_dir().path_join("tailwind-smoke-%d.cfg" % OS.get_process_id())


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if ok:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)


func open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)


func touch(finger: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = point
	event.pressed = down
	root.push_input(event, true)


func tap(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	touch(2, point, true)
	touch(2, point, false)


func use_key() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func changed(racer: ArcadeCar) -> void:
	var slot := game.tailwind.slots[racer]
	if slot.held:
		collected[racer] = slot.claimed
	elif slot.seconds > 0.0:
		activated[racer] = int(activated.get(racer, 0)) + 1
		if racer != game.car:
			cpu_straights = cpu_straights and racer.wants_tailwind(game.track) and slot.marker.is_visible_in_tree()


func run() -> void:
	var legacy := ConfigFile.new()
	var solo_pure := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"
	legacy.set_value(solo_pure, "best_lap_seconds", 58.4)
	legacy.save(record_path)
	open_game()
	await process_frame
	check(not game.items_enabled and game.hud._garage_items.is_visible_in_tree() and game._record_section() == solo_pure and is_equal_approx(game.best_lap, 58.4), "Legacy solo pure best loads with visible Items OFF")
	root.size = Vector2i(1024, 768)
	await process_frame
	var button := game.hud._garage_items
	var within := Rect2(Vector2.ZERO, game.hud.size)
	check(absf(game.hud.size.aspect() - 4.0 / 3.0) < 0.02 and within.encloses(button.get_global_rect()) and not button.get_global_rect().intersects(game.hud._garage_kit.get_global_rect()) and not game.hud._ticket.get_global_rect().intersects(button.get_global_rect()), "4:3 garage Items switch fits alongside body kit")
	game.hud._drive_button.pressed.emit()
	await physics_frame
	check(game.tailwind == null and game.car.forward_drive_scale == 1.0 and not game.hud._work_button.visible and not game.car.has_node("TailwindMarker"), "Pure run creates no pickups, inventory, effects or action")
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	tap(game.hud._garage_items)
	game.hud._opponent_button.pressed.emit()
	game.hud._pace_button.pressed.emit()
	var item_key := game._record_section()
	check(item_key == "breakwater_bay_v1/rally_pickup_v1/tailwind_1lap_v1/1_rivals_expert" and game.best_lap == 0.0, "Item, rules version, course, vehicle, field size and difficulty select the record")
	game.hud._drive_button.pressed.emit()
	game.tailwind.slot_changed.connect(changed)
	var expected_gates := true
	for index in 2:
		var gate := game.tailwind.gates[index]
		var fraction := 0.2 if index == 0 else 0.6
		expected_gates = expected_gates and absf(game.track.progress_at(gate.global_position) - game.track.track_length * fraction) < 0.3 and gate.get_node("Wordmark").is_visible_in_tree()
	check(expected_gates and game.tailwind.slots.size() == 2, "Two marked gates cover 20% and 60%, with one slot per entrant")
	var used_touch := false
	var used_key := false
	var canceled := false
	var expired := false
	var active_ticks := 0
	var cpu := game.opponents[0]
	for frame in 12000:
		if not game.finished:
			Driver.drive(game, false, 0.86)
			var slot := game.tailwind.slots[game.car]
			if slot.held and not game.car.braking:
				if not used_touch:
					var pedal := game.hud._accelerator
					var point := pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
					touch(1, point, true)
					tap(game.hud._work_button)
					used_touch = slot.seconds > 0.0
					check(used_touch and Input.is_action_pressed("accelerate") and is_equal_approx(game.car.forward_drive_scale, 1.35) and game.hud._work_button.text == "TAILWIND ACTIVE", "Short second-finger tap boosts without releasing the accelerator")
					touch(1, point, false)
					game.hud.pause_requested.emit()
					var paused_seconds := slot.seconds
					var paused_claimed := slot.claimed
					for tick in 20:
						await physics_frame
					check(slot.seconds == paused_seconds and slot.claimed == paused_claimed and game.car.freeze, "Pause freezes boost clock and inventory")
					game.hud.pause_requested.emit()
					Input.action_press("brake")
					for tick in 4:
						await physics_frame
					canceled = slot.seconds == 0.0 and not slot.marker.visible and game.car.forward_drive_scale == 1.0
					Input.action_release("brake")
				elif not used_key:
					use_key()
					used_key = slot.seconds > 0.0
			if used_key and slot.seconds > 0.0:
				Input.action_release("brake")
				active_ticks += 1
			if used_key and active_ticks > 0 and slot.seconds == 0.0:
				expired = true
		await physics_frame
		if game.finished and cpu.finish_time >= 0.0:
			break
	Driver.release()
	check(used_touch and used_key and canceled and expired and active_ticks in range(119, 121), "F activation, immediate brake cancellation and timed expiry after %d ticks" % active_ticks)
	check(collected.get(game.car) == 3 and activated.get(game.car) == 2 and int(collected.get(cpu, 0)) > 0 and int(activated.get(cpu, 0)) > 0 and cpu_straights, "Player and CPU physically claimed and activated; CPU displayed a marker on straights")
	check(game.finished and game.completed_laps == 1 and cpu.finish_time > 0.0 and cpu.checkpoint == 4, "Both finish valid item laps, player %.2f s and CPU %.2f s" % [game.lap_time, cpu.finish_time])
	check(game.tailwind == null and game.car.forward_drive_scale == 1.0 and not game.car.has_node("TailwindMarker") and not cpu.has_node("TailwindMarker"), "Finish clears gates, all slots and effects")
	var time := game.best_lap
	var disk := ConfigFile.new()
	check(disk.load(record_path) == OK and is_equal_approx(disk.get_value(item_key, "best_lap_seconds"), time) and is_equal_approx(disk.get_value(solo_pure, "best_lap_seconds"), 58.4), "Saved item result leaves legacy pure best intact")
	await gate_reentry_and_force()
	await exits_and_slots()
	game.queue_free()
	await process_frame
	open_game()
	await process_frame
	tap(game.hud._garage_items)
	game.hud._opponent_button.pressed.emit()
	game.hud._pace_button.pressed.emit()
	check(is_equal_approx(game.best_lap, time), "Garage reloads the saved item result with the same settings")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(record_path)
	OS.delay_msec(200)
	quit(1 if failures else 0)


func cross_gate(index: int) -> void:
	var gate := game.tailwind.gates[index]
	var pose := gate.global_transform.translated_local(Vector3(0, 0.75, 0.85))
	game.car.reset_to(pose)
	for frame in 3:
		await physics_frame
	game.car.linear_velocity = -pose.basis.z * 9.0
	for frame in 12:
		await physics_frame


func gate_reentry_and_force() -> void:
	game.hud.restart_requested.emit()
	var slot := game.tailwind.slots[game.car]
	await cross_gate(0)
	check(slot.held and slot.claimed == 1, "Forward crossing grants the first gate")
	use_key()
	await cross_gate(1)
	check(slot.seconds > 0.0 and slot.claimed == 1 and not slot.held, "Active boost excludes a second pickup")
	Input.action_press("brake")
	for frame in 4:
		await physics_frame
	Input.action_release("brake")
	await cross_gate(0)
	check(not slot.held and slot.claimed == 1, "Returning through a claimed gate gives no additional ticket")
	await cross_gate(1)
	check(slot.held and slot.claimed == 3, "Unclaimed gate grants a ticket once the boost is over")

	var controls: Array[ArcadeCar] = []
	for lane: float in [-3.5, 3.5]:
		var car := ArcadeCar.new()
		game.track.add_child(car)
		controls.append(car)
		car.reset_to(game.track.sample_transform(70.0).translated_local(Vector3(lane, 0.75, 0.0)))
	game.car.reset_to(game.track.sample_transform(70.0).translated_local(Vector3(0.0, 0.75, 0.0)))
	for frame in 65:
		await physics_frame
	var forward := -game.car.global_basis.z
	var racers: Array[ArcadeCar] = [game.car, controls[0], controls[1]]
	for racer in racers:
		racer.linear_velocity = forward * 4.0
	Input.action_press("accelerate_max")
	await physics_frame
	controls[0].set_controls(0, 1, 0)
	use_key()
	var initial := PackedFloat32Array()
	for racer in racers:
		initial.append(racer.linear_velocity.dot(forward))
	for frame in 6:
		await physics_frame
	var change := PackedFloat32Array()
	for index in racers.size():
		change.append(racers[index].linear_velocity.dot(forward) - initial[index])
	var ratio := (change[0] - change[2]) / (change[1] - change[2])
	check(absf(ratio - 1.35) < 0.035, "Measured forward drive vs matching powered and coasting cars is %.3fx" % ratio)
	Input.action_release("accelerate_max")
	for car in controls:
		car.queue_free()


func exits_and_slots() -> void:
	game.hud.restart_requested.emit()
	var race := game.tailwind
	var slot := race.slots[game.car]
	check(slot.claimed == 0 and not slot.held and slot.seconds == 0.0 and not slot.marker.visible and game.car.forward_drive_scale == 1.0, "Retry starts fresh slots and gates")
	for frame in 8000:
		Driver.drive(game, false)
		await physics_frame
		if game._next_checkpoint >= 3:
			break
	Driver.release()
	check(slot.held and slot.claimed == 1, "Passing the second gate with a full slot adds no second ticket")
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	check(game.tailwind == null and not game.car.has_node("TailwindMarker"), "Return to garage releases a held ticket")
	game.hud.course_requested.emit()
	check(game.best_lap == 0.0 and game._record_section().begins_with("red_mesa_v1"), "Changing course selects its separate record")
	game.hud._pace_button.pressed.emit()
	check(game._record_section().ends_with("1_rivals_club"), "Difficulty selects a separate record")
	game.hud._opponent_button.pressed.emit()
	check(game._record_section().ends_with("2_rivals_club"), "Field size selects a separate record")
	tap(game.hud._garage_items)
	check(game._record_section().ends_with("time_trial_1lap_v1/2_rivals_club"), "Pure competition has its own record")
	tap(game.hud._garage_items)
	game.hud._drive_button.pressed.emit()
	collected.clear()
	activated.clear()
	game.tailwind.slot_changed.connect(changed)
	for frame in 10000:
		if not game.finished:
			Driver.drive(game, false, 0.75)
			if game.tailwind.slots[game.car].held:
				use_key()
		await physics_frame
		if game.finished and game.opponents.all(func(r): return r.finish_time > 0.0):
			break
	Driver.release()
	check(game.finished and game.opponents.all(func(r): return r.finish_time > 0.0 and r.checkpoint == 4) and activated.size() == 3, "Red Mesa player and two CPU racers use Tailwind and finish ordered laps")
	game.hud.selection_requested.emit()
	game.hud.event_requested.emit()
	game.hud._drive_button.pressed.emit()
	check(game.tailwind == null and game.gates != null and not game.hud._garage_items.visible, "Stamp Run retains only its stamp gates")
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	game.hud.free_drive_requested.emit()
	check(game.free_drive and game.tailwind == null and not game.car.has_node("TailwindMarker"), "Free drive retains a clean car without item state")
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	game.hud.events_requested.emit()
	game.hud.vehicle_requested.emit()
	game.hud.vehicle_requested.emit()
	game.hud._drive_button.pressed.emit()
	check(game.duty != null and game.tailwind == null and not game.hud._item_race and game.car.forward_drive_scale == 1.0, "Dispatch keeps its own work controls and unboosted car")

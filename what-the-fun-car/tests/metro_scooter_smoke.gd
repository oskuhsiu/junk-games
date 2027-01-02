extends "res://tests/dispatch_shift_smoke.gd"

const Driver = preload("res://tools/road_input.gd")
const Protocol = RacingGame.VrBleProtocol
const VrSmoke = preload("res://tests/vr_metro_smoke.gd")
const OUTPUT := "/tmp/wtfc-scooter-"
const MAPS := ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "AlderValeRailway", "ZhushanStreets"]

var desktop := DisplayServer.get_name() != "headless"
var low_frame: Image


func _run() -> void:
	var storage := DirAccess.create_temp("metro-scooter")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var hud := game.hud
	_tap(hud._vehicle, 0.08)
	await _frames(3)
	if _check(game.car.is_scooter and hud._metro_duty_button.is_visible_in_tree()
			and hud._vehicle_duty_label.text == AppLocale.t("METRO DUTY"), "Garage previews the scooter and offers its duty"):
		await _inspect_scooter()
		_tap(hud._drive_button)
		await _frames(20)
		_check(game.running and game.free_drive and game.car.is_scooter and game.duty == null and game.car.grounded,
			"Garage Drive starts Free Drive on the scooter")
		_key(KEY_P)
		_tap(hud._pause_garage)
		_tap(hud._metro_duty_button)
		await _frames(25)
		if _check(game.running and game.track is City and game.duty is RacingGame.ScooterPickup and game.car.grounded,
				"Metro Duty starts a live delivery"):
			var city := game.track as City
			_check(city.actors.equivalent_count == 116 and game._driving_preferences.traffic_density() == DrivingPreferences.TrafficDensity.LOW,
				"Automatic traffic is Medium for delivery while ordinary driving stays Low")
			_check(city.nav_target_name == "ROASTERY · Midtown Strip"
				and city.route_assist_enabled and hud._duty_panel.is_visible_in_tree(),
				"GPS and duty panel target the actual storefront")
			_key(KEY_N)
			_check(not city.route_assist_enabled, "Existing GPS control switches off guidance")
			_key(KEY_N)
			await _ride()
			await _handoff(false)
			_key(KEY_R)
			await _frames(25)
			await _handoff(true)
			await _restart_and_traffic()
			await _check_exclusions()
	Driver.release()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	print("Metro scooter %s: %d checks, %d failures" % [DisplayServer.get_name(), checks, failures])
	quit(int(failures > 0))


func _frames(n: int) -> void:
	for frame in n:
		await physics_frame


func _inspect_scooter() -> void:
	var bike := game.car.scooter
	_check(bike.model.find_children("*Wheel", "Node3D", false, false).size() == 2 and bike.shell.find_child("Footboard", true, false).position.y < 0.3,
		"Two small wheels surround a low step-through footboard")
	_check(bike.box.get_parent().name == &"RearRack" and bike.box.is_ancestor_of(bike.lid)
		and bike.box.find_children("SteamWheel", "Node3D", true, false).size() == 3, "Three insulated panels display the steam wheel under a hinged lid")
	for side: String in ["Left", "Right"]:
		var sleeve := bike.rider.get_node(side + "Sleeve") as Node3D
		_check(bike.shell.find_child(side + "Mirror", true, false).is_visible_in_tree() and sleeve.get_node("SteamWheel").is_visible_in_tree(),
			side + " mirror and sleeve emblem are visible")
	_check(_gripping(), "Both gloved hands meet the grips")
	await _capture("garage")
	if desktop:
		bike.rider.hide()
		bike.box.hide()
		await _frames(2)
		await _capture("shell")
		bike.rider.show()
		bike.box.show()


func _gripping() -> bool:
	var bike := game.car.scooter
	for side: String in ["Left", "Right"]:
		var glove := bike.rider.get_node(side + "Glove") as Node3D
		var grip := bike.shell.find_child(side + "Grip", true, false) as Node3D
		if glove.global_position.distance_to(grip.global_position) > 0.015:
			return false
	return true


func _ride() -> void:
	var car := game.car
	var bike := car.scooter
	var front := bike.model.get_node("FrontWheel") as Node3D
	var rear := bike.model.get_node("RearWheel") as Node3D
	var left := bike.rider.get_node("LeftFoot") as Node3D
	var right := bike.rider.get_node("RightFoot") as Node3D
	var board := bike.shell.find_child("Footboard", true, false) as Node3D
	var spawn := car.global_position
	await _park(game.duty.bay)
	var start := car.global_transform
	_check(car.forward_gears == 5, "The scooter has five forward gears")
	_check(front.position.z > 0.6 and rear.position.z < -0.6 and front.position.y < 0.3 and rear.position.y < 0.3, "Short wheels sit on separate centerline axles")
	_check(absf((game.camera.global_position - car.global_position).dot(car.global_basis.x)) < 0.05, "Chase camera is centered behind the scooter")
	_check(_framed([bike.rider.find_child("Helmet", true, false), bike.rider.get_node("LeftElbow"), bike.rider.get_node("RightElbow"), bike.lid]), "Chase frames helmet, both elbows and lid")
	await _capture("chase")
	Input.action_press("accelerate_max")
	Input.action_press("steer_left")
	await _frames(30)
	var low := _lean("low")
	_check(car.grounded and car.speed_kph > 4 and car.speed_kph < 20 and absf(low) < 6.0 and low < 0.0, "Stable low-speed start banks slightly left")
	_check(front.basis.x.z < -0.3 and rear.basis.x.is_equal_approx(Vector3.RIGHT) and _gripping(), "Only the front axle steers and both hands follow its grips")
	_check(absf(left.global_position.y - board.global_position.y) < 0.05 and absf(right.global_position.y - board.global_position.y) < 0.05,
		"Both feet ride on the footboard")
	var front_tread := front.basis.y
	var rear_tread := rear.basis.y
	await _capture("slow")
	await _frames(3)
	_check(front.basis.y.distance_to(front_tread) > 0.1 and rear.basis.y.distance_to(rear_tread) > 0.1, "Both wheels roll on the road")
	_key(KEY_F)
	_check(not bike.handoff_active and not car.freeze, "Moving past the bay cannot start work")
	await _frames(78)
	var fast := _lean("high")
	_check(car.speed_kph > 30 and fast < low - 10.0 and (start.affine_inverse() * car.global_position).x < -1.0,
		"Same full left input produces a sharper bank at higher speed and turns left")
	await _capture("fast")
	Input.action_press("brake")
	await _frames(5)
	Input.action_release("brake")
	var skidding := false
	for frame in 32:
		await physics_frame
		if car._smoke.size() == 1 and car._smoke[0].is_visible_in_tree() and car._smoke[0].emitting and car._skid_marks.visible_instance_count > 0:
			var source := car._smoke[0].global_position
			skidding = source.distance_to(rear.global_position) < 0.3 and source.distance_to(front.global_position) > 1.1
			break
	_check(skidding, "A brake tap produces smoke and a skid trail at the rear wheel alone")
	Input.action_release("accelerate_max")
	Input.action_press("brake")
	await _frames(95)
	_check(car.grounded and car.speed_kph < 0.5 and absf(_lean("stopped")) < 0.05, "Braking with steering held returns upright")
	_check(absf(right.global_position.y - bike.model.global_position.y) < 0.025 and left.global_position.y > right.global_position.y + 0.2,
		"Only one foot plants on the road")
	Driver.release()
	_key(KEY_R)
	await _frames(30)
	_check(car.grounded and car.global_position.distance_to(spawn) < 0.1 and car.speed_kph < 0.5 and car._skid_marks.visible_instance_count == 0, "Restart restores the parked scooter and clears its trail")


func _lean(label: String) -> float:
	var car := game.car
	var bike := car.scooter
	var up := bike.shell.global_basis.y
	var bank := rad_to_deg(asin(up.dot(car.global_basis.x)))
	print("LEAN %s  steering=%.2f speed=%.2f km/h bank=%.2f deg" % [label, game.controls.steering, car.speed_kph, bank])
	_check(game.controls.steering == -1.0 and up.is_equal_approx(bike.rider.global_basis.y) and up.is_equal_approx(bike.box.global_basis.y),
		label + " uses identical steering with synchronized shell, rider and box angles")
	return bank


func _nearest_depth(item: Node3D, door: Node3D) -> float:
	var depth := INF
	var to_door := door.global_transform.affine_inverse()
	var parts := item.find_children("*", "MeshInstance3D", false, false)
	if parts.is_empty() and item.has_meta(&"local_aabb"):
		var bounds := (to_door * item.global_transform) * (item.get_meta(&"local_aabb") as AABB)
		return bounds.position.z
	for part: MeshInstance3D in parts:
		var bounds := (to_door * part.global_transform) * part.get_aabb()
		depth = minf(depth, bounds.position.z)
	return depth


func _handoff(touch: bool) -> void:
	var car := game.car
	var bike := car.scooter
	var hud := game.hud
	var pickup := game.duty as RacingGame.ScooterPickup
	await _park(pickup.bay)
	var action := hud._work_button
	var rider := bike.rider
	var seat := rider.transform
	var parked := car.global_transform
	var rack := bike.box.global_transform
	var view := int(not touch)
	if game.camera_mode != view:
		_key(KEY_C)
		await _frames(2)
	await process_frame
	_check(car.visible == (view == 1), "Original driving view is active")
	var original_camera := game.camera.global_transform
	if touch:
		await _capture("first-person")
	_check(action.is_visible_in_tree() and action.get_global_rect().end.y < hud._accelerator.global_position.y
		and action.get_global_rect().has_point(Vector2(hud._accelerator.global_position.x + hud.PEDAL_TEXTURE_SIZE.x * hud._accelerator.scale.x * 0.5, action.get_global_rect().get_center().y)),
		"One work button is centered above GO")
	_key(KEY_B)
	_check(not bike.handoff_active, "Horn does not collect meals")
	if not touch:
		_key(KEY_F)
	else:
		_tap(action)
	await _frames(5)
	if not _check(car.freeze and bike.handoff_active and car.visible and not action.is_visible_in_tree() and not car.is_ancestor_of(rider),
			("Touch" if touch else "F") + " parks the scooter, detaches the rider and shows an exterior view"):
		return
	var transfers: Array[Node3D] = []
	var on_transfer := func(_giver: Node3D, holder: Node3D) -> void: transfers.append(holder)
	bike.meal_contact.connect(on_transfer)
	_key(KEY_F)
	_key(KEY_C)
	var at_shop := false
	var carrying := false
	var opened := false
	var walking := false
	var stride := 0.0
	var stationary := true
	var full_frame := true
	var smooth := true
	var previous := rider.global_position
	var foot := rider.get_node("RightFoot") as Node3D
	var other_foot := rider.get_node("LeftFoot") as Node3D
	var glove := bike.meal_hand
	var lowest_step := INF
	var lowest_return := INF
	var max_rise := 0.0
	var glove_depth := INF
	var bag_depth := INF
	var helmet := rider.find_child("Helmet", true, false) as Node3D
	var subjects := [helmet, foot, other_foot, bike.model.get_node("FrontWheel"), bike.model.get_node("RearWheel"), bike.lid, pickup.door]
	for frame in 1050:
		await physics_frame
		if not bike.handoff_active:
			break
		stationary = stationary and car.global_transform.is_equal_approx(parked) and bike.box.global_transform.is_equal_approx(rack)
		full_frame = full_frame and _framed(subjects) and _in_view(pickup.door.global_position + Vector3.UP * 3.0)
		smooth = smooth and previous.distance_to(rider.global_position) < 0.12
		max_rise = maxf(max_rise, absf(previous.y - rider.global_position.y))
		previous = rider.global_position
		for boot: Node3D in [foot, other_foot]:
			for offset: float in [-0.07, 0.166]:
				var sole := boot.to_global(Vector3(0, 0, offset))
				if City.Roads.distance_to_roads(Vector2(sole.x, sole.z)).dist_asphalt >= 0.0:
					if at_shop:
						lowest_return = minf(lowest_return, sole.y)
					else:
						lowest_step = minf(lowest_step, sole.y)
		glove_depth = minf(glove_depth, _nearest_depth(glove, pickup.door))
		if bike.bag.visible:
			bag_depth = minf(bag_depth, _nearest_depth(bike.bag, pickup.door))
		var distance := rider.global_position.distance_to(parked.origin)
		if distance > 2.0:
			stride = maxf(stride, absf(foot.position.z - other_foot.position.z))
		if not walking and distance > 2.0:
			walking = true
			_check(absf(bike.kickstand.rotation.x) < 0.02 and game.find_children("Rider", "Node3D", true, false).size() == 1, "Kickstand down with one independent rider")
			if not touch:
				_key(KEY_P)
				var paused := rider.global_transform
				await _frames(6)
				_check(not game.running and rider.global_transform.is_equal_approx(paused), "Pause freezes the walking rider")
				_key(KEY_P)
				_check(car.freeze and game.running, "Resume keeps the scooter parked")
		if not at_shop and bike.bag.visible and bike.bag.get_parent() == glove and rider.global_position.distance_to(pickup.counter) < 0.2:
			at_shop = true
			_check(absf(foot.global_position.y - 0.09) < 0.001 and absf(other_foot.global_position.y - 0.09) < 0.001, "Both feet plant on the 9 cm sidewalk at the door")
			_check(bike.bag.global_position.y > 1.0 and bike.bag.global_position.distance_to(glove.global_position) < 0.03, "A raised hand takes the bag at the door")
			if not touch:
				await _capture("door")
		if at_shop and not carrying and distance < 5.0 and bike.bag.visible:
			carrying = true
			_check(bike.bag.global_position.distance_to(glove.global_position) < 0.03, "The rider carries the meal bag back by its handle")
			await _capture("touch" if touch else "carry")
		if not opened and bike.lid.rotation.x > 1.35:
			opened = true
			_check(bike.bag.visible and distance < 1.7, "The rider opens the lid beside the parked box")
			if touch:
				Input.action_press("accelerate")
			else:
				await _capture("lid")
	bike.meal_contact.disconnect(on_transfer)
	await _frames(4)
	print("Pickup mesh depths (m) glove=%.4f bag=%.4f, sidewalk feet out=%.4f back=%.4f, maximum vertical step=%.4f" % [glove_depth, bag_depth, lowest_step, lowest_return, max_rise])
	_check(glove_depth > 0.19 and bag_depth > 0.19, "The entire glove and bag clear the storefront panel")
	_check(absf(lowest_step - 0.09) < 0.001 and absf(lowest_return - 0.09) < 0.001 and max_rise < 0.03, "Both walks clear the sidewalk with a smooth step at the curb")
	_check(at_shop and carrying and opened and smooth and stride > 0.35 and transfers == [glove, bike.box], "One uninterrupted pickup and stow despite repeated F")
	_check(stationary and full_frame, "Side-rear view keeps the full rider, parked scooter, fixed box and doorway together")
	_check(not bike.handoff_active and not car.freeze and not bike.bag.visible and bike.bag.get_parent() == bike.box and is_zero_approx(bike.lid.rotation.x)
		and bike.kickstand.rotation.x < -1.5, "Lid shuts and kickstand folds on remount")
	_check(car.is_ancestor_of(rider) and rider.transform.is_equal_approx(seat) and _gripping()
		and game.find_children("Rider", "Node3D", true, false).size() == 1, "The same rider returns to the seat and grips")
	_check(game.camera_mode == view and car.visible == (view == 1), "Original view restored after the handoff")
	if touch:
		await _frames(18)
		_check(game.camera.global_transform.is_equal_approx(original_camera) and car.speed_kph < 0.1, "First person returns to the same eye point and held GO cannot move the scooter")
		await _capture("restored")
		Driver.release()
		await _frames(3)
		Input.action_press("accelerate")
		await _frames(36)
		Driver.release()
		_check(car.speed_kph > 5.0 and game.distance_driven > 0.5 and _gripping(), "Riding resumes after releasing and pressing GO")
		_key(KEY_R)
		await _frames(25)


func _restart_and_traffic() -> void:
	var hud := game.hud
	await _park(game.duty.bay)
	_key(KEY_F)
	await _frames(90)
	_check(game.car.scooter.handoff_active, "The rider is away from the scooter before restart")
	_key(KEY_R)
	await _frames(25)
	_check(game.car.is_ancestor_of(game.car.scooter.rider) and game.find_children("Rider", "Node3D", true, false).size() == 1
		and not game.car.freeze and not game.car.scooter.handoff_active, "Restart interrupts a walk without leaving a second rider")
	for tier in 3:
		_key(KEY_P)
		hud.preferences_requested.emit()
		if tier == 0:
			_check(hud._traffic_choices[1].button_pressed, "Unset delivery preferences display Medium")
		_tap(hud._traffic_choices[tier])
		_tap(hud._preference_apply)
		_tap(hud._pause_garage)
		_tap(hud._metro_duty_button)
		await _frames(18)
		_check(game.running and game.track.actors.equivalent_count == [77, 116, 154][tier], "Applied traffic tier %d overrides the delivery default" % tier)


func _check_exclusions() -> void:
	var hud := game.hud
	_key(KEY_P)
	_tap(hud._pause_garage)
	_tap(hud._fly_button)
	_check(hud._overlay_kind == "flight_select" and game.car.vehicle_index == 0 and hud._vehicle_flight_button.text == AppLocale.t("RALLY PICKUP"),
		"Fly opens on the pickup after scooter duty")
	for step in 34:
		_key(KEY_LEFT)
		_check(game.car.vehicle_index == 33 - step and hud._vehicle_flight_button.is_visible_in_tree(), "Flight cycles through standard slot %d" % (33 - step))
		await process_frame
	_tap(hud._vehicle_flight_button)
	await _frames(2)
	_check(game.flight != null and game.flight.vehicle == game.car and game.car.vehicle_index == 0, "The selected flight vehicle spawns without the scooter")
	hud.pause_requested.emit()
	hud.flight_garage_requested.emit()
	for map: String in MAPS:
		_tap(hud._vehicle, 0.08)
		_tap(hud._metro_duty_button)
		await _frames(3)
		_key(KEY_P)
		_tap(hud._pause_maps)
		_tap(hud._pages.free_drive_select.get_node(map))
		await _frames(15)
		_check(game.running and game.track.name == StringName(map) and game.car.is_scooter and game.duty == null,
			"Pause map change to %s keeps the scooter in Free Drive" % map)
		_key(KEY_P)
		_tap(hud._pause_garage)
		_tap(hud._vehicle)
	_tap(hud._vehicle, 0.08)
	_tap(hud._vr_button)
	game.vr_ble_host.set_connected(true)
	var command := Protocol.HostCommand.new()
	command.opcode = Protocol.CommandCode.SET_SUBJECT
	command.parameter = Protocol.CAR_SUBJECT
	game.vr_ble_host.receive_command(Protocol.encode_command(command))
	_check(game.car.is_scooter and game._vr_state.vehicle == 20 and hud._vr_vehicle.text == AppLocale.t("Baggage Tug"),
		"VR selection preserves the Garage scooter and opens on the baggage tug")
	command.opcode = Protocol.CommandCode.CYCLE_CHOICE
	command.parameter = 1
	var count := VrSmoke.WIRE_VEHICLES.size()
	for step in count:
		command.sequence += 1
		game.vr_ble_host.receive_command(Protocol.encode_command(command))
		var slot := (21 + step) % count
		_check(game._vr_state.vehicle == slot and RacingGame.VEHICLE_IDS[slot] == VrSmoke.WIRE_VEHICLES[slot],
			"VR cycles wire roster slot %d" % slot)
	_key(KEY_ESCAPE)
	_key(KEY_F1)
	await _frames(3)
	_check(game.formula != null and game.car.vehicle_index == 0 and game.find_children("InsulatedBox", "Node3D", true, false).is_empty(), "The circuit menu leaves the scooter behind")
	_key(KEY_ESCAPE)
	await _frames(3)
	_tap(hud._vehicle, 0.08)
	_tap(hud._metro_duty_button)
	await _frames(20)
	_check(not hud._work_button.is_visible_in_tree(), "The delivery key stays hidden until parked at the shop")
	await _park(game.duty.bay)
	_check(game.running and game.track is City and game.car.is_scooter and game.car.grounded and hud._work_button.is_visible_in_tree(), "Returning to Metro Duty restores the scooter and work key")


func _in_view(point: Vector3) -> bool:
	return not game.camera.is_position_behind(point) and root.get_visible_rect().grow(-12).has_point(game.camera.unproject_position(point))


func _framed(parts: Array) -> bool:
	for part: Node3D in parts:
		if not part.is_visible_in_tree() or not _in_view(part.global_position):
			return false
	return true


func _capture(label: String) -> void:
	if not desktop:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(OUTPUT + label + ".png") == OK, "Saved rendered view " + label)
	if label in ["first-person", "restored"]:
		return
	var pink := 0
	var white := 0
	var tail := AABB(Vector3(-0.25, 0.42, -1.13), Vector3(0.5, 0.25, 0.36))
	var shell := game.car.scooter.shell
	var bounds := Rect2(game.camera.unproject_position(shell.to_global(tail.position)), Vector2.ZERO)
	for corner in 8:
		bounds = bounds.expand(game.camera.unproject_position(shell.to_global(tail.get_endpoint(corner))))
	var region := Rect2i(bounds).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.55 and color.g < color.r * 0.55 and color.b > color.g * 1.5:
				pink += 1
			if color.r > 0.72 and color.g > 0.72 and color.b > 0.72:
				white += 1
	_check(pink > 35 and white > 35, "%s rear fairing shows both paint colors (%d pink, %d white pixels)" % [label, pink, white])
	if label == "slow":
		low_frame = image
	elif label == "fast":
		var pair := Image.create_empty(image.get_width() * 2, image.get_height(), false, image.get_format())
		var rect := Rect2i(Vector2i.ZERO, image.get_size())
		pair.blit_rect(low_frame, rect, Vector2i.ZERO)
		pair.blit_rect(image, rect, Vector2i(image.get_width(), 0))
		_check(pair.save_png(OUTPUT + "lean.png") == OK, "Saved low and high speed turns side by side")

extends SceneTree

const Flight = preload("res://scripts/airplane_flight.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const Driver = preload("res://tools/road_input.gd")
const BirdVisual = preload("res://assets/birds/bird_visual.gd")
const AIRCRAFT := "airfield_plane"
const PICKUP := "rally_pickup_v1"
const EXCAVATOR := "excavator"
const FORKLIFT := "forklift"
const RUNWAY_HEADING := -PI * 0.5
const WEST_THRESHOLD := Vector3(Layout.RUNWAY.position.x, 12.0, Layout.RUNWAY.position.y + Layout.RUNWAY.size.y * 0.5)
const MEADOW_THRESHOLD := Vector3(-210.0, 12.0, -245.0)
const GO_FINGER := 3
const ACTION_FINGER := 7

var game: RacingGame
var flight: Flight
var checks := 0
var failures := 0
var scenario := ""
var fleet_vehicle := ""
var impact_speeds: Array[float] = []
var last_impact_phase := Flight.Phase.AIRBORNE


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var selection := "all"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			selection = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--vehicle="):
			fleet_vehicle = arg.trim_prefix("--vehicle=")
	var cases := {"landing": _landing, "rejections": _rejections, "contacts": _contacts, "rolling": _rolling, "boost": _boost, "fleet": _fleet, "birds": _birds, "scooter": _scooter}
	if not _check(selection == "all" or cases.has(selection), "requested scenario exists"):
		quit(1)
		return
	if not _check(fleet_vehicle.is_empty() or selection == "fleet" and fleet_vehicle in RacingGame.STANDARD_VEHICLE_IDS, "vehicle filter names a flight vehicle in the fleet scenario"):
		quit(1)
		return
	var storage := DirAccess.create_temp("flight-cycle-smoke")
	if not _check(storage != null, "temporary record directory exists"):
		quit(1)
		return
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(2)
	for name: String in cases:
		if selection != "all" and selection != name:
			continue
		scenario = name
		var before := failures
		var complete: Variant = await cases[name].call()
		_check(complete == true, "completed the scenario")
		await _garage()
		print("RESULT %s %s" % [scenario, "PASS" if failures == before else "FAIL"])
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("Flight cycle: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _garage() -> void:
	Driver.release()
	Input.action_release("reverse")
	_key_f(false)
	if game.flight != null:
		var vehicle := game.flight.vehicle
		if vehicle != null and vehicle.impact_sound.is_connected(_record_impact):
			vehicle.impact_sound.disconnect(_record_impact)
		if not game.flight.paused:
			game.hud.pause_requested.emit()
		game.hud.flight_garage_requested.emit()
		flight = null
		await _frames(2)


func _select_in_garage(selected: int) -> void:
	var steps := posmod(selected - game.vehicle_index, RacingGame.VEHICLE_IDS.size())
	if steps > RacingGame.VEHICLE_IDS.size() / 2:
		for index in RacingGame.VEHICLE_IDS.size() - steps:
			game.hud.vehicle_previous_requested.emit()
	else:
		for index in steps:
			game.hud.vehicle_requested.emit()


func _launch(vehicle: String, custom_finish := false) -> bool:
	await _garage()
	var selected := RacingGame.VEHICLE_IDS.find(vehicle)
	_select_in_garage(selected)
	if custom_finish:
		game.hud.paint_requested.emit()
		game.hud.exterior_requested.emit()
	if not await _choose_flight("VehicleFlight"):
		return false
	if not _check(flight.vehicle == game.car and game.car.vehicle_index == selected, "Garage launches " + vehicle):
		return false
	impact_speeds.clear()
	flight.vehicle.impact_sound.connect(_record_impact)
	return true


func _choose_flight(choice: String) -> bool:
	await process_frame
	if not _check(game.hud._fly_button.is_visible_in_tree(), "Garage offers Fly"):
		return false
	game.hud._fly_button.pressed.emit()
	return await _launch_choice(choice)


func _launch_choice(choice: String) -> bool:
	var button := game.hud.find_child(choice, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Fly offers " + choice):
		return false
	button.pressed.emit()
	flight = game.flight
	await _frames(2)
	return _check(flight != null and flight.camera.is_current(), "Fly opens the Port Alder flight camera")


func _place_airborne(position: Vector3, heading: float, pitch := 0.0, bank := 0.0) -> void:
	flight._heading = heading
	flight._pitch = pitch
	flight._bank = bank
	flight.plane.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, heading, bank)), position)
	flight.plane.reset_physics_interpolation()


func _land(position: Vector3, heading: float, touchdown_contact := false) -> bool:
	Driver.release()
	_place_airborne(position, heading)
	return await _descend(heading, touchdown_contact)


func _descend(heading: float, touchdown_contact := false) -> bool:
	var start := flight.plane.global_position
	if flight.phase == Flight.Phase.AIRBORNE and not await _begin_approach():
		return false
	var previous := flight.plane.global_position
	var camera := flight.camera.global_position
	var approach_speed := flight.airspeed
	var landing_readout := false
	var earlier_impacts := impact_speeds.size()
	var impact_frame := -1
	for frame in 480:
		await physics_frame
		if flight.crashed:
			break
		if impact_frame < 0 and impact_speeds.size() > earlier_impacts:
			impact_frame = frame
		var phase := flight.phase
		if phase == Flight.Phase.LANDING:
			landing_readout = landing_readout or game.hud._flight_status.text == "LANDING"
		if phase == Flight.Phase.DRIVING:
			var motion := flight.vehicle.global_position.distance_to(previous)
			var camera_step := flight.camera.global_position.distance_to(camera)
			var forward := -flight.vehicle.global_basis.z
			_check(landing_readout, "approach shows LANDING before touching down")
			var nominal_step := approach_speed / Engine.physics_ticks_per_second
			_check(motion < nominal_step * 1.45 + 0.05 and camera_step < 3.0 and forward.dot(-Basis(Vector3.UP, heading).z) > 0.98, "touchdown preserves position, camera and heading")
			if touchdown_contact:
				var separation := frame - impact_frame
				_check(impact_frame >= 0 and separation <= 1 and last_impact_phase == Flight.Phase.LANDING and flight.vehicle.damage > 0.0, "hangar wing contact resolves before handoff (separation %d ticks, damage %.3f)" % [separation, flight.vehicle.damage])
				print("TOUCHDOWN CONTACT gap=%d ticks resolved_phase=%s damage=%.3f" % [separation, Flight.Phase.keys()[last_impact_phase], flight.vehicle.damage])
			await _frames(8)
			var road_speed := _forward_speed()
			_check(road_speed > 0.5 and road_speed > approach_speed * 0.75 and flight.vehicle.grounded and not flight.vehicle.flight_terrain_support.is_zero_approx(), "road wheels carry the approach momentum on land")
			var readout := game.hud._flight_readout.text
			_check(readout.ends_with(" KM/H") and absf(readout.to_int() - flight.vehicle.speed_kph) <= 1.0 and game.hud._accelerator.is_visible_in_tree() and game.hud._brake.is_visible_in_tree(), "driving shows ground speed and road pedals")
			print("TOUCHDOWN %s at %s approach=%.2f m/s ground=%.2f m/s step=%.2f m camera=%.2f m damage=%.3f" % [RacingGame.VEHICLE_IDS[game.vehicle_index], flight.vehicle.global_position, approach_speed, road_speed, motion, camera_step, flight.vehicle.damage])
			return true
		previous = flight.plane.global_position
		camera = flight.camera.global_position
		approach_speed = flight.airspeed
	return _check(false, "shallow approach failed to touch down at %s (pose %s, phase %s, crashed %s)" % [start, flight.plane.global_position, Flight.Phase.keys()[flight.phase], flight.crashed])


func _landing() -> bool:
	if not await _launch(AIRCRAFT, true):
		return false
	var model := flight.vehicle.model
	var paint := flight.vehicle._paint_color
	var kit := flight.vehicle._exterior
	var engine := game.audio._engine
	if not await _land(WEST_THRESHOLD, RUNWAY_HEADING):
		return false
	_check(flight.vehicle.model == model and flight.vehicle._paint_color == paint and kit.is_visible_in_tree() and flight.vehicle.damage == 0.0, "clean touchdown preserves the model, chosen paint and fitted exterior")
	_check(game.audio._engine == engine and engine.playing and engine.volume_db > -45.0, "engine audio continues through touchdown")
	var pause_pose := flight.vehicle.global_transform
	var pause_speed := _forward_speed()
	game.hud.pause_requested.emit()
	await _frames(25)
	_check(flight.paused and flight.phase == Flight.Phase.DRIVING and flight.vehicle.global_transform.is_equal_approx(pause_pose), "ground pause holds the moving vehicle and phase")
	game.hud.pause_requested.emit()
	await _frames(3)
	_check(_forward_speed() > pause_speed * 0.95, "resuming on the road preserves speed")
	if not await _stop():
		return false
	var halted := flight.vehicle.global_position
	Input.action_press("reverse")
	await _frames(75)
	_check(flight.vehicle.reverse_gear and _forward_speed() < -1.0 and flight.vehicle.global_position.x < halted.x - 1.0, "road controls reverse on the runway")
	Input.action_release("reverse")
	if not await _stop():
		return false
	for point: Vector2 in [Vector2(-14, -339), Vector2(-4, -339), Vector2(0, -329), Vector2(0, -312), Vector2(0, -287), Vector2(0, -265), Vector2(0, -237)]:
		if not await _drive(point, 7.0):
			return false
	if not await _stop():
		return false
	_check(game.flight == flight and flight.vehicle.model == model and flight.vehicle.damage == 0.0 and Layout.district(_road_point()) == "Market Square", "Airplane taxis from the runway into town in the same Fly session")
	var arrival_heading := -flight.vehicle.global_basis.z
	for point: Vector2 in [Vector2(0, -225), Vector2(-12, -216), Vector2(-23, -225), Vector2(-22, -242)]:
		if not await _drive(point, 4.5):
			return false
	_check((-flight.vehicle.global_basis.z).dot(arrival_heading) < -0.9, "Airplane turns around and drives out under road controls")
	game.hud.pause_requested.emit()
	game.hud.restart_requested.emit()
	await _frames(3)
	return _check(not flight.paused and not flight.crashed and flight.phase == Flight.Phase.AIRBORNE and flight.plane.global_position.distance_to(Flight.AIR_START) < 3.0 and flight.vehicle.model == model and flight.vehicle._paint_color == paint and kit.is_visible_in_tree(), "Restart returns the same Airplane and finish to the airborne start")


func _rejections() -> bool:
	if not await _launch(AIRCRAFT):
		return false
	if not await _manual_landing_controls():
		return false
	await _very_low_landing()
	game.hud.restart_requested.emit()
	_place_airborne(Vector3(-210.0, 1.45, -339.0), RUNWAY_HEADING, deg_to_rad(-12.0))
	Input.action_press("brake", 0.35)
	if not await _expect_crash("low rapid descent", 45, true):
		return false
	game.hud.restart_requested.emit()
	_place_airborne(WEST_THRESHOLD, RUNWAY_HEADING)
	if not await _begin_approach():
		return false
	var approach_pose := flight.plane.global_transform
	game.hud.pause_requested.emit()
	await _frames(30)
	_check(flight.paused and flight.phase == Flight.Phase.LANDING and flight.plane.global_transform.is_equal_approx(approach_pose), "pause freezes the landing pose")
	game.hud.pause_requested.emit()
	Input.action_press("accelerate")
	await _frames(70)
	Input.action_release("accelerate")
	var altitude_gain := flight.plane.global_position.y - approach_pose.origin.y
	_check(not flight.crashed and flight.phase == Flight.Phase.AIRBORNE and altitude_gain > 2.0, "pulling up exits landing and climbs (gain %.2f m)" % altitude_gain)
	game.hud.restart_requested.emit()
	_place_airborne(WEST_THRESHOLD, RUNWAY_HEADING)
	if not await _begin_approach():
		return false
	Input.action_press("brake")
	await _frames(22)
	Input.action_release("brake")
	_check(not flight.crashed and flight.phase == Flight.Phase.AIRBORNE, "renewed hard dive cancels the assist before ground contact")
	game.hud.restart_requested.emit()
	_place_airborne(Vector3(-208.0, 4.0, -337.0), 0.0)
	if not await _begin_approach():
		return false
	for frame in 150:
		await physics_frame
		if flight.crashed or flight.phase != Flight.Phase.LANDING:
			break
	_check(not flight.crashed and flight.phase == Flight.Phase.AIRBORNE and flight.plane.global_position.z < -370.0 and flight.altitude() > 1.0, "landing assist releases as projected ground ahead crosses the coast")
	game.hud.restart_requested.emit()
	_place_airborne(Vector3(-210.0, 11.0, -339.0), RUNWAY_HEADING, deg_to_rad(-32.0))
	Input.action_press("brake")
	var rejected := await _expect_crash("steep runway impact", 100, true)
	Input.action_release("brake")
	if not rejected:
		return false
	game.hud.restart_requested.emit()
	_place_airborne(Vector3(-210.0, 10.0, -480.0), RUNWAY_HEADING, deg_to_rad(-26.0))
	Input.action_press("brake", 0.8)
	rejected = await _expect_crash("open-water impact", 120, true)
	Input.action_release("brake")
	if not rejected:
		return false
	_place_airborne(Vector3(-212.0, 3.0, -341.0), RUNWAY_HEADING, deg_to_rad(-8.0), deg_to_rad(35.0))
	Input.action_press("steer_left", 0.85)
	Input.action_press("brake", 0.25)
	if not await _expect_crash("wing-first runway impact", 70, true):
		return false
	_place_airborne(Vector3(-93.0, 4.5, 315.0), PI)
	if not await _expect_crash("coast ridge impact", 95):
		return false
	var trunk := flight.find_child("OrchardTree00", true, false) as StaticBody3D
	if not _check(trunk != null, "orchard tree trunk has physical collision"):
		return false
	_place_airborne(trunk.global_position + Vector3(-25.0, 2.0, 0.0), RUNWAY_HEADING)
	if not await _expect_crash("orchard tree strike", 75):
		return false
	var hangar := _hangar()
	if hangar == null:
		return false
	_place_airborne(hangar.global_position + Vector3(-8.0, 12.3, 0.0), RUNWAY_HEADING, deg_to_rad(-10.0))
	Input.action_press("brake", 0.3)
	var offered_roof := false
	for frame in 28:
		await physics_frame
		if flight.crashed or flight.plane.global_position.x > hangar.global_position.x + 7.0:
			break
		offered_roof = offered_roof or flight.can_land() or game.hud._flight_action.is_visible_in_tree()
		if frame == 2:
			_tap_f()
	Input.action_release("brake")
	_check(not offered_roof and flight.phase == Flight.Phase.AIRBORNE, "descending onto the hangar roof hides landing and refuses F")
	game.hud.restart_requested.emit()
	var runway_edge := Vector3(WEST_THRESHOLD.x, WEST_THRESHOLD.y, Layout.RUNWAY.position.y + 1.0)
	if not await _land(runway_edge, RUNWAY_HEADING):
		return false
	await _frames(40)
	return _check(flight.phase == Flight.Phase.DRIVING and flight.vehicle.grounded and flight.vehicle.damage == 0.0, "landing at the runway edge stays in driving with continuous support")


func _begin_approach() -> bool:
	Input.action_press("brake", 0.25)
	await _frames(4)
	for frame in 120:
		if flight.can_land() or flight.phase != Flight.Phase.AIRBORNE or flight.crashed:
			break
		await physics_frame
	var available := flight.can_land() and flight.phase == Flight.Phase.AIRBORNE
	if available:
		_tap_f()
	Input.action_release("brake")
	return _check(available and flight.phase == Flight.Phase.LANDING and not flight.crashed, "F starts an eligible controlled landing (pose %s)" % flight.plane.global_position)


func _very_low_landing() -> void:
	game.hud.restart_requested.emit()
	_place_airborne(Vector3(-216.0, 1.0, -339.0), RUNWAY_HEADING)
	await _frames(5)
	if not _check(flight.can_land() and flight.phase == Flight.Phase.AIRBORNE and is_equal_approx(flight.airspeed, Flight.AIRSPEED), "level cruise close to the runway offers landing"):
		return
	_tap_f()
	var clearance := INF
	for frame in 30:
		await physics_frame
		if flight.crashed:
			break
		for point in flight.vehicle.flight_support_points:
			clearance = minf(clearance, flight.altitude() + (flight.plane.global_basis * point).y)
	var speed := flight.airspeed
	var landing_speed := flight.vehicle.flight_profile.landing_speed
	if not _check(flight.phase == Flight.Phase.LANDING and not flight.crashed and clearance > 0.0 and speed > landing_speed + 3.0 and speed < Flight.AIRSPEED - 2.0, "low landing preserves gear clearance while slowing (clearance %.2f m, speed %.2f m/s)" % [clearance, speed]):
		return
	print("LOW LANDING speed=%.2f m/s minimum_gear_clearance=%.2f m before touchdown" % [speed, clearance])
	await _descend(RUNWAY_HEADING)


func _manual_landing_controls() -> bool:
	var button := game.hud._flight_action
	_tap_f()
	await _frames(3)
	_check(flight.phase == Flight.Phase.AIRBORNE and not flight.can_land() and not button.is_visible_in_tree(), "high flight hides and refuses landing")
	_place_airborne(Vector3(-210.0, 3.0, -480.0), RUNWAY_HEADING)
	await _frames(5)
	_key_f(true)
	await _frames(3)
	_check(flight.phase == Flight.Phase.AIRBORNE and not flight.can_land() and not button.is_visible_in_tree(), "low flight over water hides and refuses landing")
	_place_airborne(Vector3(-210.0, 3.0, -339.0), RUNWAY_HEADING)
	await _frames(80)
	_key_f(true, true)
	await _frames(3)
	_key_f(false)
	var eligible := flight.can_land() and button.is_visible_in_tree() and not button.disabled and button.text.begins_with("LANDING")
	if not _check(eligible and not flight.crashed and flight.plane.global_position.x > -170.0 and absf(flight.plane.global_position.y - 3.0) < 0.4 and flight.phase == Flight.Phase.AIRBORNE and not game.hud._flight_status.is_visible_in_tree(), "the low level flyby offers landing without descending, even while F repeats"):
		return false
	var gas := game.hud._accelerator
	var go_center := gas.get_global_transform_with_canvas() * (gas.texture_normal.get_size() * 0.5)
	_check(absf(_action_point().y - go_center.y) < 2.0, "LANDING occupies the airborne pedal position near GO")
	var stale_point := _action_point()
	_touch(ACTION_FINGER, stale_point, true)
	Input.action_press("accelerate")
	await _frames(20)
	_tap_f()
	await _frames(3)
	_check(flight.phase == Flight.Phase.AIRBORNE and not flight.can_land() and not button.is_visible_in_tree(), "climbing hides landing and rejects a fresh F")
	Input.action_release("accelerate")
	for frame in 120:
		await physics_frame
		if flight.can_land() or flight.crashed:
			break
	await _frames(2)
	if not _check(flight.can_land() and button.is_visible_in_tree() and flight.phase == Flight.Phase.AIRBORNE, "landing reappears when the plane levels out"):
		return false
	_touch(ACTION_FINGER, stale_point, false)
	await _frames(2)
	_check(flight.phase == Flight.Phase.AIRBORNE, "stale touch release cannot request landing")
	var point := _action_point()
	_touch(ACTION_FINGER, point, true)
	_touch(ACTION_FINGER, point, false)
	await _frames(3)
	if not _check(flight.phase == Flight.Phase.LANDING and game.hud._flight_status.text == "LANDING" and not button.is_visible_in_tree(), "a fresh landing touch starts descent and shows the landing status"):
		return false
	return await _descend(RUNWAY_HEADING)


func _expect_crash(context: String, limit: int, check_landing_offer := false) -> bool:
	var model := flight.vehicle.model
	var position := flight.plane.global_position
	var assisted := false
	var offered := false
	for frame in limit:
		await physics_frame
		assisted = assisted or flight.phase == Flight.Phase.LANDING
		offered = offered or flight.can_land()
		if flight.crashed:
			break
	if not _check(not assisted and flight.crashed and flight.plane.global_position.distance_to(position) > 1.0, "%s explodes without entering landing (pose %s, crashed %s, assisted %s)" % [context, flight.plane.global_position, flight.crashed, assisted]):
		return false
	if check_landing_offer:
		_check(not offered, context + " does not offer landing")
	print("CRASH %s at %s" % [context, flight.plane.global_position])
	Driver.release()
	await _frames(78)
	return _check(not flight.crashed and flight.phase == Flight.Phase.AIRBORNE and flight.plane.global_position.distance_to(Flight.AIR_START) < 8.0 and flight.vehicle.model == model and flight.vehicle.damage == 0.0, context + " respawns the same model aloft with repairs")


func _hangar() -> StaticBody3D:
	var hangar := flight.find_child("AlderHangar", true, false) as StaticBody3D
	_check(hangar != null, "Port Alder hangar has physical collision")
	return hangar


func _record_impact(speed: float, _cue: StringName) -> void:
	impact_speeds.append(speed)
	last_impact_phase = flight.phase


func _graze(hangar: StaticBody3D, angle: float) -> bool:
	var heading := RUNWAY_HEADING - angle
	var forward := -Basis(Vector3.UP, heading).z
	var center := hangar.global_position + Vector3(0.0, 3.7, -15.98)
	_place_airborne(center - forward * 42.0, heading)
	impact_speeds.clear()
	var incoming_speed := 0.0
	for frame in 150:
		incoming_speed = flight.airspeed
		await physics_frame
		if flight.crashed or not impact_speeds.is_empty():
			break
	if not _check(not flight.crashed and impact_speeds.size() == 1 and absf(flight.plane.global_position.x - hangar.global_position.x) < 10.0, "wing grazes the north wall of Alder Hangar at %.1f degrees" % rad_to_deg(angle)):
		return false
	var damage := flight.vehicle.damage
	var measured := impact_speeds[0]
	var speed_after_impact := flight.airspeed
	await _frames(60)
	_check(not flight.crashed and impact_speeds.size() == 1 and is_equal_approx(flight.vehicle.damage, damage), "sustained wall contact resolves once")
	print("GRAZE angle=%.1f closing=%.2f m/s speed=%.2f→%.2f m/s damage=%.3f" % [rad_to_deg(angle), measured, incoming_speed, speed_after_impact, damage])
	return _check(measured < incoming_speed * 0.45 and absf(measured - incoming_speed * sin(angle)) < 0.25, "graze reports the normal closing speed")


func _contacts() -> bool:
	if not await _launch(AIRCRAFT):
		return false
	var hangar := _hangar()
	if hangar == null:
		return false
	if not await _graze(hangar, 0.09):
		return false
	_check(flight.vehicle.damage == 0.0, "light hangar contact emits a cue without damage")
	game.hud.restart_requested.emit()
	if not await _graze(hangar, 0.30):
		return false
	var damage := flight.vehicle.damage
	var model := flight.vehicle.model
	var paint := flight.vehicle._paint_color
	_check(damage > 0.05 and damage < 1.0, "stronger graze produces survivable vehicle damage")
	if not await _descend(flight._heading) or not await _stop():
		return false
	_check(is_equal_approx(flight.vehicle.damage, damage) and flight.vehicle.model == model and game.hud._flight_damage.is_visible_in_tree(), "damage and model carry from flight into the road HUD")
	var damaged_speed := await _acceleration_sample()
	if not await _until_takeoff_ready(true) or not await _lift_off("damaged Airplane", false):
		return false
	_check(is_equal_approx(flight.vehicle.damage, damage) and flight.vehicle.model == model and flight.vehicle._paint_color == paint, "takeoff retains damage, model and paint")
	game.hud.restart_requested.emit()
	_check(flight.vehicle.damage == 0.0 and flight.vehicle.model == model and flight.vehicle._paint_color == paint, "Restart clears damage on the same painted model")
	if not await _land(WEST_THRESHOLD, RUNWAY_HEADING) or not await _stop():
		return false
	var fresh_speed := await _acceleration_sample()
	print("ACCELERATION damaged=%.2f m/s repaired=%.2f m/s after 55 ticks" % [damaged_speed, fresh_speed])
	_check(damaged_speed < fresh_speed * 0.96, "equal throttle yields %.2f m/s damaged versus %.2f m/s repaired" % [damaged_speed, fresh_speed])
	game.hud.restart_requested.emit()
	_place_airborne(hangar.global_position + Vector3(-45.0, 4.0, 0.0), RUNWAY_HEADING)
	if not await _expect_crash("direct hangar impact", 110):
		return false
	if not await _land(Vector3(-46.0, 12.0, -349.78), RUNWAY_HEADING - 0.30, true):
		return false
	game.hud.restart_requested.emit()
	var approach := Vector3(-215.0, 12.0, hangar.global_position.z)
	if not await _land(approach, RUNWAY_HEADING) or not await _drive(Vector2(53.0, approach.z), 7.0) or not await _stop():
		return false
	var first_hit := await _drive_into_hangar()
	_check(first_hit > 0.0 and first_hit < 1.0 and last_impact_phase == Flight.Phase.DRIVING, "actual road contact visibly damages the Airplane")
	await _frames(45)
	_check(is_equal_approx(flight.vehicle.damage, first_hit), "road damage stays constant through sustained contact")
	var from_wall := _road_point()
	Input.action_press("reverse")
	await _frames(170)
	Input.action_release("reverse")
	if not _check(_road_point().x < from_wall.x - 6.0, "reverse separates the damaged vehicle from the hangar") or not await _stop():
		return false
	var second_hit := await _drive_into_hangar()
	print("ROAD IMPACT damage=%.3f→%.3f" % [first_hit, second_hit])
	return _check(second_hit > first_hit + 0.05, "a separate road impact adds to prior damage")


func _drive_into_hangar() -> float:
	impact_speeds.clear()
	Input.action_press("accelerate_max")
	for frame in 150:
		await physics_frame
		if flight.crashed or not impact_speeds.is_empty():
			break
	Input.action_release("accelerate_max")
	return flight.vehicle.damage


func _acceleration_sample() -> float:
	Input.action_press("accelerate_max")
	await _frames(55)
	Input.action_release("accelerate_max")
	return _forward_speed()


func _rolling() -> bool:
	if not await _launch(AIRCRAFT) or not await _land(WEST_THRESHOLD, RUNWAY_HEADING) or not await _stop():
		return false
	_check(not flight.vehicle.flight_profile.boost, "Airplane uses rolling takeoff")
	Input.action_press("reverse")
	await _frames(70)
	_tap_f()
	await _frames(3)
	_check(_forward_speed() < -1.0 and not flight.can_takeoff() and flight.phase == Flight.Phase.DRIVING, "reverse rejects the takeoff key")
	Input.action_release("reverse")
	if not await _stop():
		return false
	_key_f(true)
	await _frames(3)
	_check(game.hud._flight_action.disabled and flight.phase == Flight.Phase.DRIVING, "early takeoff is disabled at rest")
	if not await _until_takeoff_ready(true):
		return false
	_key_f(true, true)
	await _frames(12)
	_check(flight.phase == Flight.Phase.DRIVING and flight.can_takeoff() and not game.hud._flight_action.disabled, "a held early key and key repeat leave a ready vehicle driving")
	_key_f(false)
	Input.action_press("brake")
	_tap_f()
	_check(flight.phase == Flight.Phase.DRIVING and not flight.can_takeoff(), "a ready vehicle cannot start takeoff with brake held")
	Input.action_release("brake")
	if not await _abort_takeoff("rolling"):
		return false
	if not await _until_takeoff_ready(true):
		return false
	Input.action_press("accelerate")
	if not await _lift_off("Airplane", false):
		return false
	Input.action_release("accelerate_max")
	await _frames(30)
	var muted_pitch := -flight.plane.global_basis.z.y
	Input.action_release("accelerate")
	await _frames(2)
	Input.action_press("accelerate")
	Input.action_press("steer_left", 0.45)
	var before := flight.plane.global_transform
	await _frames(24)
	Driver.release()
	var fresh_pitch := -flight.plane.global_basis.z.y
	_check(fresh_pitch > muted_pitch + 0.12 and flight.plane.global_position.y > before.origin.y + 1.0 and flight.plane.global_basis.x.distance_to(before.basis.x) > 0.05, "held road W does not pitch up until released and pressed again, and airborne steering returns")
	if not await _launch(PICKUP) or not await _land(MEADOW_THRESHOLD, RUNWAY_HEADING):
		return false
	for point: Vector2 in [Vector2(-60, -245), Vector2(-39, -265), Vector2(-15, -265)]:
		if not await _drive(point, 7.0):
			return false
	if not await _stop():
		return false
	_check(not Layout.RUNWAY.has_point(_road_point()) and absf(_road_point().y + 265.0) < 3.0, "Rally Pickup drives from the meadow onto the airfield access road")
	Input.action_press("reverse")
	await _frames(65)
	_check(_forward_speed() < -1.0, "Rally Pickup reverses after the road stop")
	Input.action_release("reverse")
	if not await _stop() or not await _until_takeoff_ready(true) or not await _lift_off("Rally Pickup", false):
		return false
	return await _launch(AIRCRAFT) and await _takeoff_into_hangar(23.4, false)


func _boost() -> bool:
	for vehicle: String in [EXCAVATOR, FORKLIFT]:
		if not await _launch(vehicle) or not await _land(WEST_THRESHOLD, RUNWAY_HEADING) or not await _stop():
			return false
		_check(flight.vehicle.flight_profile.boost, vehicle + " uses boost takeoff")
		if vehicle == EXCAVATOR:
			if not await _until_takeoff_ready(true) or not await _abort_takeoff("boost"):
				return false
		var go := game.hud._accelerator
		var go_point := go.get_global_transform_with_canvas() * (go.texture_normal.get_size() * 0.5)
		_touch(GO_FINGER, go_point, true)
		if not await _until_takeoff_ready(false):
			return false
		_check(Input.is_action_pressed("accelerate"), "holding GO powers the work vehicle to its own threshold")
		if not await _lift_off(vehicle, true, vehicle == EXCAVATOR):
			return false
		_touch(GO_FINGER, go_point, false)
		_key_f(true)
		await _frames(12)
		_key_f(true, true)
		await _frames(18)
		_key_f(false)
		_check(flight.phase == Flight.Phase.AIRBORNE and not flight.can_takeoff() and not Input.is_action_pressed("accelerate") and not game.hud._flight_action.is_visible_in_tree(), "repeat F and the previous GO finger cannot boost once airborne")
		if vehicle == EXCAVATOR:
			Input.action_press("accelerate", 0.35)
			await _frames(46)
			Input.action_release("accelerate")
			if not await _descend(RUNWAY_HEADING) or not await _stop() or not await _until_takeoff_ready(true) or not await _lift_off("Excavator after a second landing", false):
				return false
	return await _takeoff_into_hangar(64.7, true)


func _takeoff_into_hangar(stop_x: float, boost: bool) -> bool:
	var hangar := _hangar()
	if hangar == null:
		return false
	game.hud.restart_requested.emit()
	var approach := Vector3(-215.0, 12.0, hangar.global_position.z)
	if not await _land(approach, RUNWAY_HEADING) or not await _drive(Vector2(stop_x, approach.z), 7.0) or not await _stop() or not await _until_takeoff_ready(true):
		return false
	impact_speeds.clear()
	var position := flight.vehicle.global_position
	_tap_f()
	var rose := false
	for frame in 110:
		await physics_frame
		rose = rose or not flight.uses_road_controls() and not flight.crashed
		if flight.crashed or not impact_speeds.is_empty():
			break
		if flight.phase == Flight.Phase.AIRBORNE:
			break
	Driver.release()
	var obstacle_damage := flight.vehicle.damage
	var collision := flight.plane.global_position
	var context := "boost" if boost else "rolling"
	print("TAKEOFF CONTACT %s from %s to %s rose=%s phase=%s damage=%.3f crashed=%s impact=%s" % [context, position, collision, rose, Flight.Phase.keys()[flight.phase], obstacle_damage, flight.crashed, impact_speeds])
	var result := flight.crashed if not boost else not impact_speeds.is_empty() and obstacle_damage > 0.0 and last_impact_phase == Flight.Phase.TAKEOFF
	if not _check(rose and result and absf(collision.x - hangar.global_position.x) < 15.0, context + " takeoff cannot pass through the Port Alder hangar"):
		return false
	if boost:
		game.hud.restart_requested.emit()
		return _check(flight.phase == Flight.Phase.AIRBORNE and flight._takeoff_time == 0.0 and flight.vehicle.damage == 0.0 and flight.plane.global_position.is_equal_approx(Flight.AIR_START), "Restart clears an interrupted boost and its damage")
	return true


func _birds() -> bool:
	for species in BirdVisual.NAMES.size():
		await _garage()
		var name: String = BirdVisual.NAMES[species]
		if not await _choose_flight(name):
			return false
		_check(flight.vehicle == null and flight.bird.species == species and not game.hud._accelerator.is_visible_in_tree() and not game.hud._flight_action.is_visible_in_tree(), name + " enters its usual bird flight")
		var launch := flight.plane.global_position
		Input.action_press("accelerate")
		await _frames(65)
		Input.action_release("accelerate")
		_check(flight.plane.global_position.y > launch.y + 4.0 and is_equal_approx(flight.airspeed, Flight.BIRD_AIRSPEED), name + " uses existing pitch and cruise")
		_place_airborne(Vector3(-210.0, 7.0, -339.0), RUNWAY_HEADING, deg_to_rad(-32.0))
		Input.action_press("brake")
		for frame in 90:
			await physics_frame
			if flight.crashed:
				break
		Input.action_release("brake")
		_check(flight.crashed, name + " still crashes on land contact")
		await _frames(78)
		_check(not flight.crashed and flight.plane.global_position.distance_to(Flight.AIR_START) < 6.0 and flight.bird.species == species, name + " respawns aloft as the same species")
	return true


func _scooter() -> bool:
	var scooter := RacingGame.VEHICLE_IDS.find("delivery_scooter")
	if not _check(scooter >= 0 and RacingGame.STANDARD_VEHICLE_IDS.size() == 34, "Garage adds a scooter alongside the original 34 flight vehicles"):
		return false
	for choice: String in ["VehicleFlight", BirdVisual.NAMES[0]]:
		_select_in_garage(scooter)
		if not _check(game.car.vehicle_index == scooter and game.hud._metro_duty_button.is_visible_in_tree(), "Garage offers scooter Metro Duty"):
			return false
		game.hud._metro_duty_button.pressed.emit()
		await _frames(2)
		if not _check(game.running and game.track is RacingGame.MetroCity and game.car.vehicle_index == scooter, "Metro Duty launches the scooter"):
			return false
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		if not _check(game.car.vehicle_index == scooter and game.hud._fly_button.is_visible_in_tree(), "Scooter returns to the Garage with Fly available"):
			return false
		game.hud._fly_button.pressed.emit()
		var launch := game.hud._vehicle_flight_button
		for index in DrivingHud.FLIGHT_MAPS.size():
			var map := game.hud._flight_map_buttons[index]
			if not _check(map.is_visible_in_tree() and not map.disabled, "Fly offers " + map.text):
				return false
			map.pressed.emit()
			if not _check(game.hud.selected_flight_map == DrivingHud.FLIGHT_MAPS[index] and game.car.vehicle_index == 0
					and launch.text == AppLocale.t("RALLY PICKUP"), "Flight map offers a pickup after scooter duty"):
				return false
		game.hud._flight_map_buttons[0].pressed.emit()
		if choice == "VehicleFlight":
			launch.grab_focus()
			var expected := 0
			for direction: int in [1, -1]:
				for step in 34:
					expected = posmod(expected + direction, 34)
					for pressed: bool in [true, false]:
						var key := InputEventKey.new()
						key.keycode = KEY_RIGHT if direction > 0 else KEY_LEFT
						key.physical_keycode = key.keycode
						key.pressed = pressed
						root.push_input(key, true)
					await process_frame
					if not _check(launch.is_visible_in_tree() and game.vehicle_index == expected and game.car.vehicle_index == expected
							and launch.text == AppLocale.t(RacingGame.VEHICLE_NAMES[expected].to_upper()), "Flight cycles to slot %d" % expected):
						return false
		if not await _launch_choice(choice):
			return false
		if choice == "VehicleFlight":
			_check(flight.vehicle == game.car and game.car.vehicle_index == 0, "Flight launches the replacement pickup")
		else:
			_check(flight.vehicle == null and flight.bird.species == 0 and game.car.vehicle_index != scooter, "Bird flight leaves the scooter behind")
		await _garage()
	return true


func _fleet() -> bool:
	var vehicles := RacingGame.STANDARD_VEHICLE_IDS if fleet_vehicle.is_empty() else [fleet_vehicle]
	for vehicle: String in vehicles:
		if not await _launch(vehicle) or not await _land(WEST_THRESHOLD, RUNWAY_HEADING) or not await _stop():
			continue
		var peak := await _measure_road_speed()
		var profile := flight.vehicle.flight_profile
		var speed_limit := flight.vehicle._speed_limit
		_check(peak > profile.takeoff_speed and (not is_finite(speed_limit) or peak < speed_limit + 0.2), vehicle + " reaches the threshold within its road limit")
		game.hud.restart_requested.emit()
		if not await _land(WEST_THRESHOLD, RUNWAY_HEADING) or not await _stop():
			continue
		var rest := _road_point()
		if not await _until_takeoff_ready(true):
			continue
		var button_speed := _forward_speed()
		var ahead := _road_point()
		if not await _lift_off(vehicle, false):
			continue
		var end := Vector2(flight.plane.global_position.x, flight.plane.global_position.z)
		var runway_remaining := Layout.RUNWAY.end.x - end.x
		_check(Layout.RUNWAY.has_point(end) and runway_remaining > 25.0, vehicle + " establishes climb with runway remaining")
		print("FLEET %s %s landing=%.1f m/s max_sink=%.1f m/s max_pitch=%.1f deg max_roll=%.1f deg max_grade=%.1f deg road_peak=%.2f m/s threshold=%.2f m/s ready_speed=%.2f m/s rest_to_climb=%.2f m button_to_climb=%.2f m runway_left=%.2f m" % [vehicle, "boost" if profile.boost else "rolling", profile.landing_speed, profile.max_sink, rad_to_deg(profile.max_pitch), rad_to_deg(profile.max_bank), rad_to_deg(profile.max_slope), peak, profile.takeoff_speed, button_speed, end.distance_to(rest), end.distance_to(ahead), runway_remaining])
		Driver.release()
	return true


func _measure_road_speed() -> float:
	var peak := 0.0
	var stable := 0
	Input.action_press("accelerate_max")
	for frame in 2400:
		await physics_frame
		if flight.phase != Flight.Phase.DRIVING or flight.crashed or _road_point().x > Layout.RUNWAY.end.x - 30.0:
			break
		var speed := _forward_speed()
		stable = stable + 1 if speed < peak + 0.001 else 0
		peak = maxf(peak, speed)
		if stable >= 60:
			break
	Input.action_release("accelerate_max")
	_check(flight.phase == Flight.Phase.DRIVING and not flight.crashed, "full throttle alone keeps the vehicle driving")
	return peak


func _until_takeoff_ready(keyboard: bool) -> bool:
	if keyboard:
		Input.action_press("accelerate_max")
	for frame in 600:
		await physics_frame
		if flight.phase != Flight.Phase.DRIVING or flight.crashed:
			break
		if flight.can_takeoff():
			return _check(not flight.vehicle.flight_terrain_support.is_zero_approx() and _forward_speed() >= flight.vehicle.flight_profile.takeoff_speed - 0.15, "real forward acceleration enables takeoff on supported ground")
	Driver.release()
	return _check(false, "takeoff never became ready at %.2f m/s (threshold %.2f m/s, position %s)" % [_forward_speed(), flight.vehicle.flight_profile.takeoff_speed, flight.vehicle.global_position])


func _abort_takeoff(mode: String) -> bool:
	_tap_f()
	if not _check(flight.phase == Flight.Phase.TAKEOFF and flight.uses_road_controls(), mode + " begins takeoff while still on the road"):
		return false
	Driver.release()
	Input.action_press("brake")
	await _frames(18)
	if not _check(flight.phase == Flight.Phase.DRIVING and not flight.can_takeoff() and not flight.crashed, mode + " braking cancels takeoff"):
		return false
	return await _stop()


func _lift_off(context: String, touchscreen: bool, pause_in_climb := false) -> bool:
	await process_frame
	var button := game.hud._flight_action
	var label := "BOOST TAKE OFF" if flight.vehicle.flight_profile.boost else "TAKE OFF"
	if not _check(button.is_visible_in_tree() and not button.disabled and button.text.begins_with(label), context + " shows its enabled takeoff action"):
		return false
	_check(button.position.is_equal_approx(game.hud._flight_attack.position), context + " puts takeoff in the attack button position")
	var initial := flight.vehicle.global_position
	var entering_speed := _forward_speed()
	if touchscreen:
		var location := _action_point()
		_touch(ACTION_FINGER, location, true)
		_touch(ACTION_FINGER, location, false)
		_check(Input.is_action_pressed("accelerate"), "second finger requests takeoff with GO still held")
	else:
		_tap_f()
	if not _check(flight.phase == Flight.Phase.TAKEOFF, context + " enters takeoff through the input callback"):
		return false
	var previous := initial
	var largest_step := 0.0
	var smallest_step := INF
	var showed_takeoff := false
	for frame in 160:
		await physics_frame
		if flight.crashed:
			break
		var position := flight.vehicle.global_position if flight.uses_road_controls() else flight.plane.global_position
		var step := position.distance_to(previous)
		largest_step = maxf(largest_step, step)
		if frame > 0:
			smallest_step = minf(smallest_step, step)
		previous = position
		showed_takeoff = showed_takeoff or game.hud._flight_status.text == "TAKEOFF"
		if pause_in_climb and flight.phase == Flight.Phase.TAKEOFF and not flight.uses_road_controls() and position.y > initial.y + 0.35:
			pause_in_climb = false
			var pose := flight.plane.global_transform
			var elapsed := flight._takeoff_time
			game.hud.pause_requested.emit()
			await _frames(90)
			_check(flight.paused and flight.phase == Flight.Phase.TAKEOFF and flight.plane.global_transform.is_equal_approx(pose) and is_equal_approx(flight._takeoff_time, elapsed), "pause freezes the boost pose and timer")
			game.hud.pause_requested.emit()
			await physics_frame
		if flight.phase == Flight.Phase.AIRBORNE:
			var distance := Vector2(position.x - initial.x, position.z - initial.z).length()
			var rise := position.y - initial.y
			_check(showed_takeoff and distance > 1.0 and rise > 0.6 and smallest_step > 0.01 and largest_step < 2.0 and flight.airspeed > entering_speed * 0.6 and not pause_in_climb, context + " lifts gradually and keeps forward momentum")
			print("LIFTOFF %s speed=%.2f→%.2f m/s roll_and_climb=%.2f m rise=%.2f m step=%.2f m" % [context, entering_speed, flight.airspeed, distance, rise, largest_step])
			return true
	return _check(false, "%s failed to establish climb (phase %s, position %s, crashed %s)" % [context, Flight.Phase.keys()[flight.phase], previous, flight.crashed])


func _tap_f() -> void:
	_key_f(true)
	_key_f(false)


func _action_point() -> Vector2:
	var button := game.hud._flight_action
	return button.get_global_transform_with_canvas() * (button.size * 0.5)


func _key_f(pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)


func _touch(finger: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _forward_speed() -> float:
	return flight.vehicle.linear_velocity.dot(-flight.vehicle.global_basis.z)


func _road_point() -> Vector2:
	var position := flight.vehicle.global_position
	return Vector2(position.x, position.z)


func _drive(target: Vector2, pace: float) -> bool:
	var start := _road_point()
	var previous := start
	var limit := ceili((start.distance_to(target) / pace * 2.0 + 8.0) * Engine.physics_ticks_per_second)
	for frame in limit:
		var offset := target - _road_point()
		if offset.length() < 2.2:
			Driver.release()
			return true
		var basis := flight.vehicle.global_basis
		var heading := Vector2(-basis.z.x, -basis.z.z).angle_to(offset)
		var steering := clampf(heading * 2.5, -1.0, 1.0)
		var speed := lerpf(pace, minf(pace, 3.5), smoothstep(0.15, 0.9, absf(heading)))
		var actual := _forward_speed()
		Input.action_press("steer_right", maxf(0.0, steering))
		Input.action_press("steer_left", maxf(0.0, -steering))
		Input.action_press("accelerate", clampf((speed - actual) * 0.85, 0.0, 1.0))
		Input.action_press("brake", clampf((actual - speed) * 0.4, 0.0, 0.85))
		await physics_frame
		var current := _road_point()
		if flight.crashed or flight.phase != Flight.Phase.DRIVING or current.distance_to(previous) > 2.0:
			return _check(false, "taxi interrupted between %s and %s" % [previous, current])
		previous = current
	return _check(false, "taxi missed %s from %s, ended at %s" % [target, start, _road_point()])


func _stop() -> bool:
	Driver.release()
	Input.action_press("brake")
	for frame in 210:
		await physics_frame
		if flight.crashed or flight.phase != Flight.Phase.DRIVING:
			break
		if flight.vehicle.speed_kph < 0.8 and flight.vehicle.grounded:
			Input.action_release("brake")
			return true
	Input.action_release("brake")
	return _check(false, "brake did not stop the vehicle on its wheels")


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("[%s] %s" % [scenario, label])
	return ok

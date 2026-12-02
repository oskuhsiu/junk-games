extends SceneTree

const Network := preload("res://scripts/alder_rail_network.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const STEP := 1.0 / 60.0

var game: Node
var rail: Node
var checks := 0
var failures := 0
var record_path := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(_verify_bus_layout() == true, "Rail bus layout defines EQ6 and Reverb effects")
	_check(await _verify_surface_and_underground() == true, "Surface and underground railway audio scenarios completed")
	if is_instance_valid(game):
		game.audio.score.update_score(&"silent", 0.0, 0.0)
		game.queue_free()
	await _frames(3)
	OS.delay_msec(120)
	await process_frame
	if not record_path.is_empty() and FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	print("Rail audio smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _verify_bus_layout() -> bool:
	var rail_bus := AudioServer.get_bus_index(&"Rail")
	_check(rail_bus != -1, "Rail audio bus exists in default_bus_layout.tres")
	if rail_bus == -1:
		return false
	_check(AudioServer.get_bus_send(rail_bus) == &"Master", "Rail bus sends to Master")
	_check(AudioServer.get_bus_effect_count(rail_bus) >= 2, "Rail bus has EQ6 and Reverb effects")
	var eq := AudioServer.get_bus_effect(rail_bus, 0) as AudioEffectEQ6
	var reverb := AudioServer.get_bus_effect(rail_bus, 1) as AudioEffectReverb
	_check(eq != null and reverb != null, "Rail bus effect slots hold AudioEffectEQ6 and AudioEffectReverb")
	return true


func _verify_surface_and_underground() -> bool:
	game = preload("res://scenes/main.tscn").instantiate()
	record_path = OS.get_temp_dir().path_join("rail-audio-%d.cfg" % OS.get_process_id())
	game.record_path = record_path
	root.add_child(game)
	await _frames(3)
	game.hud.railway_requested.emit()
	await _frames(3)
	rail = game.railway
	_check(rail != null, "Railway mode launches from Garage")
	if rail == null:
		return false
	rail.set_physics_process(false)
	rail.set_process(false)

	var rail_bus := AudioServer.get_bus_index(&"Rail")
	var eq := AudioServer.get_bus_effect(rail_bus, 0) as AudioEffectEQ6
	var reverb := AudioServer.get_bus_effect(rail_bus, 1) as AudioEffectReverb

	_check(rail.stock._diesel.bus == &"Rail" and rail.stock._joints.bus == &"Rail" and rail.stock._horn.bus == &"Rail" and rail.stock._door.bus == &"Rail", "All train players route through the Rail bus")
	_check(rail.metro_atmosphere.outdoor.stream != null and rail.metro_atmosphere.ventilation.stream != null and rail.metro_atmosphere.rail_echo.stream != null and rail.metro_atmosphere.portal_whoosh.stream != null, "Surface, tunnel, roar and portal audio assets are loaded")
	_check(rail.metro_atmosphere.outdoor.stream.loop and rail.metro_atmosphere.ventilation.stream.loop and rail.metro_atmosphere.rail_echo.stream.loop, "Ambient and rolling OGG streams have loop enabled")
	_check(rail.stock._diesel.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and rail.stock._metro_motor.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and rail.stock._brake.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Traction and brake WAV loops use forward loop mode")
	_check(rail.stock._horn.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and rail.stock._points.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and rail.metro_atmosphere.portal_whoosh.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "One-shot horn, points and portal whoosh do not loop")

	rail.set_drive_notch(6)
	_step(320)
	_check(rail.speed_mps > 8.0 and rail.metro_atmosphere.enclosure < 0.02, "Surface cruise keeps enclosure near zero")
	_check(rail.metro_atmosphere.outdoor.volume_linear > 0.05 and rail.metro_atmosphere.ventilation.volume_linear < 0.005 and rail.metro_atmosphere.rail_echo.volume_linear < 0.005, "Surface cruise plays outdoor ambience without tunnel roar or ventilation")
	_check(reverb.wet < 0.02 and absf(eq.get_band_gain_db(1)) < 0.1, "Surface acoustics keep Rail bus dry and neutral")
	var surface_joints_db: float = rail.stock._joints.volume_db
	_check(surface_joints_db > -22.0, "Surface wheel-rail rolling is clearly audible above ground")

	_step(240, 1.0)
	_check(rail.speed_mps == 0.0, "Brake brings train to complete stop")
	rail.set_drive_notch(6)
	_step(140)
	_step(20, 1.0)
	_check(rail._braking and rail.stock._brake.volume_db > -30.0, "Active braking raises rail brake friction loop")
	var release_triggered := false
	for tick in 240:
		_step(1, 1.0)
		if rail.stock._brake_release.playing:
			release_triggered = true
			break
	_check(release_triggered, "Braking to a stop triggers pneumatic air-brake release hiss")

	rail._restart()
	rail._toggle_doors()
	_check(rail.stock._door.stream == Stock.DOOR_SURFACE and rail.stock._door.playing, "Surface stop with Alder 27 plays outdoor sliding door sound")
	rail._toggle_doors()

	rail.select_train(Stock.TrainId.METRO_EMU3000)
	rail.shuttle_id = ""
	rail.network.configure("metro_central", "")
	rail.hud.setup(rail.network, rail.crossings.crossings)
	rail.service.reset(rail.network.stations)

	_place(Network.PORTAL_IN - 45.0)
	rail.set_drive_notch(8)
	var portal_triggered := false
	for tick in 600:
		_step(1)
		if rail.metro_atmosphere.portal_whoosh.playing:
			portal_triggered = true
			break
		if rail.network.location_at().y > Network.PORTAL_IN + 50.0:
			break
	_check(portal_triggered, "Driving into tunnel portal at speed triggers aerodynamic portal whoosh")

	_place(450.0)
	rail.set_drive_notch(8)
	_step(200)
	var tunnel_reverb_wet := reverb.wet
	var tunnel_room := reverb.room_size
	var tunnel_eq_low := eq.get_band_gain_db(1)
	var tunnel_roar_lin: float = rail.metro_atmosphere.rail_echo.volume_linear
	var tunnel_joints_db: float = rail.stock._joints.volume_db
	var tunnel_metro_db: float = rail.stock._metro_motor.volume_db
	_check(rail.metro_atmosphere.enclosure > 0.95 and rail.metro_atmosphere.hall_enclosure < 0.05, "Narrow tunnel reaches full enclosure with zero hall factor")
	_check(tunnel_roar_lin > 0.15 and rail.metro_atmosphere.ventilation.volume_linear > 0.08 and rail.metro_atmosphere.outdoor.volume_linear < 0.02, "Underground tunnel replaces outdoor ambience with ventilation and tunnel roar")
	_check(tunnel_reverb_wet > 0.35 and tunnel_eq_low > 3.5, "Narrow tunnel drives strong Rail bus reverb and low-mid concrete boost")
	_check(tunnel_joints_db < surface_joints_db - 4.0, "Surface dry rolling ducks underground as tunnel roar takes over")
	_check(tunnel_metro_db > -25.0, "Metro EMU3000 drives distinct VVVF traction layer underground")

	var central: Network.Station = rail.network.station_for_id("metro_central")
	_place(central.stop_m)
	_step(90)
	_check(rail.metro_atmosphere.hall_enclosure > 0.9, "Underground station platform activates hall_enclosure")
	_check(reverb.room_size > tunnel_room + 0.15 and reverb.wet > tunnel_reverb_wet + 0.05, "Station hall opens wider and wetter reverb than narrow tunnel")
	rail._toggle_doors()
	_check(rail.stock._door.stream == Stock.DOOR_METRO_CHIME and rail.stock._door.playing, "Underground station plays metro door chime and slide")
	rail._toggle_doors()

	for train_id in Stock.train_count():
		rail.select_train(train_id)
		_step(10)
		rail.stock.ring_horn()
		_check(rail.stock._horn.playing, "Selected stock horn plays cleanly (%d)" % train_id)
		rail.stock.clack_points()
		_check(rail.stock._points.playing, "Points clack plays cleanly (%d)" % train_id)

	rail.set_paused(true)
	_check(rail.metro_atmosphere.outdoor.stream_paused and rail.metro_atmosphere.rail_echo.stream_paused and rail.stock._diesel.stream_paused and rail.stock._joints.stream_paused, "Pause freezes all railway atmosphere and stock audio players")
	rail.set_paused(false)
	_check(not rail.metro_atmosphere.rail_echo.stream_paused and not rail.stock._diesel.stream_paused, "Resume unpauses railway audio players")

	rail.hud.garage_requested.emit()
	await _frames(3)
	_check(reverb.wet < 0.01 and absf(eq.get_band_gain_db(1)) < 0.01, "Returning to Garage resets Rail bus effects back to neutral")
	return true


func _place(metres: float) -> void:
	rail.service.close()
	rail.stock.set_doors_open(false)
	rail.speed_mps = 0.0
	rail.drive_notch = 0
	rail.service_reversed = false
	rail.reverse = false
	var location: Vector2 = rail.network.location_at()
	if int(location.x) != Network.METRO_EDGE:
		rail.network.configure("metro_central", "")
		location = rail.network.location_at()
	rail.network.move_train(metres - location.y)
	rail._sync_train()
	rail._refresh_chase()
	rail.metro_camera.update(0.0, rail.cab_view, true)
	rail._update_camera()
	rail.metro_atmosphere.update(0.0, rail.camera.global_position, rail.network, 0.0, true, true, rail._cab_active())
	_step(45)


func _step(count: int, brake := 0.0) -> void:
	for tick in count:
		rail.controls.brake = brake
		rail._physics_process(STEP)
		rail._process(STEP)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

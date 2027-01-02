extends SceneTree

const Flight = preload("res://scripts/airplane_flight.gd")
const Room = preload("res://scripts/sunlit_room.gd")
const City = preload("res://scripts/metro_city.gd")
const Town = preload("res://scripts/port_alder.gd")
const Building = preload("res://scripts/breakable_building.gd")
const DestructibleProp = preload("res://scripts/destructible_prop.gd")
const BirdVisual = preload("res://assets/birds/bird_visual.gd")
const STARTS := [Flight.AIR_START, Vector3(0, 48, 82), Vector3(60, 88, 205)]
const MAP_BUTTONS := ["FlightMapPortAlder", "FlightMapSunlitRoom", "FlightMapMetroCity"]
const PORT_ALDER_LIGHT := Color("c9e4f4")

var game: RacingGame
var flight: Flight
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("room-city-flight-smoke")
	if not _check(storage != null, "Temporary record directory exists"):
		quit(1)
		return
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	game._shift_random.seed = 111
	for scenario: Callable in [_picker, _launches, _landings, _cannon, _skybridge, _bombs]:
		_check(await scenario.call() == true, "Completed " + scenario.get_method())
		await _garage()
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("Room and city flight: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _picker() -> bool:
	_check(game.hud.selected_flight_map == DrivingHud.Destination.PORT_ALDER, "Garage defaults to Port Alder")
	game.hud._free_drive_button.pressed.emit()
	_tap(game.hud._pages["free_drive_select"].get_node("SunlitRoom"))
	_check(game.free_drive and game.hud.selected_flight_map == DrivingHud.Destination.SUNLIT_ROOM, "Choosing Sunlit Room for Free Drive sets the flight map")
	game.toggle_pause()
	game.hud.selection_requested.emit()
	_check(game.hud.selected_flight_map == DrivingHud.Destination.SUNLIT_ROOM, "Garage keeps the selected flight map")
	_tap(game.hud._fly_button)
	var page := game.hud._pages["flight_select"]
	var buttons: Array[Button] = []
	for name: String in MAP_BUTTONS + ["VehicleFlight"] + BirdVisual.NAMES + ["Garage"]:
		var button := page.get_node_or_null(name) as Button
		if not _check(button != null and button.is_visible_in_tree() and button.focus_mode == Control.FOCUS_ALL, name + " is visible and focusable"):
			return false
		_check(Rect2(Vector2.ZERO, DrivingHud.TICKET_SIZE).encloses(button.get_rect()), name + " fits the ticket")
		_check(buttons.all(func(other: Button) -> bool: return not other.get_rect().intersects(button.get_rect())), name + " has a distinct hit region")
		buttons.append(button)
	_check(buttons[0].text == "PORT ALDER" and buttons[1].text == "SUNLIT ROOM" and buttons[2].text == "METRO CITY", "The map row shows the three destination names")
	for button: Button in buttons.slice(0, MAP_BUTTONS.size()):
		var font_size := button.get_theme_font_size("font_size")
		var text_width := button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_check(font_size == 22 and button.size.x - text_width >= 20.0, "%s has at least 10px of padding on each side" % button.name)
		var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
		var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
		var hover_pressed := button.get_theme_stylebox("hover_pressed") as StyleBoxFlat
		_check(normal.bg_color == Color("dfd3b5") and button.get_theme_color("font_color") == DrivingHud.INK, "%s uses parchment and ink when unselected" % button.name)
		_check(pressed.bg_color == DrivingHud.INK and hover_pressed.bg_color == DrivingHud.INK.lightened(0.11) and button.get_theme_color("font_pressed_color") == DrivingHud.GOLD and button.get_theme_color("font_hover_pressed_color") == DrivingHud.GOLD, "%s uses ink and gold when selected and hovered" % button.name)
	_check((buttons[3].get_theme_stylebox("normal") as StyleBoxFlat).bg_color == DrivingHud.GOLD, "Vehicle launch keeps its distinct gold fill")
	_check(buttons[1].button_pressed and root.gui_get_focus_owner() == buttons[3], "Sunlit Room is highlighted and vehicle launch has focus")
	_tap(buttons[0])
	buttons[3].grab_focus()
	_press_key(KEY_UP)
	_check(root.gui_get_focus_owner() == buttons[0], "Up moves from vehicle launch to the selected map")
	_press_key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == buttons[1], "Right moves across the map row")
	_press_key(KEY_ENTER)
	_check(buttons[1].button_pressed and not buttons[0].button_pressed and _stamp_matches(1), "Keyboard selection highlights Sunlit Room and updates both stamps")
	_press_key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == buttons[3], "Down moves from the map row to vehicle launch")
	for index in range(4, buttons.size()):
		_press_key(KEY_DOWN)
		_check(root.gui_get_focus_owner() == buttons[index], "Down reaches " + buttons[index].name)
	_tap(buttons.back())
	return true


func _launches() -> bool:
	for index in DrivingHud.FLIGHT_MAPS.size():
		for choice: String in ["VehicleFlight", ["Pigeon", "Seagull", "Eagle"][index]]:
			if not await _launch(index, choice):
				return false
			var context := flight.world.name + " " + choice
			var indoor := index == 1
			var bird := choice != "VehicleFlight"
			var expected_speed := (16.0 if bird else 29.0) if indoor else (18.0 if bird else 37.0)
			_check(flight.world.for_flight and flight.world.for_vehicle_flight == (not bird) and (flight.bird != null) == bird, context + " starts in the selected mode")
			_check(not flight.crashed and is_equal_approx(flight.airspeed, expected_speed) and flight.plane.position.z < STARTS[index].z, context + " clears the launch corridor at its configured airspeed")
			_check(_stamp_matches(index) and (flight.landmarks == null) == indoor, context + " shows the destination stamp and appropriate landmarks")
			var flight_light := [PORT_ALDER_LIGHT, Color("f2d8b4"), Color("d8e8f2")][index] as Color
			_check(game._environment.ambient_light_color == flight_light, context + " uses the map lighting")
			if indoor:
				var ceiling := _ray(flight.plane.position, flight.plane.position + Vector3.UP * 60.0, 1)
				_check(ceiling.get("collider") == flight.world.get_node("RoomShell/CeilingBody"), context + " has a solid ceiling")
				if bird:
					_place_airborne(Vector3(0, 48, 112), PI)
					await _frames(25)
					_check(flight.crashed and flight.plane.position.z > 112.0, "Room wall stops the bird at the boundary")
			else:
				var bounds := flight.world.flight_bounds()
				var altitude := 18.0 if index == 0 else 132.0
				_check(flight.landmarks._bounds == bounds and flight.landmarks._grid_origin.y == altitude, context + " streams landmarks at the map bounds and altitude")
				_place_airborne(Vector3(bounds.end.x + 1.0, 170, 0), 0.0)
				await _frames(2)
				_check(is_equal_approx(flight.plane.position.x, bounds.position.x + 1.0), context + " wraps at the map boundary")
				if index == 2:
					var buildings := flight.world.get_node("CityBuildings")
					_check(buildings.get_child_count() >= 90 and (buildings.get_child(0) is Building) != bird, context + " loads the city buildings for the selected mode")
			await _garage()
	return true


func _landings() -> bool:
	for index in [1, 2]:
		if not await _launch(index, "VehicleFlight"):
			return false
		var map_name := String(flight.world.name)
		var surfaces := 0
		for body: StaticBody3D in get_nodes_in_group(&"driving_terrain"):
			if flight.world.is_ancestor_of(body):
				surfaces += 1
				_check(body.collision_layer & Town.Layout.FLIGHT_SURFACE_MASK != 0, "%s is on the flight surface layer" % body.name)
		_check(surfaces >= (9 if index == 1 else 1), map_name + " supplies landing terrain")
		var start := Vector3(7, 3.7, 96) if index == 1 else Vector3(60, 3.7, 156)
		var ground := _ray(start, start + Vector3.DOWN * 6.0, Town.Layout.FLIGHT_SURFACE_MASK)
		if not _check(not ground.is_empty() and is_zero_approx(ground.position.y), map_name + " approach sees the floor at road height"):
			return false
		_place_airborne(start, 0.0)
		await _frames(3)
		if not _check(flight.can_land() and game.hud._flight_action.text.begins_with("LANDING"), map_name + " offers a landing on clear ground"):
			return false
		_tap(game.hud._flight_action)
		for frame in 260:
			if flight.uses_road_controls() or flight.crashed:
				break
			await physics_frame
		await _frames(8)
		if not _check(flight.phase == Flight.Phase.DRIVING and flight.vehicle.grounded and flight.vehicle.damage == 0.0, map_name + " transfers a clean touchdown to the road vehicle"):
			return false
		var touchdown := flight.vehicle.position
		Input.action_press("accelerate_max")
		for frame in 90:
			if flight.can_takeoff() or flight.crashed:
				break
			await physics_frame
		_check(touchdown.z - flight.vehicle.position.z > 1.0, map_name + " vehicle drives forward under road controls")
		if not _check(flight.can_takeoff(), map_name + " offers takeoff after the vehicle accelerates"):
			Input.action_release("accelerate_max")
			return false
		_tap(game.hud._flight_action)
		await _frames(90)
		Input.action_release("accelerate_max")
		_check(flight.phase == Flight.Phase.AIRBORNE and not flight.crashed and flight.plane.position.y > 2.0, map_name + " returns to airborne flight from the road")
		await _garage()
	return true


func _financial_traffic() -> Dictionary:
	var actors := (flight.world as City).actors
	_place_airborne(Vector3(60, 88, -100), 0.0)
	actors.refresh_traffic(flight.plane.global_position)
	for frame in 60:
		await physics_frame
		var traffic := {}
		for driver in actors.traffic_cars:
			if driver.speed <= 0.0 or driver.pos.distance_to(flight.plane.global_position) > 160.0 or driver.body.damage.collider.disabled:
				continue
			if driver.loop_id == "arts_express" and driver.kind == 0:
				traffic.sedan = driver.body
			elif driver.loop_id == "financial" and driver.kind == 5:
				traffic.bus = driver.body
		if traffic.size() == 2:
			return traffic
	_check(false, "A moving sedan and bus enter the near circle below the flight over Financial Boulevard")
	return {}


func _cannon() -> bool:
	if not await _launch(1, "VehicleFlight"):
		return false
	var block: Variant = flight.world.find_child("CarpetToyBlockRed", true, false)
	_place_airborne(Vector3(-96, 4.75, -21), 0.0)
	_check(flight.attack_label() == "CANNON", "Rally Pickup equips a cannon")
	_tap(game.hud._flight_attack)
	await _frames(7)
	_check(block.damage_stage == 1 and block.intact_visual.visible, "First cannon round visibly damages the carpet block")
	game.hud.flight_attack_changed.emit(true)
	await _frames(19)
	game.hud.flight_attack_changed.emit(false)
	_check(block.damage_stage == 2 and block.rubble.is_visible_in_tree() and not block.intact_visual.visible, "Repeated cannon fire shatters the carpet block and trim")
	await _restart()
	_check(block.damage_stage == 0 and block.intact_visual.visible and not _hull(block).disabled, "Flight restart restores the carpet block and collider")
	await _garage()
	if not await _launch(2, "VehicleFlight"):
		return false
	var city := flight.world as City
	var traffic := await _financial_traffic()
	if traffic.is_empty():
		return false
	var moving: PhysicsBody3D = traffic.sedan
	var bus: PhysicsBody3D = traffic.bus
	var parked: Variant = city.actors.parked_bodies[0]
	var signal_post: Variant = city.actors.signal_root.get_child(0)
	var live_lens: MeshInstance3D = signal_post.lenses[2]
	var live_material := live_lens.material_override as StandardMaterial3D
	var before := moving.global_position
	city.actors.elapsed = 7.8
	await _frames(2)
	var light_before := live_material.emission_enabled
	await _frames(18)
	_check(moving.global_position.distance_to(before) > 0.5 and live_material.emission_enabled != light_before, "The sedan moves and a signal changes while the player flies")
	if not await _fire_round(_hull(signal_post)):
		return false
	_check(signal_post.broken and _hull(signal_post).disabled and live_lens.material_override != live_material, "Cannon fire snaps and depowers a traffic signal")
	var elapsed := city.actors.elapsed
	var post_pose: Transform3D = signal_post.visual.transform
	game.toggle_pause()
	await _frames(25)
	_check(city.process_mode == Node.PROCESS_MODE_DISABLED and city.actors.elapsed == elapsed and signal_post.visual.transform == post_pose, "Flight pause freezes the city and toppling signal")
	game.toggle_pause()
	await _frames(8)
	_check(city.process_mode == Node.PROCESS_MODE_INHERIT and city.actors.elapsed > elapsed and signal_post.visual.transform != post_pose, "Resuming flight resumes city and signal motion")
	for case: Array in [[moving, 2], [parked, 2], [bus, 3]]:
		var body: PhysicsBody3D = case[0]
		var shots: int = case[1]
		for shot in shots:
			if not await _fire_round(_hull(body)):
				return false
			var expect_wreck := shot + 1 == shots
			_check(body.damage.smoke.emitting and body.damage.wrecked == expect_wreck and _hull(body).disabled == expect_wreck, "%s damage and collider after %d cannon rounds" % [body.name, shot + 1])
	var building := city.get_node("CityBuildings").get_child(0) as Building
	for shot in 12:
		if not await _fire_round(_hull(building)):
			return false
	_check(building.damage_stage == 2 and building.damage_art.get_child_count() > 1, "Repeated cannon hits cut a partial opening through a city building")
	_check(moving.is_visible_in_tree() and bus.is_visible_in_tree() and city.actors.traffic_cars.all(func(driver: Dictionary) -> bool:
			return driver.body != moving and driver.body != bus), "The destroyed sedan and bus stay visible as wrecks outside active traffic")
	await _restart()
	_check(not is_instance_valid(moving) and not is_instance_valid(bus), "Flight restart removes the wrecked sedan and bus")
	var restored := await _financial_traffic()
	if restored.is_empty():
		return false
	for body: PhysicsBody3D in [restored.sedan, parked, restored.bus]:
		_check(not body.damage.wrecked and body.damage.damage_ratio == 0.0 and (body.damage.smoke == null or not body.damage.smoke.emitting)
				and not _hull(body).disabled, String(body.name) + " is undamaged with working collision on flight restart")
	_check(not signal_post.broken and not _hull(signal_post).disabled and live_lens.material_override == live_material, "Flight restart restores the upright signal and shared live lens")
	_check(building.damage_stage == 0 and not _hull(building).disabled and building.damage_art == null, "Flight restart restores the partial building opening")
	return true


func _skybridge() -> bool:
	if not await _launch(2, "VehicleFlight"):
		return false
	var city := flight.world as City
	var bridge := city.get_node_or_null("Skybridge") as DestructibleProp
	if not _check(bridge != null and bridge.intact_visual.visible, "Skybridge is an intact destructible structure"):
		return false
	var towers: Dictionary[String, Building] = {}
	for building: Building in city.get_node("CityBuildings").get_children():
		for sign: Label3D in building.find_children("*", "Label3D", false, false):
			if sign.text in ["METRO TOWER", "APEX PLAZA"]:
				towers[sign.text] = building
	if not _check(towers.size() == 2, "Both skybridge supports are present"):
		return false
	var span := bridge.global_position
	var ray_start := span + Vector3.BACK * 10.0
	_check(_hull(bridge).shape is BoxShape3D and _ray(ray_start, span, 1).get("collider") == bridge, "The raised skybridge has solid collision across the alley")
	var cues: Array[StringName] = []
	flight.attack_impact.connect(func(_strength: float, cue: StringName) -> void: cues.append(cue))
	for shot in ceili(bridge.break_strength / DestructibleProp.CANNON_STRENGTH):
		if not await _fire_round(_hull(bridge)):
			return false
	_check(cues.size() >= 2 and cues.front() == &"wall_hit" and cues.back() == &"wall_collapse", "Cannon impacts on the bridge use wall cues")
	_check(_skybridge_rubble_on_street(bridge) and towers.values().all(func(tower: Building) -> bool: return tower.damage_stage == 0), "Cannon rounds destroy the bridge independently of the towers")
	_check(_ray(ray_start, span, 1).is_empty(), "The destroyed skybridge clears the flight path")
	city.reset_road_props()
	await _frames(4)
	for name: String in towers:
		var tower := towers[name]
		var impact_point := tower.global_position + Vector3(tower.size.x * 0.5, 1.2, 0.0)
		tower.apply_crash_impact(Building.COLLAPSE[tower.kind], Vector3.LEFT, impact_point)
		await _frames(4)
		_check(tower.damage_stage == 3 and _skybridge_rubble_on_street(bridge), "%s collapse drops the skybridge onto the street" % name)
		city.reset_road_props()
		await _frames(4)
		_check(tower.damage_stage == 0 and not _hull(tower).disabled and bridge.damage_stage == 0 and bridge.rubble == null and bridge.intact_visual.visible and _ray(ray_start, span, 1).get("collider") == bridge, "Reset restores %s and the skybridge, including collision" % name)
	_place_airborne(ray_start + Vector3.BACK * 5.0, 0.0)
	await _frames(35)
	_check(flight.vehicle.damage > 0.0 and _skybridge_rubble_on_street(bridge), "An aircraft can collide with and break the rebuilt bridge")
	return true


func _skybridge_rubble_on_street(bridge: DestructibleProp) -> bool:
	if bridge.damage_stage != 2 or bridge.rubble == null or bridge.intact_visual.visible or not _hull(bridge).disabled:
		return false
	var rubble_bounds := bridge.rubble.global_transform * bridge.rubble.get_aabb()
	return absf(rubble_bounds.position.y) < 0.1 and rubble_bounds.end.y < 1.2


func _bombs() -> bool:
	for index in 3:
		game.hud.vehicle_requested.emit()
	if not await _launch(1, "VehicleFlight"):
		return false
	var box: Variant = flight.world.find_child("StationeryBox", true, false)
	_check(flight.attack_label() == "DROP BOMB", "Fire Engine equips bombs")
	_drop_bomb(Vector3(88, 5.4, 8))
	await _frames(52)
	_check(box.damage_stage == 2 and box.rubble.is_visible_in_tree() and _hull(box).disabled, "A bomb shatters the stationery box and clears its collider")
	await _restart()
	_check(box.damage_stage == 0 and box.intact_visual.visible and not _hull(box).disabled, "Flight restart rebuilds the bombed stationery box")
	await _garage()
	if not await _launch(2, "VehicleFlight"):
		return false
	var city := flight.world as City
	var building := city.get_node("CityBuildings").get_child(0) as Building
	var roof := _ray(building.position + Vector3.UP * 150.0, building.position, 1)
	if not _check(roof.get("collider") == building, "City building has a solid targetable roof"):
		return false
	_drop_bomb(roof.position)
	await _frames(52)
	_check(building.damage_stage == 3 and building.damage_art.has_node("FallenStructure") and _hull(building).disabled, "One bomb collapses the city building into visible ruins")
	var centre := building.position
	var after := _ray(centre + Vector3.UP * 140.0, centre + Vector3.DOWN, 1)
	_check(not after.is_empty() and after.position.y <= 1.0, "A clear opening remains through the collapsed building footprint")
	await _restart()
	var restored := _ray(centre + Vector3.UP * 150.0, centre, 1)
	_check(building.damage_stage == 0 and building.damage_art == null and restored.get("collider") == building, "Flight restart fully restores the bombed building and roof collision")
	var signal_post: Variant = city.actors.signal_root.get_child(0)
	var parked: Variant = city.actors.parked_bodies[0]
	var traffic := await _financial_traffic()
	if traffic.is_empty():
		return false
	var moving: PhysicsBody3D = traffic.sedan
	for target: PhysicsBody3D in [moving, signal_post, parked]:
		var drop := target.global_position + Vector3.UP * 9.0
		flight._weapons.fire(Transform3D(Basis.IDENTITY, drop), Vector3.ZERO, true)
		await _frames(62)
		var destroyed: bool = target.broken if target == signal_post else target.damage.wrecked
		_check(destroyed and _hull(target).disabled, String(target.name) + " breaks on one bomb blast")
		await _restart()
	_check(not is_instance_valid(moving), "Restart clears the bombed traffic wreck")
	var bridge := city.get_node("Skybridge") as DestructibleProp
	var bridge_top := _ray(bridge.global_position + Vector3.UP * 12.0, bridge.global_position, 1)
	if not _check(bridge_top.get("collider") == bridge, "Skybridge presents a solid roof to bombs"):
		return false
	_drop_bomb(bridge_top.position)
	await _frames(52)
	var blasts := flight._weapons._blasts
	_check(blasts.size() == 1 and is_equal_approx(blasts[0].global_position.y, bridge_top.position.y) and _skybridge_rubble_on_street(bridge), "A bomb detonates on the skybridge and brings it down")
	return true


func _launch(index: int, choice: String) -> bool:
	_tap(game.hud._fly_button)
	var page := game.hud._pages["flight_select"]
	_tap(page.get_node(MAP_BUTTONS[index]))
	_check(game.hud.selected_flight_map == DrivingHud.FLIGHT_MAPS[index] and _stamp_matches(index), "Picker immediately selects " + MAP_BUTTONS[index])
	_tap(page.get_node(choice))
	flight = game.flight
	if not _check(flight != null and flight.camera.is_current(), choice + " enters Fly Mode"):
		return false
	var world_matches := [flight.world.get_script() == Town, flight.world is Room, flight.world is City][index] as bool
	_check(world_matches and flight.plane.position == STARTS[index] and flight.world.flight_bounds().has_point(Vector2(STARTS[index].x, STARTS[index].z)), "Selected flight world starts inside its boundaries")
	await _frames(16)
	return true


func _garage() -> void:
	if game.flight == null:
		return
	if not flight.paused:
		game.toggle_pause()
	_tap(game.hud._pages["flight_pause"].get_node("Garage"))
	flight = null
	await _frames(2)
	_check(game.flight == null and game.camera.is_current() and game.track is Room and game._environment.ambient_light_color == Color("f2d8b4"), "Flight Garage restores the Sunlit Room camera and lighting")


func _restart() -> void:
	game.toggle_pause()
	game.hud.restart_requested.emit()
	await _frames(2)
	_check(not flight.paused and flight.world.process_mode == Node.PROCESS_MODE_INHERIT and flight.plane.position.distance_to(flight.world.flight_start_position()) < 2.0, "Flight restart resumes at the selected map start")


func _stamp_matches(index: int) -> bool:
	for name in ["flight_select", "flight_pause"]:
		var art := game.hud._art[name]
		if art.town != (index == 0) or art.room != (index == 1) or art.city != (index == 2) or art.mesa or art.pine:
			return false
	return true


func _place_airborne(position: Vector3, yaw: float) -> void:
	flight._heading = yaw
	flight._pitch = 0.0
	flight._bank = 0.0
	flight.plane.global_transform = Transform3D(Basis(Vector3.UP, yaw), position)
	flight.plane.reset_physics_interpolation()


func _hull(target: Node) -> CollisionShape3D:
	return target.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D


func _fire_round(hull: CollisionShape3D) -> bool:
	var centre := hull.global_position
	var reach := hull.shape.get_debug_mesh().get_aabb().size.length() * 0.5 + 3.0
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var hit := _ray(centre - direction * reach, centre, 1)
		if hit.get("collider") != hull.get_parent():
			continue
		flight._weapons.fire(Transform3D(Basis.looking_at(direction), hit.position - direction * 2.5), Vector3.ZERO, false)
		await _frames(8)
		return true
	return _check(false, "Clear cannon trajectory to " + hull.get_parent().name)


func _drop_bomb(point: Vector3) -> void:
	var height := 10.0
	var time := (sqrt(8.0 ** 2 + 38.0 * (height - 0.68)) - 8.0) / 19.0
	_place_airborne(point + Vector3(0, height, flight.airspeed * (time + 1.0 / 60.0)), 0.0)
	game.hud.flight_attack_changed.emit(true)
	game.hud.flight_attack_changed.emit(false)


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return flight._weapons._ray(from, to, mask) if flight.vehicle != null else flight._ground_ray(from, to, mask)


func _tap(button: Button) -> void:
	var position := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = position
		touch.pressed = pressed
		root.push_input(touch, true)


func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL " + label)
	return ok

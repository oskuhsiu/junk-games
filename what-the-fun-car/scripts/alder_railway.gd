extends Node3D

signal garage_requested

const Network = preload("res://scripts/alder_rail_network.gd")
const Landscape = preload("res://scripts/alder_rail_landscape.gd")
const Stock = preload("res://scripts/alder_rail_stock.gd")
const Crossings = preload("res://scripts/alder_rail_crossings.gd")
const Look = preload("res://scripts/alder_rail_look.gd")
const RailHud = preload("res://scripts/alder_rail_hud.gd")
const Service = preload("res://scripts/alder_rail_service.gd")
const MetroCamera = preload("res://scripts/metro_rail_camera.gd")
const MetroAtmosphere = preload("res://scripts/metro_rail_atmosphere.gd")
const CHASE_OFFSET_LOCAL := Vector3(2.0, 10.8, 14.5)
const CHASE_OFFSET_EXPRESS := Vector3(2.5, 12.5, 17.0)
const CHASE_ZOOM_DEFAULT := 1.0
const CHASE_ZOOM_MIN := 0.55
const CHASE_ZOOM_MAX := 2.2
const CHASE_ZOOM_STEP := 1.2
const CHASE_ZOOM_WHEEL_FACTOR := 1.15
const PLATFORM_STOP_LIMIT := 12.0
const BOARDING_ALIGN_DISTANCE := 8.5

var controls: MotionControls
var network: Network
var start_station_id := "alder"
var shuttle_id := ""
var start_reverse := false
var service_reversed := false
var look := Look.new()
var landscape: Landscape
var crossings: Crossings
var train_id: int = Stock.TrainId.ALDER_27
var stock: Stock
var hud: RailHud
var camera: Camera3D
var speed_mps := 0.0
var reverse := false
var paused := false
var cab_view := false
var chase_zoom := CHASE_ZOOM_DEFAULT
var drive_notch := 0
var service := Service.new()
var metro_camera: MetroCamera
var metro_atmosphere: MetroAtmosphere
var _cab_layer: CanvasLayer
var _train_spec: Dictionary
var _people: Dictionary[int, MeshInstance3D] = {}
var _passenger_mesh: ArrayMesh
var _passenger_coats: Array[StandardMaterial3D] = []
var _pinch_contacts: Dictionary[int, Vector2] = {}
var _braking := false
var _departed_station_id := ""


func _ready() -> void:
	if network == null:
		network = Network.new()
	network.configure(start_station_id, shuttle_id)
	cab_view = network.edge_at() == Network.METRO_EDGE or train_id == Stock.TrainId.METRO_EMU3000
	landscape = Landscape.new()
	landscape.name = "Vale"
	add_child(landscape)
	landscape.build(network)
	crossings = Crossings.new()
	crossings.name = "LevelCrossings"
	add_child(crossings)
	crossings.build(network)
	select_train(train_id)
	_build_cab()
	_restart()


func _build_cab() -> void:
	camera = Camera3D.new()
	camera.name = "TrainCamera"
	camera.near = 0.07
	camera.far = 3200.0
	add_child(camera)
	camera.make_current()
	_cab_layer = CanvasLayer.new()
	add_child(_cab_layer)
	var fade := ColorRect.new()
	fade.name = "MetroCameraFade"
	_cab_layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	metro_camera = MetroCamera.new()
	metro_camera.setup(fade)
	if not network.is_single_line:
		metro_atmosphere = MetroAtmosphere.new()
		add_child(metro_atmosphere)
		metro_atmosphere.setup(camera)
	hud = RailHud.new()
	hud.fixed_service = network.is_single_line
	_cab_layer.add_child(hud)
	hud.setup(network, crossings.crossings if crossings != null else [])
	hud.set_train(train_id)
	hud.notch_requested.connect(set_drive_notch)
	hud.door_requested.connect(_toggle_doors)
	hud.points_requested.connect(_throw_points)
	hud.reverse_requested.connect(_switch_ends)
	hud.horn_requested.connect(_horn)
	hud.view_requested.connect(_change_view)
	hud.zoom_in_requested.connect(_step_chase_zoom.bind(-1))
	hud.zoom_out_requested.connect(_step_chase_zoom.bind(1))
	hud.pause_requested.connect(_pause)
	hud.restart_requested.connect(_restart)
	hud.center_requested.connect(_centre_view)
	if not network.is_single_line:
		hud.train_requested.connect(select_train)
	hud.garage_requested.connect(func() -> void: garage_requested.emit())


func _physics_process(delta: float) -> void:
	if paused:
		return
	var previous := speed_mps
	var previous_reverse := reverse
	var target: float = _train_spec.notch_kph[drive_notch + 3] / 3.6
	var target_reverse := (target < 0.0) != service_reversed
	var deceleration: float = _train_spec.decel
	var target_speed := absf(target)
	if not shuttle_id.is_empty():
		var remaining := network.remaining_to_terminal(target_reverse)
		target_speed = minf(target_speed, sqrt(2.0 * remaining * deceleration))
	if service.phase != Service.Phase.CLOSED:
		speed_mps = 0.0
		drive_notch = 0
	elif controls.brake > 0.0:
		speed_mps = move_toward(speed_mps, 0.0, controls.brake * _train_spec.brake * delta)
	elif target != 0.0 and reverse != target_reverse and speed_mps > 0.0:
		speed_mps = move_toward(speed_mps, 0.0, deceleration * delta)
	else:
		if target != 0.0:
			reverse = target_reverse
		var rate: float = _train_spec.accel if target_speed > speed_mps else deceleration
		speed_mps = move_toward(speed_mps, target_speed, rate * delta)
	var distance := (speed_mps + previous) * 0.5 * delta
	_braking = service.phase == Service.Phase.CLOSED and previous > 0.15 and (controls.brake > 0.0 or speed_mps < previous - 0.01)
	if distance > 0.0:
		var travel_reverse := previous_reverse if previous > 0.0 else reverse
		network.move_train(-distance if travel_reverse else distance)
		if network.remaining_to_terminal(travel_reverse) <= 0.001:
			speed_mps = 0.0
			drive_notch = 0
			hud.toast("CHANGE ENDS")
	var earned := service.advance(delta)
	_sync_train(earned)
	_refresh_chase()
	if crossings != null:
		crossings.listener_position = camera.global_position
		crossings.enclosure = metro_atmosphere.enclosure
		crossings.update_crossings(delta, network, speed_mps, reverse, not paused)


func _process(delta: float) -> void:
	var gravity := controls.sample(delta)
	hud.set_opposite_bottom(controls.opposite_bottom)
	if controls.device_active:
		var gyro := Input.get_gyroscope()
		if OS.has_feature("ios"):
			gyro = MotionControls.ipad_screen_vector(gyro)
		look.sample_gravity(gravity, gyro, controls.opposite_bottom, delta)
	elif not OS.has_feature("mobile"):
		var elevation := float(Input.is_physical_key_pressed(KEY_I)) - float(Input.is_physical_key_pressed(KEY_K))
		look.sample_desktop(controls.steering, elevation, delta)
	if not paused:
		metro_camera.update(delta, cab_view)
		_update_camera()
		_sync_zoom_hud()
	_update_rail_audio(delta)


func _update_rail_audio(delta: float, immediate := false) -> void:
	var in_cab := _cab_active()
	if metro_atmosphere != null:
		metro_atmosphere.update(delta, camera.global_position, network, speed_mps, not paused, immediate, in_cab)
		crossings.enclosure = metro_atmosphere.enclosure
		stock.update_audio(speed_mps, not paused, metro_atmosphere.enclosure, metro_atmosphere.consist_coverage, _braking, in_cab, delta)
	else:
		stock.update_audio(speed_mps, not paused, 0.0, 0.0, _braking, in_cab, delta)


func _sync_train(earned: int = 0) -> void:
	stock.update_pose(network, speed_mps)
	var points := network.upcoming(reverse)
	var next := network.next_station(reverse, _departed_station_id)
	if landscape != null:
		landscape.update_points(network, points.get("id", -1))
		landscape.update_stop_lines(network, reverse)
	hud.set_status(speed_mps * 3.6, reverse, network.edge_at(), points, network.pose_at(), next)
	hud.set_direction_controls(_can_switch_ends(), not shuttle_id.is_empty())
	_update_service(earned)


func _refresh_chase() -> void:
	var offset := CHASE_OFFSET_EXPRESS if stock.cars.size() == 4 else CHASE_OFFSET_LOCAL
	var bounds := AABB() if network.is_single_line else landscape.camera_bounds
	metro_camera.sample_clearance(network, camera, stock, reverse, chase_zoom, offset, bounds)


func _cab_active() -> bool:
	return metro_camera.effective_cab


func _update_camera() -> void:
	var leading := stock.tail_car.global_transform if reverse else stock.locomotive.global_transform
	var express := stock.cars.size() == 4
	var in_cab := _cab_active()
	var eye: Vector3
	var sight: Vector3
	if in_cab:
		var cab_eye := Stock.OBSERVATION_EYE if reverse else Stock.CAB_EYE
		if express:
			cab_eye = Vector3(-0.45, 2.91, 6.16 if reverse else -6.16)
		eye = leading * cab_eye
		sight = (leading.basis.z if reverse else -leading.basis.z) + Vector3.DOWN * 0.055
	else:
		var trailing := stock.locomotive.global_transform if reverse else stock.tail_car.global_transform
		eye = metro_camera.chase_position
		var focus := trailing.origin.lerp(leading.origin, 0.5) + Vector3.UP * 2.0
		sight = focus - eye
	var base := Basis.looking_at(sight.normalized(), Vector3.UP)
	var limited := in_cab and metro_camera.constrained
	var yaw := clampf(look.yaw, -0.56, 0.56) if limited else look.yaw
	var pitch := clampf(look.pitch, -0.32, 0.24) if limited else look.pitch
	base = base.rotated(Vector3.UP, -yaw)
	base = base.rotated(base.x, pitch)
	camera.global_transform = Transform3D(base.rotated(base.z, controls.visual_roll), eye)
	camera.fov = 73.0 if in_cab else 60.0
	hud.set_view(in_cab, metro_camera.constrained)


func _throw_points() -> void:
	if paused or not shuttle_id.is_empty():
		return
	network.throw_points(reverse)
	stock.clack_points()
	_sync_train()


func _can_switch_ends() -> bool:
	if network.is_single_line and service.phase != Service.Phase.CLOSED:
		return false
	return speed_mps == 0.0 and (shuttle_id.is_empty() or minf(network.remaining_to_terminal(false), network.remaining_to_terminal(true)) <= PLATFORM_STOP_LIMIT)


func _switch_ends() -> void:
	if paused or hud.map_open:
		return
	if not _can_switch_ends():
		if network.is_single_line and service.phase != Service.Phase.CLOSED:
			hud.toast("CLOSE DOORS")
		else:
			hud.toast("STOP TO CHANGE ENDS" if speed_mps != 0.0 else "TERMINAL ONLY")
		return
	service_reversed = not service_reversed
	reverse = service_reversed
	drive_notch = 0
	_departed_station_id = ""
	_sync_train()
	_refresh_chase()
	metro_camera.update(0.0, cab_view, true)
	_update_camera()
	hud.toast("REVERSE DIRECTION" if service_reversed else "FORWARD DIRECTION")


func _horn() -> void:
	if not paused:
		stock.ring_horn()


func _change_view() -> void:
	if not paused and not metro_camera.constrained:
		cab_view = not cab_view
		_pinch_contacts.clear()
		_refresh_chase()
		metro_camera.update(0.0, cab_view, true)
		_sync_zoom_hud()
		_sync_train()
		_update_camera()


func _step_chase_zoom(direction: int) -> void:
	if paused or _cab_active():
		return
	_set_chase_zoom(chase_zoom * pow(CHASE_ZOOM_STEP, float(direction)))


func _set_chase_zoom(value: float) -> void:
	chase_zoom = clampf(value, CHASE_ZOOM_MIN, CHASE_ZOOM_MAX)
	_refresh_chase()
	metro_camera.update(0.0, cab_view)
	_sync_zoom_hud()
	_update_camera()


func _sync_zoom_hud() -> void:
	if hud != null:
		hud.set_chase_zoom(not _cab_active(), chase_zoom > CHASE_ZOOM_MIN + 0.001, chase_zoom < CHASE_ZOOM_MAX - 0.001)


func _pause() -> void:
	set_paused(not paused)


func set_paused(value: bool) -> void:
	paused = value
	if paused:
		_pinch_contacts.clear()
		if hud.map_open:
			hud.toggle_map()
	if landscape != null:
		landscape.set_active(not paused)
		crossings.set_active(not paused)
	hud.set_paused(paused)
	_update_rail_audio(0.0)


func _restart() -> void:
	network.reset()
	speed_mps = 0.0
	drive_notch = 0
	_braking = false
	_departed_station_id = ""
	chase_zoom = CHASE_ZOOM_DEFAULT
	_pinch_contacts.clear()
	var route_stations: Array[String] = []
	if not shuttle_id.is_empty():
		route_stations = network.shuttle_station_ids(shuttle_id)
	service.reset(network.stations, route_stations)
	stock.set_doors_open(false)
	stock.reset_pose(network)
	service_reversed = start_reverse
	reverse = service_reversed
	controls.sample(0.0)
	look.center()
	_sync_train()
	_refresh_chase()
	metro_camera.update(0.0, cab_view, true)
	_update_camera()
	paused = false
	_update_rail_audio(0.0, true)
	if crossings != null:
		crossings.listener_position = camera.global_position
		crossings.reset(network)
	set_paused(false)
	_sync_zoom_hud()


func select_train(new_train_id: int) -> void:
	if stock != null and new_train_id == train_id:
		return
	var spec := Stock.train_spec(new_train_id)
	if stock != null:
		remove_child(stock)
		stock.queue_free()
	train_id = new_train_id
	_train_spec = spec
	network.set_consist_extents(_train_spec.rear_extent, _train_spec.front_extent)
	stock = Stock.new()
	stock.name = _train_spec.key.to_pascal_case()
	stock.train_id = train_id
	add_child(stock)
	stock.build()
	if hud == null:
		return
	stock.set_doors_open(service.phase != Service.Phase.CLOSED)
	stock.update_audio(speed_mps, not paused, metro_atmosphere.enclosure, metro_atmosphere.consist_coverage, _braking, _cab_active())
	hud.set_train(train_id)
	_sync_train()
	_refresh_chase()
	metro_camera.update(0.0, cab_view, true)
	_update_camera()
	hud.toast(_train_spec.name.to_upper())


func _centre_view() -> void:
	look.center()
	_update_camera()
	hud.toast("VIEW CENTRED")


func _input(event: InputEvent) -> void:
	if paused or hud.map_open or _cab_active():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			var factor: float = event.factor if event.factor > 0.0 else 1.0
			_set_chase_zoom(chase_zoom * pow(CHASE_ZOOM_WHEEL_FACTOR, direction * factor))
			get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture and event.factor > 0.0:
		_set_chase_zoom(chase_zoom / event.factor)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if hud.map_open:
		_pinch_contacts.clear()
		return
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.canceled or not event.pressed:
			_pinch_contacts.erase(event.index)
			return
		if not paused and not _cab_active() and _pinch_contacts.size() < 2:
			_pinch_contacts[event.index] = event.position
	elif event is InputEventScreenDrag and event.device != InputEvent.DEVICE_ID_EMULATION and _pinch_contacts.has(event.index):
		if not paused and not _cab_active() and _pinch_contacts.size() == 2:
			var fingers := _pinch_contacts.keys()
			var other: int = fingers[1] if fingers[0] == event.index else fingers[0]
			var anchor: Vector2 = _pinch_contacts[other]
			var old_span := maxf(1.0, _pinch_contacts[event.index].distance_to(anchor))
			var new_span := maxf(1.0, event.position.distance_to(anchor))
			_set_chase_zoom(chase_zoom * old_span / new_span)
			get_viewport().set_input_as_handled()
		_pinch_contacts[event.index] = event.position


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if hud.map_open or event.physical_keycode == KEY_M:
		if event.physical_keycode in [KEY_M, KEY_ESCAPE] and not paused:
			hud.toggle_map()
		get_viewport().set_input_as_handled()
		return
	match event.physical_keycode:
		KEY_W, KEY_UP: set_drive_notch(drive_notch + 1)
		KEY_S, KEY_DOWN: set_drive_notch(drive_notch - 1)
		KEY_X: set_drive_notch(0)
		KEY_O: _toggle_doors()
		KEY_F: _throw_points()
		KEY_V: _switch_ends()
		KEY_H, KEY_B: _horn()
		KEY_C: _change_view()
		KEY_EQUAL, KEY_KP_ADD: _step_chase_zoom(-1)
		KEY_MINUS, KEY_KP_SUBTRACT: _step_chase_zoom(1)
		KEY_ESCAPE, KEY_P: _pause()
		KEY_R: _restart()
		KEY_T: _centre_view()
		_: return
	get_viewport().set_input_as_handled()


func set_drive_notch(notch: int) -> void:
	if paused or service.phase != Service.Phase.CLOSED:
		return
	var minimum := -3 if shuttle_id.is_empty() else 0
	if notch > 0 and network.remaining_to_terminal(service_reversed) <= 0.001:
		hud.toast("CHANGE ENDS")
		return
	drive_notch = clampi(notch, minimum, 8)
	hud.set_drive_notch(drive_notch, _train_spec.notch_kph[drive_notch + 3])


func _platform_station() -> Network.Station:
	var location: Vector2 = network.location_at()
	for station in network.stations:
		if station.edge == int(location.x) and absf(station.stop_m - location.y) <= PLATFORM_STOP_LIMIT:
			return station
	return null


func _toggle_doors() -> void:
	if paused:
		return
	if service.phase != Service.Phase.CLOSED:
		var station_id := service.current_station_id
		if network.is_single_line and service.boarding_aligned:
			_departed_station_id = station_id
		var underground := not station_id.is_empty() and network.station_for_id(station_id).kind == "metro_underground"
		service.close()
		stock.set_doors_open(false)
		stock.play_door_sound(underground, false)
	elif speed_mps != 0.0:
		hud.toast("STOP TRAIN")
	else:
		var station: Network.Station = _platform_station()
		if station == null:
			hud.toast("AT PLATFORM ONLY")
			return
		var sill := Vector2(stock.door_sill.global_position.x, stock.door_sill.global_position.z)
		var mouth := _queue_mouth(station)
		service.open(station.id, sill.distance_to(Vector2(mouth.x, mouth.z)) <= BOARDING_ALIGN_DISTANCE)
		drive_notch = 0
		stock.set_doors_open(true)
		stock.play_door_sound(station.kind == "metro_underground", true)
	_sync_train()


func _update_service(earned: int = 0) -> void:
	hud.set_drive_notch(drive_notch, _train_spec.notch_kph[drive_notch + 3])
	var station: Network.Station = _platform_station()
	var station_text := ""
	if station != null:
		var station_name := AppLocale.t(station.label) if AppLocale.is_zh() else station.label.to_upper()
		var error := (station.stop_m - network.location_at().y) * (-1.0 if service_reversed else 1.0)
		station_text = "%s  %+.1f m" % [station_name, 0.0 if absf(error) < 0.05 else error]
	var status := ""
	match service.phase:
		Service.Phase.ALIGHTING: status = "ALIGHTING"
		Service.Phase.BOARDING: status = "BOARDING"
		Service.Phase.OPEN_IDLE:
			if not service.waiting_at(service.current_station_id).is_empty():
				status = "ALIGN DOOR" if not service.boarding_aligned else ("FULL" if service.onboard.size() == 6 else "")
	var groups: PackedStringArray = []
	for destination: Network.Station in network.stations:
		var count := 0
		var late := 0
		for passenger in service.onboard:
			if passenger.destination_id == destination.id:
				count += 1
				if service.elapsed >= passenger.deadline_at and passenger.locked_fare != 1:
					late += 1
		if count > 0:
			var dest_name := AppLocale.t(destination.label) if AppLocale.is_zh() else destination.label.to_upper()
			var late_text := (" · %d 逾時" % late if AppLocale.is_zh() else " · %d LATE" % late) if late > 0 else ""
			groups.append("%s %d%s" % [dest_name, count, late_text])
	hud.update_service(station_text, status, "\n".join(groups), service.fare_total, service.phase != Service.Phase.CLOSED, earned)
	_update_people()


func _update_people() -> void:
	var visible_ids := {}
	var door := stock.door_sill.global_position
	var android := OS.has_feature("android")
	for station in network.stations:
		var mouth := _queue_mouth(station)
		if android and mouth.distance_squared_to(door) > 300.0 * 300.0:
			continue
		var direction := _queue_direction(station)
		var queue = service.waiting_at(station.id)
		for index in queue.size():
			var passenger = queue[index]
			var at := mouth + direction * index * 0.95
			if service.phase == Service.Phase.BOARDING and service.current_passenger == passenger:
				at = at.lerp(door, service.transfer_progress)
			_show_person(passenger.id, at, door)
			visible_ids[passenger.id] = true
	if service.phase == Service.Phase.ALIGHTING and service.current_passenger != null:
		var passenger = service.current_passenger
		var destination := _alight_point(network.station_for_id(service.current_station_id))
		var at := door.lerp(destination, service.transfer_progress)
		_show_person(passenger.id, at, destination)
		visible_ids[passenger.id] = true
	for id in _people.keys():
		if not visible_ids.has(id):
			_people[id].queue_free()
			_people.erase(id)


func _queue_mouth(station: Network.Station) -> Vector3:
	return landscape.queue_mouth(station.id)


func _queue_direction(station: Network.Station) -> Vector3:
	return landscape.queue_direction(station.id)


func _alight_point(station: Network.Station) -> Vector3:
	return landscape.alight_point(station.id, stock.door_sill.global_position)


func _show_person(id: int, at: Vector3, facing: Vector3) -> void:
	if _passenger_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in [Vector4(0.0, 0.87, 0.0, 0.52), Vector4(0.0, 1.47, 0.0, 0.24), Vector4(-0.13, 0.30, 0.0, 0.16), Vector4(0.13, 0.30, 0.0, 0.16)]:
			var shape := CapsuleMesh.new()
			if OS.has_feature("android"):
				shape.radial_segments = 8
				shape.rings = 2
			shape.radius = part.w * 0.5
			shape.height = 0.65 if part.y < 1.0 else 0.32
			surface.append_from(shape, 0, Transform3D(Basis.IDENTITY, Vector3(part.x, part.y, part.z)))
		_passenger_mesh = surface.commit()
		for color: Color in [Color("c74224"), Color("235c68")]:
			var material := StandardMaterial3D.new()
			material.albedo_color = color
			_passenger_coats.append(material)
	if not _people.has(id):
		var person := MeshInstance3D.new()
		person.name = "Passenger%d" % id
		person.mesh = _passenger_mesh
		person.material_override = _passenger_coats[id % 2]
		add_child(person)
		_people[id] = person
	var person := _people[id]
	person.visible = true
	person.global_position = at
	var target := Vector3(facing.x, at.y, facing.z)
	if at.distance_to(target) > 0.001:
		person.look_at(target)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_pinch_contacts.clear()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(hud):
		set_paused(true)

extends Node3D

signal garage_requested

const Network = preload("res://scripts/alder_rail_network.gd")
const Landscape = preload("res://scripts/alder_rail_landscape.gd")
const Stock = preload("res://scripts/alder_rail_stock.gd")
const Crossings = preload("res://scripts/alder_rail_crossings.gd")
const Look = preload("res://scripts/alder_rail_look.gd")
const RailHud = preload("res://scripts/alder_rail_hud.gd")
const Service = preload("res://scripts/alder_rail_service.gd")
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
var network := Network.new()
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
var _train_spec: Dictionary
var _people: Dictionary[int, Node3D] = {}
var _pinch_contacts: Dictionary[int, Vector2] = {}


func _ready() -> void:
	landscape = Landscape.new()
	landscape.name = "Vale"
	add_child(landscape)
	landscape.build(network)
	crossings = Crossings.new()
	crossings.name = "LevelCrossings"
	add_child(crossings)
	crossings.build(network)
	select_train(train_id)
	camera = Camera3D.new()
	camera.name = "TrainCamera"
	camera.near = 0.07
	camera.far = 3200.0
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = RailHud.new()
	layer.add_child(hud)
	hud.setup(network, crossings.crossings)
	hud.set_train(train_id)
	hud.notch_requested.connect(set_drive_notch)
	hud.door_requested.connect(_toggle_doors)
	hud.points_requested.connect(_throw_points)
	hud.horn_requested.connect(_horn)
	hud.view_requested.connect(_change_view)
	hud.zoom_in_requested.connect(_step_chase_zoom.bind(-1))
	hud.zoom_out_requested.connect(_step_chase_zoom.bind(1))
	hud.pause_requested.connect(_pause)
	hud.restart_requested.connect(_restart)
	hud.center_requested.connect(_centre_view)
	hud.train_requested.connect(select_train)
	hud.garage_requested.connect(func() -> void: garage_requested.emit())
	_restart()
	hud.toast("TILT TO LOOK   ·   POINTS SET YOUR ROUTE" if OS.has_feature("mobile") else "A / D   LOOK   ·   F   SWITCH POINTS")


func _physics_process(delta: float) -> void:
	if paused:
		return
	var previous := speed_mps
	var previous_reverse := reverse
	var target: float = _train_spec.notch_kph[drive_notch + 3] / 3.6
	var deceleration: float = _train_spec.decel
	if service.phase != Service.Phase.CLOSED:
		speed_mps = 0.0
		drive_notch = 0
	elif controls.brake > 0.0:
		speed_mps = move_toward(speed_mps, 0.0, controls.brake * _train_spec.brake * delta)
	elif target != 0.0 and reverse != (target < 0.0) and speed_mps > 0.0:
		speed_mps = move_toward(speed_mps, 0.0, deceleration * delta)
	else:
		if target != 0.0:
			reverse = target < 0.0
		var rate: float = _train_spec.accel if absf(target) > speed_mps else deceleration
		speed_mps = move_toward(speed_mps, absf(target), rate * delta)
	var distance := (speed_mps + previous) * 0.5 * delta
	if distance > 0.0:
		var travel_reverse := previous_reverse if previous > 0.0 else reverse
		network.move_train(-distance if travel_reverse else distance)
	var earned := service.advance(delta)
	_sync_train(earned)
	crossings.listener_position = camera.global_position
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
	_update_camera()
	stock.update_audio(speed_mps, not paused)


func _sync_train(earned: int = 0) -> void:
	stock.update_pose(network, speed_mps)
	var next := network.upcoming(reverse)
	landscape.update_points(network, next.id)
	hud.set_status(speed_mps * 3.6, reverse, network.edge_at(), next, network.pose_at(), cab_view)
	_update_service(earned)
	_update_camera()


func _update_camera() -> void:
	var leading := stock.tail_car.global_transform if reverse else stock.locomotive.global_transform
	var express := stock.cars.size() == 4
	var eye: Vector3
	var sight: Vector3
	if cab_view:
		var cab_eye := Stock.OBSERVATION_EYE if reverse else Stock.CAB_EYE
		if express:
			cab_eye = Vector3(-0.45, 2.91, 6.16 if reverse else -6.16)
		eye = leading * cab_eye
		sight = (leading.basis.z if reverse else -leading.basis.z) + Vector3.DOWN * 0.055
	else:
		var trailing := stock.locomotive.global_transform if reverse else stock.tail_car.global_transform
		var offset := CHASE_OFFSET_EXPRESS if express else CHASE_OFFSET_LOCAL
		var chase := Vector3(offset.x, offset.y, -offset.z if reverse else offset.z) * chase_zoom
		eye = trailing * chase
		var focus := trailing.origin.lerp(leading.origin, 0.5) + Vector3.UP
		sight = focus - eye
	var base := Basis.looking_at(sight.normalized(), Vector3.UP)
	base = base.rotated(Vector3.UP, -look.yaw)
	base = base.rotated(base.x, look.pitch)
	camera.global_transform = Transform3D(base.rotated(base.z, controls.visual_roll), eye)
	camera.fov = 73.0 if cab_view else 60.0


func _throw_points() -> void:
	if paused:
		return
	network.throw_points(reverse)
	stock.clack_points()
	_sync_train()


func _horn() -> void:
	if not paused:
		stock.ring_horn()


func _change_view() -> void:
	if not paused:
		cab_view = not cab_view
		_pinch_contacts.clear()
		_sync_zoom_hud()
		_sync_train()


func _step_chase_zoom(direction: int) -> void:
	if paused or cab_view:
		return
	_set_chase_zoom(chase_zoom * pow(CHASE_ZOOM_STEP, float(direction)))


func _set_chase_zoom(value: float) -> void:
	chase_zoom = clampf(value, CHASE_ZOOM_MIN, CHASE_ZOOM_MAX)
	_sync_zoom_hud()
	_update_camera()


func _sync_zoom_hud() -> void:
	if hud != null:
		hud.set_chase_zoom(not cab_view, chase_zoom > CHASE_ZOOM_MIN + 0.001, chase_zoom < CHASE_ZOOM_MAX - 0.001)


func _pause() -> void:
	set_paused(not paused)


func set_paused(value: bool) -> void:
	paused = value
	if paused:
		_pinch_contacts.clear()
	landscape.set_active(not paused)
	crossings.set_active(not paused)
	hud.set_paused(paused)
	stock.update_audio(speed_mps, not paused)


func _restart() -> void:
	network.reset()
	speed_mps = 0.0
	drive_notch = 0
	chase_zoom = CHASE_ZOOM_DEFAULT
	_pinch_contacts.clear()
	service.reset(network.stations)
	stock.set_doors_open(false)
	reverse = false
	set_paused(false)
	controls.sample(0.0)
	look.center()
	_sync_zoom_hud()
	_sync_train()
	crossings.listener_position = camera.global_position
	crossings.reset(network)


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
	stock.update_audio(speed_mps, not paused)
	hud.set_train(train_id)
	_sync_train()
	hud.toast(_train_spec.name.to_upper())


func _centre_view() -> void:
	look.center()
	_update_camera()
	hud.toast("VIEW CENTRED")


func _input(event: InputEvent) -> void:
	if paused or cab_view:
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
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.canceled or not event.pressed:
			_pinch_contacts.erase(event.index)
			return
		if not paused and not cab_view and _pinch_contacts.size() < 2:
			_pinch_contacts[event.index] = event.position
	elif event is InputEventScreenDrag and event.device != InputEvent.DEVICE_ID_EMULATION and _pinch_contacts.has(event.index):
		if not paused and not cab_view and _pinch_contacts.size() == 2:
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
	match event.physical_keycode:
		KEY_W, KEY_UP: set_drive_notch(drive_notch + 1)
		KEY_S, KEY_DOWN: set_drive_notch(drive_notch - 1)
		KEY_X: set_drive_notch(0)
		KEY_O: _toggle_doors()
		KEY_F: _throw_points()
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
	drive_notch = clampi(notch, -3, 8)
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
		service.close()
		stock.set_doors_open(false)
	elif speed_mps != 0.0:
		hud.toast("STOP TRAIN")
	else:
		var station: Network.Station = _platform_station()
		if station == null:
			hud.toast("AT PLATFORM ONLY")
			return
		var sill := Vector2(stock.door_sill.global_position.x, stock.door_sill.global_position.z)
		var mouth: Vector3 = landscape.queue_mouth(station.id)
		service.open(station.id, sill.distance_to(Vector2(mouth.x, mouth.z)) <= BOARDING_ALIGN_DISTANCE)
		drive_notch = 0
		stock.set_doors_open(true)
	_update_service()


func _update_service(earned: int = 0) -> void:
	hud.set_drive_notch(drive_notch, _train_spec.notch_kph[drive_notch + 3])
	var station: Network.Station = _platform_station()
	var station_text := ""
	if station != null:
		var station_name := AppLocale.t(station.label) if AppLocale.is_zh() else station.label.to_upper()
		station_text = "%s  %+.1f m" % [station_name, station.stop_m - network.location_at().y]
	else:
		var next: Dictionary = network.next_station(reverse)
		for candidate in network.stations:
			if candidate.id == next.station_id:
				var candidate_name := AppLocale.t(candidate.label) if AppLocale.is_zh() else candidate.label.to_upper()
				station_text = "%s  %d m" % [candidate_name, roundi(next.distance_m)]
	var status := ""
	match service.phase:
		Service.Phase.ALIGHTING: status = "ALIGHTING"
		Service.Phase.BOARDING: status = "BOARDING"
		Service.Phase.OPEN_IDLE:
			if not service.waiting_at(service.current_station_id).is_empty():
				status = "ALIGN DOOR" if not service.boarding_aligned else ("FULL" if service.onboard.size() == 6 else "")
	var groups: PackedStringArray = []
	for destination in network.stations:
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
	for station in network.stations:
		var queue = service.waiting_at(station.id)
		for index in queue.size():
			var passenger = queue[index]
			var at: Vector3 = landscape.queue_mouth(station.id) + landscape.queue_direction(station.id) * index * 0.95
			if service.phase == Service.Phase.BOARDING and service.current_passenger == passenger:
				at = at.lerp(stock.door_sill.global_position, service.transfer_progress)
			_show_person(passenger.id, at, stock.door_sill.global_position)
			visible_ids[passenger.id] = true
	if service.phase == Service.Phase.ALIGHTING and service.current_passenger != null:
		var passenger = service.current_passenger
		var destination := Vector3.ZERO
		for station in network.stations:
			if station.id == service.current_station_id:
				var frame: Transform3D = network.edge_frame(station.edge, station.stop_m)
				var local_door := frame.affine_inverse() * stock.door_sill.global_position
				destination = frame * Vector3(6.6, 0.30, local_door.z - 1.2)
		var at := stock.door_sill.global_position.lerp(destination, service.transfer_progress)
		_show_person(passenger.id, at, destination)
		visible_ids[passenger.id] = true
	for id in _people.keys():
		if not visible_ids.has(id):
			_people[id].queue_free()
			_people.erase(id)


func _show_person(id: int, at: Vector3, facing: Vector3) -> void:
	if not _people.has(id):
		var person := Node3D.new()
		person.name = "Passenger%d" % id
		add_child(person)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("c74224") if id % 2 == 0 else Color("235c68")
		for part in [Vector4(0.0, 0.87, 0.0, 0.52), Vector4(0.0, 1.47, 0.0, 0.24), Vector4(-0.13, 0.30, 0.0, 0.16), Vector4(0.13, 0.30, 0.0, 0.16)]:
			var mesh := MeshInstance3D.new()
			var shape := CapsuleMesh.new()
			shape.radius = part.w * 0.5
			shape.height = 0.65 if part.y < 1.0 else 0.32
			mesh.mesh = shape
			mesh.material_override = material
			mesh.position = Vector3(part.x, part.y, part.z)
			person.add_child(mesh)
		_people[id] = person
	var person: Node3D = _people[id]
	person.visible = true
	person.global_position = at
	var target := Vector3(facing.x, at.y, facing.z)
	if at.distance_to(target) > 0.001:
		person.look_at(target)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(hud):
		set_paused(true)

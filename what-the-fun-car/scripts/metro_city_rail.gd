extends "res://scripts/alder_railway.gd"

const Layout := preload("res://scripts/metro_city_layout.gd")
const ENTRY_STATION := "central_terminal"
const LINE_NAME := "Metro City Elevated"
const AUTOMATIC_SPEED := 16.0
const AUTOMATIC_DWELL := 2.4

var _automatic_dwell := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	var line := Curve3D.new()
	line.add_point(Vector3(Layout.VIADUCT_WEST, Layout.TRACK_Y, Layout.VIADUCT_Z))
	line.add_point(Vector3(Layout.VIADUCT_EAST, Layout.TRACK_Y, Layout.VIADUCT_Z))
	var stations: Array[Network.Station] = []
	for index in Layout.RAIL_STATIONS.size():
		var row: Array = Layout.RAIL_STATIONS[index]
		var destinations: Array[String] = []
		if index + 1 < Layout.RAIL_STATIONS.size():
			destinations.append(Layout.RAIL_STATIONS[index + 1][0])
		if index > 0:
			destinations.append(Layout.RAIL_STATIONS[index - 1][0])
		var metres := float(row[2]) + Layout.TRAIN_STOP_OFFSET - Layout.VIADUCT_WEST
		stations.append(Network.Station.new(row[0], row[1], 0, metres, destinations, destinations, "elevated"))
	network = Network.new(line, stations, LINE_NAME)
	start_station_id = ENTRY_STATION
	shuttle_id = network.shuttle_id
	network.configure(start_station_id, shuttle_id)
	select_train(Stock.TrainId.METRO_EMU3000)
	stock.name = "ElevatedMetroTrain"
	reset_automatic()


func is_player_driving() -> bool:
	return hud != null


func take_over(input_controls: MotionControls) -> void:
	assert(not is_player_driving())
	controls = input_controls
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cab_view = false
	_build_cab()
	_restart()


func _restart() -> void:
	super._restart()
	get_parent().actors.refresh_traffic(camera.global_position)


func return_to_road() -> void:
	assert(is_player_driving())
	process_mode = Node.PROCESS_MODE_DISABLED
	service.close()
	stock.set_doors_open(false)
	stock.update_audio(0.0, false)
	for person in _people.values():
		person.hide()
		person.queue_free()
	_people.clear()
	remove_child(_cab_layer)
	_cab_layer.queue_free()
	remove_child(camera)
	camera.queue_free()
	hud = null
	camera = null
	_cab_layer = null
	controls = null
	_automatic_dwell = AUTOMATIC_DWELL if speed_mps == 0.0 and _platform_station() != null else 0.0


func reset_automatic() -> void:
	assert(not is_player_driving())
	network.reset()
	_departed_station_id = ""
	network.move_train(-110.0)
	speed_mps = AUTOMATIC_SPEED
	reverse = false
	_automatic_dwell = 0.0
	stock.reset_pose(network)
	stock.update_audio(0.0, false)


func step_automatic(delta: float) -> void:
	if is_player_driving():
		return
	if _automatic_dwell > 0.0:
		_automatic_dwell = maxf(0.0, _automatic_dwell - delta)
		return
	var next := network.next_station(reverse, _departed_station_id)
	if next.is_empty():
		reverse = not reverse
		_departed_station_id = ""
		next = network.next_station(reverse)
	var remaining: float = next.distance_m
	var deceleration: float = _train_spec.decel
	var target := minf(AUTOMATIC_SPEED, sqrt(2.0 * remaining * deceleration))
	var rate: float = _train_spec.accel if target > speed_mps else deceleration
	var previous := speed_mps
	speed_mps = move_toward(speed_mps, target, rate * delta)
	var travel := (previous + speed_mps) * 0.5 * delta
	if travel >= remaining - 0.001:
		travel = remaining
		speed_mps = 0.0
		_automatic_dwell = AUTOMATIC_DWELL
	network.move_train(-travel if reverse else travel)
	stock.update_pose(network, speed_mps)


func _queue_mouth(station: Network.Station) -> Vector3:
	var frame := network.edge_frame(station.edge, station.stop_m)
	return frame * Vector3(Layout.PLATFORM_EDGE + 0.8, Layout.PLATFORM_HEIGHT, Stock.SERVICE_DOOR_SILL.z - Stock.COACH_OFFSET)


func _queue_direction(station: Network.Station) -> Vector3:
	return network.edge_frame(station.edge, station.stop_m).basis.z


func _alight_point(station: Network.Station) -> Vector3:
	var frame := network.edge_frame(station.edge, station.stop_m)
	var door := frame.affine_inverse() * stock.door_sill.global_position
	return frame * Vector3(Layout.PLATFORM_EDGE + 3.0, Layout.PLATFORM_HEIGHT, door.z - 1.2)

extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const TITLE := "Metro Witness Escort"
const VARIANTS := [
	[Vector2(-180.4, 416.0), Vector2.LEFT, "Old Town Alleys"],
	[Vector2(106.3447, 431.4509), Vector2(0.962309, -0.271957), "Midtown Strip"],
	[Vector2(-454.0, -89.4), Vector2.DOWN, "Civic Circle"],
	[Vector2(203.5841, 219.1949), Vector2(-0.990697, 0.136085), "Harborfront"],
]
const STATION_NAME := "Metro Police Station"
const BAY_SIZE := Vector2(11.0, 17.0)
const BAY_HEIGHT := 0.10
const STOP_SPEED_KPH := 2.0
const BOARD_START := 1.32
const OFFICERS_ABOARD := 2.65
const WALK_SPEED := 4.2
const STATION_COLOR := Color("75d9fd")

enum Phase { CALL_SITE, RESPONSE, TRANSPORT, HANDOFF, COMPLETE }

var _call_bay: Node3D
var _station_bay: Node3D
var _officers: Array[Dictionary] = []
var _witness: Dictionary
var _flash: MeshInstance3D
var _flash_count := 0
var _elapsed := 0.0
var _walk_time := 0.0
var _walk_from := Vector3.ZERO
var _walk_to := Vector3.ZERO
var _red_stop := Vector2.INF
var city_rules := false
var _warning := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Layout.SPAWN)


static func station_pose() -> Transform3D:
	var station_road := Roads.edge_by_id("arts_hub__liberty_e")
	var station_access := Roads.sample_edge(station_road, 52.0)
	var station_direction: Vector2 = -station_access.right
	var station_point: Vector2 = station_access.pos + station_direction * (station_road.width * 0.5 + 10.0)
	var station_basis := Basis.looking_at(Vector3(station_direction.x, 0.0, station_direction.y))
	return Transform3D(station_basis, Vector3(station_point.x, BAY_HEIGHT, station_point.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var site: Array = VARIANTS[shift_seed % VARIANTS.size()]
	var call_point: Vector2 = site[0]
	var call_direction: Vector2 = site[1]
	var call_basis := Basis.looking_at(Vector3(call_direction.x, 0.0, call_direction.y))
	_call_bay = make_bay_at(Transform3D(call_basis, Vector3(call_point.x, BAY_HEIGHT, call_point.y)), "", BAY_SIZE)
	_station_bay = make_bay_at(station_pose(), AppLocale.t(STATION_NAME), BAY_SIZE)
	_station_bay.hide()
	var city := track as City
	var trousers := _material(Color("203448"))
	var uniform := _material(Color("2f6897"))
	var skin := _material(Color("ba8166"))
	for index in 2:
		var officer := city.actors.make_pedestrian_figure(self, "PatrolOfficer%d" % (index + 1), trousers, uniform, skin, trousers)
		officer.node.hide()
		_officers.append(officer)
	var liaison := city.actors.make_pedestrian_figure(_station_bay, "StationOfficer", trousers, uniform, skin, trousers)
	liaison.node.position = Vector3(4.8, 0.0, 0.6)
	liaison.node.rotation.y = PI * 0.5
	_witness = city.actors.make_pedestrian_figure(self, "Witness", trousers, _material(Color("d89a4a")), skin, trousers)
	_witness.node.global_position = _call_bay.to_global(Vector3(4.9, 0.0, 0.5))
	var burst_color := Color("fff3b3")
	_flash = BAY_PARTS.block(_officers[0].right_arm, Vector3(0.0, -0.39, -0.21), Vector3(0.28, 0.25, 0.28), burst_color)
	var glow := _material(burst_color)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.material_override = glow
	_flash.rotation.z = PI * 0.25
	_flash.hide()
	wants_siren = true
	_guide_to(_call_bay, site[2], "Respond to the call", "DEPLOY OFFICERS", LINE_COLOR)
	detail = "Stop in the marked bay"


func operate(car: ArcadeCar) -> void:
	if park_lock or completed or not _parked(car):
		return
	park_lock = true
	wants_siren = false
	action_label = ""
	_elapsed = 0.0
	var witness: Node3D = _witness.node
	if stage == Phase.CALL_SITE:
		stage = Phase.RESPONSE
		var side := -1.0 if car.to_local(witness.global_position).x < 0.0 else 1.0
		_walk_from = witness.global_position
		_walk_to = _door(car, side, 0.46, _call_bay.global_position.y)
		detail = "Officers responding"
		for officer in _officers:
			officer.node.show()
	else:
		stage = Phase.HANDOFF
		_walk_from = _door(car, 1.0, 0.46, _station_bay.global_position.y)
		_walk_to = _station_bay.to_global(Vector3(4.0, 0.0, 0.6))
		witness.global_position = _walk_from
		witness.show()
		detail = "Handing off the witness"
	_walk_time = maxf(_walk_from.distance_to(_walk_to) / WALK_SPEED, 0.65)


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	_elapsed += delta
	match stage:
		Phase.CALL_SITE:
			detail = "Ready to deploy officers" if _parked(car) else "Stop in the marked bay"
		Phase.RESPONSE:
			_advance_response(car)
		Phase.TRANSPORT:
			_warning = maxf(0.0, _warning - delta)
			detail = _escort_detail(car)
		Phase.HANDOFF:
			var progress := clampf(_elapsed / _walk_time, 0.0, 1.0)
			_walk(_witness, _walk_from, _walk_to, progress)
			if progress == 1.0:
				stage = Phase.COMPLETE
				park_lock = false
				work_done = 1
				completed = true
				objective = "Witness handed over"
				detail = ""


func register_red_light() -> void:
	if stage == Phase.TRANSPORT:
		quality += 1.0
		_warning = 2.0


func _escort_detail(car: ArcadeCar) -> String:
	if _parked(car):
		return "Ready to hand off the witness"
	if _warning > 0.0:
		return "Red light crossed"
	if car.global_position.distance_squared_to(_station_bay.global_position) < 18.0 * 18.0:
		return "Stop in the marked bay"
	if city_rules:
		return "Obey the traffic lights"
	var point := Vector2(car.global_position.x, car.global_position.z)
	var heading := -Vector2(car.global_basis.z.x, car.global_basis.z.z)
	var actors := (_track as City).actors
	for intersection in Roads.signal_intersections():
		if point.distance_squared_to(intersection.pos) > 80.0 * 80.0:
			continue
		for approach: Dictionary in intersection.approaches:
			var distance := Roads.stop_line_distance(approach, point, heading)
			if distance < -3.0 or distance > 50.0:
				continue
			var color := actors.signal_state(intersection.signal_group, approach.axis)
			if distance < 0.0:
				if _red_stop == approach.stop_pos and color == City.CityActors.SignalColor.RED:
					register_red_light()
					_red_stop = Vector2.INF
					return "Red light crossed"
				continue
			var phase := actors.signal_phase(intersection.signal_group, approach.axis)
			if color == City.CityActors.SignalColor.RED:
				_red_stop = approach.stop_pos
				return AppLocale.t("Red · green in %d s") % ceili(City.CityActors.CYCLE_SECONDS - phase)
			_red_stop = Vector2.INF
			if color == City.CityActors.SignalColor.AMBER:
				return "Amber · slow down"
			return AppLocale.t("Green · %d s left") % ceili(City.CityActors.GREEN_SECONDS - phase)
	_red_stop = Vector2.INF
	return "Obey the traffic lights"


func _advance_response(car: ArcadeCar) -> void:
	var returning := _elapsed >= BOARD_START
	for index in _officers.size():
		var officer := _officers[index]
		var side := -1.0 if index == 0 else 1.0
		var door := _door(car, side, -0.48, _call_bay.global_position.y)
		var position := door + car.global_basis.x * side * 1.45 - car.global_basis.z * 0.6
		if returning:
			_walk(officer, position, door, clampf(inverse_lerp(BOARD_START, OFFICERS_ABOARD, _elapsed), 0.0, 1.0))
		else:
			_walk(officer, door, position, clampf(_elapsed / 0.65, 0.0, 1.0))
		if _elapsed >= OFFICERS_ABOARD:
			officer.node.hide()
	var burst := int(_elapsed >= 0.80) + int(_elapsed >= 1.04)
	if burst > _flash_count:
		_flash_count = burst
		play_tool("patrol_pop")
	_flash.visible = (_elapsed >= 0.80 and _elapsed < 0.88) or (_elapsed >= 1.04 and _elapsed < 1.12)
	if _flash.visible:
		_officers[0].right_arm.rotation.x = -PI * 0.45
	if not returning:
		return
	detail = "Witness boarding"
	var progress := clampf((_elapsed - BOARD_START) / _walk_time, 0.0, 1.0)
	_walk(_witness, _walk_from, _walk_to, progress)
	_witness.node.visible = progress < 1.0
	if progress == 1.0 and _elapsed >= OFFICERS_ABOARD:
		stage = Phase.TRANSPORT
		park_lock = false
		_call_bay.hide()
		_station_bay.show()
		_guide_to(_station_bay, STATION_NAME, "Drive to the police station", "HAND OFF WITNESS", STATION_COLOR)
		detail = "Obey the traffic lights"


func _walk(figure: Dictionary, from: Vector3, to: Vector3, progress: float) -> void:
	var person: Node3D = figure.node
	var stride := sin(progress * TAU * 2.0)
	person.global_position = from.lerp(to, progress) + Vector3.UP * (0.055 * absf(stride))
	person.rotation.y = atan2(from.x - to.x, from.z - to.z)
	figure.left_leg.rotation.x = stride * 0.58
	figure.right_leg.rotation.x = -stride * 0.58
	figure.left_arm.rotation.x = -stride * 0.39
	figure.right_arm.rotation.x = stride * 0.39


func _door(car: ArcadeCar, side: float, depth: float, height: float) -> Vector3:
	var point := car.to_global(Vector3(side * 1.12, 0.0, depth))
	point.y = height
	return point


func _parked(car: ArcadeCar) -> bool:
	var bay := _call_bay if stage == Phase.CALL_SITE else _station_bay
	var point := bay.to_local(car.global_position)
	return car.grounded and car.speed_kph <= STOP_SPEED_KPH and absf(point.y) <= 1.2 \
		and Rect2(-BAY_SIZE * 0.5, BAY_SIZE).has_point(Vector2(point.x, point.z))


func _guide_to(bay: Node3D, label: String, instruction: String, action: String, color: Color) -> void:
	set_target(bay, instruction, action)
	var point := Vector2(target_position.x, target_position.z)
	var frame := Transform2D(Vector2(bay.basis.x.x, bay.basis.x.z), Vector2(bay.basis.z.x, bay.basis.z.z), point)
	(_track as City).set_activity_destination(point, label, color, [], frame * Rect2(-BAY_SIZE * 0.5, BAY_SIZE), BAY_HEIGHT)


func _material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	return result


func describe_work() -> String:
	if stage == Phase.COMPLETE:
		return "Witness handed over"
	return "Witness aboard" if stage >= Phase.TRANSPORT else "Awaiting witness"


func describe_quality(value: float) -> String:
	return "Red lights run  ·  %d" % roundi(value) if stage >= Phase.TRANSPORT else ""

extends "res://scripts/port_alder.gd"

const Roads = preload("res://scripts/metro_city_roads.gd")
const CityLayout = preload("res://scripts/metro_city_layout.gd")
const CityScenery = preload("res://scripts/metro_city_scenery.gd")
const CityActors = preload("res://scripts/metro_city_actors.gd")
const CityEvents = preload("res://scripts/metro_city_events.gd")
const PoliceStation = preload("res://scripts/metro_police_station.gd")
const CityRail = preload("res://scripts/metro_city_rail.gd")
const Guidance = preload("res://scripts/metro_city_guidance.gd")
const Transit = preload("res://scripts/metro_city_transit.gd")

const LOOKOUT_RADIUS := 13.0
const FREE_ROUTE_COLOR := Color("ffd38a")
const BUS_ROUTE_COLOR := Color("28d8c8")
const BUS_DROPOFF_COLOR := Color("ff9967")
const BUS_RUSH_COLOR := Color("ffd477")
const TAXI_VACANT_COLOR := Color("f8c23a")
const TAXI_CARRYING_COLOR := Color("ff7e47")
const REPAIR_ROUTE_COLOR := Color("ffb44c")
const BUS_STOP_ABBREVIATIONS := {
	"midtown_plaza": "MID", "financial_core": "FIN", "civic_circle": "CIVIC",
	"uptown_park": "UPT", "central_terminal": "CENT", "arts_museum": "ARTS",
	"harbor_pier": "PIER", "old_town_market": "OLD",
}
const ROUTE_RECALC_INTERVAL := 0.25
const OFF_ROUTE_DISTANCE := 14.0
const BUS_ROUTE_REVERSE_ALIGNMENT := -0.65
const LANDMARK_ARRIVAL_RADIUS := 18.0
const OCCLUSION_STATE := &"_wtfc_metro_occlusion_state"

var actors: CityActors
var events: CityEvents
var police_station: PoliceStation
var elevated_rail: CityRail
var guidance: Guidance
var bus_service: Transit.BusService
var taxi_service: Transit.TaxiService
var active_service_mode := "free"
var route_assist_enabled := true
var free_landmark_index := -1
var active_route: Dictionary
var nav_target_name := ""
var nav_target_pos := Vector2.ZERO
var nav_color := FREE_ROUTE_COLOR
var nav_bus_only := false
var nav_arrived := false
var nav_mode_button_label := "DEST"
var repair_navigation_active := false
var bucket_lamp_work := false
var bucket_lamps: Array[MeshInstance3D] = []
var _activity_destination := false
var _activity_area := Rect2()
var _activity_surface_height := 0.0
var _activity_before_repair: Dictionary
var _nav_recalc_remaining := 0.0
var _nav_poi_markers: Array[Dictionary] = []
var _taxi_pos := Vector2(CityLayout.SPAWN.x, CityLayout.SPAWN.z)
var _contributes_occlusion := false
var _localized_signs: Dictionary[Label3D, String]


func _enter_tree() -> void:
	visibility_changed.connect(_sync_occlusion_culling)
	_sync_occlusion_culling()


func _sync_occlusion_culling() -> void:
	_set_occlusion_active(is_visible_in_tree())


func _exit_tree() -> void:
	visibility_changed.disconnect(_sync_occlusion_culling)
	_set_occlusion_active(false)


func _set_occlusion_active(active: bool) -> void:
	if active == _contributes_occlusion:
		return
	var viewport := get_viewport()
	_contributes_occlusion = active
	if active:
		if not viewport.has_meta(OCCLUSION_STATE):
			viewport.set_meta(OCCLUSION_STATE, {"count": 0, "original": viewport.use_occlusion_culling})
			viewport.use_occlusion_culling = true
		var state: Dictionary = viewport.get_meta(OCCLUSION_STATE)
		state.count += 1
	else:
		var state: Dictionary = viewport.get_meta(OCCLUSION_STATE)
		state.count -= 1
		if state.count == 0:
			viewport.use_occlusion_culling = state.original
			viewport.remove_meta(OCCLUSION_STATE)


func _ready() -> void:
	road_width = 22.0
	var scenery := CityScenery.new()
	_localized_signs = scenery.build(self, bucket_lamp_work)
	bucket_lamps = scenery.bucket_lamps
	CityScenery.localize_signs(_localized_signs)
	police_station = PoliceStation.new()
	add_child(police_station)
	actors = CityActors.new()
	add_child(actors)
	events = CityEvents.new(actors)
	add_child(events)
	elevated_rail = CityRail.new()
	elevated_rail.name = "MetroCityRail"
	add_child(elevated_rail)
	_build_road_objects(CityLayout.roadwork_props())
	if not for_flight:
		bus_service = Transit.BusService.new()
		bus_service.reset(Roads.bus_stop_anchors())
		taxi_service = Transit.TaxiService.new()
		taxi_service.reset(Roads.taxi_poi_anchors())
		guidance = Guidance.new()
		guidance.name = "MetroCityGuidance"
		add_child(guidance)
		guidance.build_bus_stops(Roads.bus_stop_anchors(), actors)
		guidance.sync_bus_stops(bus_service, get_spawn_transform(), {}, 0.0)
		guidance.build_taxi_visuals(actors)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		CityScenery.localize_signs(_localized_signs)


func destination_lines() -> Array:
	return Roads.minimap_lines()


func destination_shore() -> Array:
	return Roads.shore_outline()


func destination_bounds() -> Rect2:
	return CityLayout.BOUNDS


func flight_start_position() -> Vector3:
	return Vector3(60.0, 88.0, 205.0)


func flight_bounds() -> Rect2:
	return CityLayout.BOUNDS.grow(110.0)


func flight_landmark_altitude() -> float:
	return 132.0


func district_at(point: Vector2) -> String:
	return Roads.district_at(point)


func get_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, CityLayout.SPAWN)


func get_airfield_spawn_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, CityLayout.AIRFIELD_SPAWN)


func ground_height(point: Vector2) -> float:
	return Roads.ground_height(point)


func near_plaza_lookout(car_pos: Vector3) -> bool:
	return Vector2(car_pos.x, car_pos.z).distance_to(Vector2(CityLayout.PLAZA_LOOKOUT.x, CityLayout.PLAZA_LOOKOUT.z)) <= LOOKOUT_RADIUS


func near_rail_entry(car_pos: Vector3) -> bool:
	return car_pos.y < 3.0 and CityLayout.RAIL_ENTRY.grow(1.8).has_point(Vector2(car_pos.x, car_pos.z))


func encloses_repair_footprint(footprint: Rect2) -> bool:
	for site: Dictionary in CityLayout.REPAIR_STATIONS:
		var bay := CityLayout.REPAIR_BAY
		bay.position += site.entrance
		if bay.encloses(footprint):
			return true
	return false


func _nearest_repair_route(car_pos: Vector3, bus_only: bool) -> Dictionary:
	var point := Vector2(car_pos.x, car_pos.z)
	var nearest: Dictionary
	var distance := INF
	for site: Dictionary in CityLayout.REPAIR_STATIONS:
		var route := Roads.compute_route(point, site.entrance, bus_only)
		if route.valid and route.distance_m < distance:
			distance = route.distance_m
			nearest = {"site": site, "path": route.polyline, "distance": distance}
	return nearest


func crane_recovery_route(car_pos: Vector3) -> Dictionary:
	var nearest := _nearest_repair_route(car_pos, false)
	if not nearest.is_empty() and nearest.distance < 15.0:
		var path: PackedVector2Array = nearest.path
		var end := path[-1]
		var direction: Vector2 = Roads.distance_to_roads(end).tangent
		var side := -1.0 if (path[0] - end).dot(direction) <= 0.0 else 1.0
		nearest.path = PackedVector2Array([end + direction * side * 15.0, end])
	return nearest


func request_repair_navigation(car_pos: Vector3) -> void:
	var nearest := _nearest_repair_route(car_pos, active_service_mode == "bus")
	if nearest.is_empty():
		return
	var previous: Dictionary
	if _activity_destination:
		previous = {"pos": nav_target_pos, "name": nav_target_name, "color": nav_color,
			"markers": _nav_poi_markers.slice(1), "area": _activity_area, "height": _activity_surface_height}
	set_activity_destination(nearest.site.entrance, nearest.site.name, REPAIR_ROUTE_COLOR)
	_activity_before_repair = previous
	repair_navigation_active = true


func dismiss_repair_navigation(resume_service: bool) -> void:
	repair_navigation_active = false
	if _activity_before_repair.is_empty():
		clear_activity_destination(resume_service)
		return
	var previous := _activity_before_repair
	_activity_before_repair = {}
	set_activity_destination(previous.pos, previous.name, previous.color, previous.markers, previous.area, previous.height)


func update_city(player_pos: Vector3, delta: float) -> void:
	if actors != null:
		actors.step_city(delta, player_pos)
		events.advance(player_pos, delta)
	elevated_rail.step_automatic(delta)


func configure_vehicle(vehicle_id: String) -> void:
	if for_flight:
		return
	_clear_navigation_target()
	active_service_mode = "free"
	match vehicle_id:
		"metro_bus", "city_bus":
			active_service_mode = "bus"
		"metro_taxi":
			active_service_mode = "taxi"
	_sync_vehicle_navigation()


func _sync_vehicle_navigation() -> void:
	match active_service_mode:
		"bus":
			_sync_bus_navigation(bus_service.destination_counts())
		"taxi":
			_sync_taxi_navigation()
		"free":
			if free_landmark_index >= 0:
				_select_free_waypoint()


func step_service(car: ArcadeCar, delta: float, waiting_at_red := false) -> Dictionary:
	if for_flight:
		return {"hud_status": {}}
	var pose := car.global_transform
	var point := Vector2(pose.origin.x, pose.origin.z)
	var grounded := car.grounded and car.damage < 1.0
	if active_service_mode == "bus":
		var forward := Vector2(-pose.basis.z.x, -pose.basis.z.z).normalized()
		var event := bus_service.step(delta, point, forward, car.speed_kph, grounded)
		var destinations := bus_service.destination_counts()
		var markers := _sync_bus_navigation(destinations)
		guidance.sync_bus_stops(bus_service, pose, markers, delta)
		event["hud_status"] = _bus_hud_status(destinations)
		return event
	guidance.sync_bus_stops(bus_service, pose, {}, delta)
	if active_service_mode == "taxi":
		_taxi_pos = point
		var event := taxi_service.step(delta, point, car.speed_kph, grounded, waiting_at_red)
		car.set_taxi_occupied(taxi_service.is_occupied())
		var target := _sync_taxi_navigation()
		guidance.sync_taxi(taxi_service, pose, true, delta)
		event["hud_status"] = _taxi_hud_status(target, event.get("prompt", ""))
		return event
	return {"hud_status": {}}


func cycle_mode_action() -> Dictionary:
	if _activity_destination:
		return {}
	if active_service_mode == "bus":
		var route := bus_service.cycle_route()
		_sync_bus_navigation(bus_service.destination_counts())
		return route
	if active_service_mode == "taxi":
		if taxi_service.is_occupied():
			return {}
		var hailer := taxi_service.cycle_target_hailer(_taxi_pos)
		_sync_taxi_navigation()
		return hailer.pickup
	return cycle_free_waypoint()


func handle_horn(car_pos: Vector3) -> Dictionary:
	if active_service_mode != "taxi":
		return {"excited_count": 0, "nearest_name": ""}
	var point := Vector2(car_pos.x, car_pos.z)
	var excited := taxi_service.honk_near(point)
	var nearest_name := ""
	var nearest_distance := INF
	for hailer in excited:
		var distance := point.distance_squared_to(hailer.pickup.pos)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_name = hailer.pickup.name
	return {"excited_count": excited.size(), "nearest_name": nearest_name}


func register_player_impact(strength: float) -> Dictionary:
	if active_service_mode == "taxi":
		return {"rough_ride": taxi_service.register_impact(strength)}
	return {"rough_bump": active_service_mode == "bus" and bus_service.register_impact(strength)}


func _sync_bus_navigation(destinations: Array[Dictionary]) -> Dictionary:
	var route := bus_service.active_route()
	var target := bus_service.next_stop_anchor()
	nav_mode_button_label = route.code
	if not _activity_destination and (not nav_bus_only or nav_target_pos != target.pos or nav_target_name != target.name or nav_color != BUS_ROUTE_COLOR):
		_set_navigation_target(target.pos, target.name, BUS_ROUTE_COLOR, true)
	var dropoffs: Dictionary[String, int] = {}
	for destination in destinations:
		dropoffs[destination.stop_id] = destination.count
	var markers := {}
	for stop in bus_service.all_stops():
		var stop_id: String = stop.anchor.id
		var count: int = dropoffs.get(stop_id, 0)
		if stop_id not in route.stops and count == 0 and not stop.rush_active:
			continue
		var kind := "bus_stop"
		var color := Color("a6d7c4")
		if stop_id == target.id:
			kind = "bus_next"
			color = BUS_ROUTE_COLOR
		elif stop.rush_active:
			kind = "bus_rush"
			color = BUS_RUSH_COLOR
		elif count > 0:
			kind = "bus_dropoff"
			color = BUS_DROPOFF_COLOR
		markers[stop_id] = {"pos": stop.anchor.pos, "color": color, "kind": kind, "dropoffs": count, "rush": stop.rush_active}
	if not _activity_destination:
		_nav_poi_markers.assign(markers.values())
	return markers


func _bus_hud_status(destinations: Array[Dictionary]) -> Dictionary:
	var detail := ""
	match bus_service.phase:
		Transit.BusService.Phase.ALIGHTING:
			detail = "ALIGHTING"
		Transit.BusService.Phase.BOARDING:
			detail = "BOARDING"
		Transit.BusService.Phase.STOP_COMPLETE:
			if bus_service.onboard.size() == Transit.BusService.CAPACITY:
				detail = "BUS FULL"
			elif bus_service.stop_completed:
				detail = "PERFECT STOP · ALL ABOARD" if bus_service.perfect_stop else "ALL ABOARD"
	if detail.is_empty():
		var parts := PackedStringArray([String(bus_service.next_stop_anchor().name).to_upper()])
		for destination in destinations:
			parts.append("%s ×%d" % [BUS_STOP_ABBREVIATIONS[destination.stop_id], destination.count])
		detail = " · ".join(parts)
	return {
		"badge": bus_service.active_route().code, "color": BUS_ROUTE_COLOR,
		"fare_total": bus_service.fare_total, "streak": bus_service.smooth_streak,
		"show_streak": bus_service.smooth_streak >= 2,
		"occupancy": "%d / %d" % [bus_service.onboard.size(), Transit.BusService.CAPACITY],
		"detail": detail, "stop_names": true,
	}


func _sync_taxi_navigation() -> Transit.TaxiService.TaxiHailer:
	var hailer: Transit.TaxiService.TaxiHailer
	var target: Dictionary
	var color := TAXI_VACANT_COLOR
	var occupied := taxi_service.is_occupied()
	if occupied:
		target = taxi_service.active_fare.destination
		color = TAXI_CARRYING_COLOR
	else:
		hailer = taxi_service.target_hailer(_taxi_pos)
		target = hailer.pickup
	nav_mode_button_label = "FARE"
	if _activity_destination:
		return hailer
	if nav_bus_only or nav_target_pos != target.pos or nav_target_name != target.name or nav_color != color:
		_set_navigation_target(target.pos, target.name, color)
	_nav_poi_markers.clear()
	if occupied:
		_nav_poi_markers.append({"pos": target.pos, "color": color, "kind": "taxi_dropoff"})
	else:
		for waiting in taxi_service.hailers:
			_nav_poi_markers.append({
				"pos": waiting.pickup.pos, "color": Guidance.TAXI_TIER_COLORS[waiting.tier],
				"kind": "taxi_hail_" + waiting.tier,
			})
	return hailer


func _taxi_hud_status(target: Transit.TaxiService.TaxiHailer, prompt: String) -> Dictionary:
	var badge := "TAXI"
	var color := TAXI_VACANT_COLOR
	var occupancy := "VACANT"
	var detail: String
	var fare := taxi_service.active_fare
	if fare != null:
		badge = "%s $%d" % [fare.tier.to_upper(), fare.base_fare]
		color = Guidance.TAXI_TIER_COLORS[fare.tier]
		occupancy = "%d s" % ceili(taxi_service.trip_remaining) if taxi_service.trip_remaining > 0.0 else "LATE"
		detail = "DROP · %s" % String(fare.destination.name).to_upper()
	else:
		detail = "%d HAILERS · %s" % [taxi_service.hailers.size(), String(target.pickup.name).to_upper()]
	match taxi_service.phase:
		Transit.TaxiService.Phase.BOARDING:
			detail = "PICKING UP"
		Transit.TaxiService.Phase.ALIGHTING:
			detail = "DROPPING OFF"
	if not prompt.is_empty():
		detail = prompt
	return {
		"badge": badge, "color": color, "occupancy": occupancy, "detail": detail, "stop_names": false,
		"fare_total": taxi_service.fare_total, "streak": taxi_service.trip_streak,
		"show_streak": taxi_service.trip_streak > 0,
	}


func toggle_route_assist() -> bool:
	if for_flight:
		return false
	route_assist_enabled = not route_assist_enabled
	return route_assist_enabled


func cycle_free_waypoint() -> Dictionary:
	if for_flight:
		return {}
	free_landmark_index += 1
	if free_landmark_index == Roads.landmarks().size():
		_clear_navigation_target()
		return {}
	return _select_free_waypoint()


func set_activity_destination(pos: Vector2, label: String, color: Color, other_markers: Array[Dictionary] = [], local_area := Rect2(), surface_height := 0.0) -> void:
	if for_flight:
		return
	if repair_navigation_active:
		_activity_before_repair = {"pos": pos, "name": label, "color": color,
			"markers": other_markers, "area": local_area, "height": surface_height}
		return
	_activity_destination = true
	_activity_area = local_area
	_activity_surface_height = surface_height
	_set_navigation_target(pos, label, color, active_service_mode == "bus")
	_nav_poi_markers.append_array(other_markers)


func clear_activity_destination(resume_service := true) -> void:
	if repair_navigation_active:
		_activity_before_repair = {}
	elif _activity_destination:
		_clear_navigation_target(resume_service)


func invalidate_route() -> void:
	_nav_recalc_remaining = 0.0
	active_route.clear()


func _set_navigation_target(pos: Vector2, label: String, color: Color, bus_only := false) -> void:
	nav_target_name = label
	nav_target_pos = pos
	nav_color = color
	nav_bus_only = bus_only
	nav_arrived = false
	invalidate_route()
	_nav_poi_markers = [{"pos": pos, "color": color, "kind": "destination"}]


func _clear_navigation_target(resume_service := false) -> void:
	repair_navigation_active = false
	_activity_before_repair = {}
	_activity_destination = false
	nav_target_name = ""
	nav_target_pos = Vector2.ZERO
	nav_color = FREE_ROUTE_COLOR
	nav_bus_only = false
	nav_arrived = false
	nav_mode_button_label = "DEST"
	_activity_area = Rect2()
	_activity_surface_height = 0.0
	invalidate_route()
	_nav_poi_markers.clear()
	if resume_service:
		_sync_vehicle_navigation()
	else:
		free_landmark_index = -1


func step_navigation(car_pos: Vector3, car_forward: Vector3, delta: float) -> Dictionary:
	var enabled := not for_flight and (route_assist_enabled or repair_navigation_active)
	var has_target := not for_flight and not nav_target_name.is_empty()
	var landmark_active := free_landmark_index >= 0 and not _activity_destination
	var just_arrived := false
	var maneuver: Dictionary
	var on_activity_site := false
	if has_target:
		var point := Vector2(car_pos.x, car_pos.z)
		var forward := Vector2(car_forward.x, car_forward.z)
		on_activity_site = _activity_destination and _activity_area.has_point(point)
		if on_activity_site:
			var site_path := PackedVector2Array([nav_target_pos])
			if not point.is_equal_approx(nav_target_pos):
				site_path.insert(0, point)
			maneuver = Roads.analyze_maneuver({"polyline": site_path}, point, forward)
		else:
			maneuver = _road_maneuver(point, forward, delta)
		if landmark_active and not nav_arrived and point.distance_to(nav_target_pos) <= LANDMARK_ARRIVAL_RADIUS:
			nav_arrived = true
			just_arrived = true
	var route_visible := enabled and has_target
	var polyline: PackedVector2Array = maneuver.trimmed_polyline if route_visible else PackedVector2Array()
	if guidance != null:
		guidance.set_route_visual(polyline, nav_color, route_visible, _activity_surface_height if on_activity_site else 0.0)
		guidance.set_destination_marker(nav_target_pos, nav_color, route_visible and (landmark_active or _activity_destination))
		guidance.step_guidance(delta)
	return {
		"enabled": enabled, "has_target": has_target, "target_name": nav_target_name,
		"next_turn": maneuver.next_turn if has_target else "straight",
		"turn_dist_m": maneuver.turn_dist_m if has_target else 0.0,
		"remaining_m": maneuver.remaining_m if has_target else 0.0,
		"polyline": polyline, "color": nav_color, "poi_markers": _nav_poi_markers if route_visible else [],
		"just_arrived": just_arrived, "mode_button_label": "" if _activity_destination else nav_mode_button_label,
		"repair_active": repair_navigation_active,
		"stop_names": landmark_active or (active_service_mode == "bus" and not _activity_destination),
	}


func _road_maneuver(point: Vector2, forward: Vector2, delta: float) -> Dictionary:
	var bus_route := active_service_mode == "bus" and not _activity_destination
	_nav_recalc_remaining -= delta
	var recalc_due := _nav_recalc_remaining <= 0.0
	var maneuver: Dictionary
	if not recalc_due or (bus_route and not active_route.is_empty()):
		maneuver = Roads.analyze_maneuver(active_route, point, forward)
	var against_bus_route := false
	if bus_route and recalc_due and not maneuver.is_empty():
		against_bus_route = forward.dot(maneuver.path_heading) < BUS_ROUTE_REVERSE_ALIGNMENT
		_nav_recalc_remaining = ROUTE_RECALC_INTERVAL
	if maneuver.is_empty() or maneuver.off_route_m > OFF_ROUTE_DISTANCE or against_bus_route:
		active_route = Roads.compute_bus_route(point, forward, bus_service.next_stop_anchor()) if bus_route else Roads.compute_route(point, nav_target_pos, nav_bus_only)
		if _activity_destination and active_route.valid and active_route.polyline[-1] != nav_target_pos:
			active_route.polyline.append(nav_target_pos)
		_nav_recalc_remaining = ROUTE_RECALC_INTERVAL
		maneuver = Roads.analyze_maneuver(active_route, point, forward)
	return maneuver


func _select_free_waypoint() -> Dictionary:
	var landmarks := Roads.landmarks()
	var target := landmarks[free_landmark_index]
	nav_mode_button_label = "DEST"
	_set_navigation_target(target.pos, target.name, FREE_ROUTE_COLOR)
	for index in landmarks.size():
		if index != free_landmark_index:
			_nav_poi_markers.append({"pos": landmarks[index].pos, "color": Color("a6d7c4"), "kind": "landmark"})
	return target


func reset_road_props() -> void:
	super.reset_road_props()
	if actors != null:
		actors.reset_actors()
		events.reset()
		elevated_rail.reset_automatic()
	if guidance != null:
		clear_service()
		route_assist_enabled = true


func clear_service() -> void:
	active_service_mode = "free"
	_clear_navigation_target()
	guidance.reset_guidance()
	bus_service.reset(Roads.bus_stop_anchors())
	taxi_service.reset(Roads.taxi_poi_anchors())
	_taxi_pos = Vector2(CityLayout.SPAWN.x, CityLayout.SPAWN.z)
	guidance.sync_bus_stops(bus_service, get_spawn_transform(), {}, 0.0)

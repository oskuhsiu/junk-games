extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Transit = preload("res://scripts/metro_city_transit.gd")
const TaxiService = Transit.TaxiService
const TAXI_INDEX := 32
const LANDMARK_NAMES := [
	"Midtown Plaza", "Financial Core", "Civic Circle", "Uptown Park",
	"Central Terminal", "Arts Museum", "Harbor Pier", "Old Town Market",
]

const ROUTE_STARTS := {
	"M1": "Midtown Plaza", "M2": "Old Town Market", "M3": "Central Terminal",
	"M4": "Civic Circle", "M5": "Central Terminal", "M6": "Arts Museum", "M7": "Harbor Pier",
}

var game: RacingGame
var longest_pickup: Dictionary
var longest_destination: Dictionary
var longest_route: Dictionary
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_routes()
	_verify_maneuvers()
	_verify_bus_route_approaches()
	for scenario: StringName in [&"_verify_bus_initial_state", &"_verify_bus_transfers", &"_verify_bus_cancellation", &"_verify_bus_bay_rules", &"_verify_bus_capacity", &"_verify_bus_refill_and_rush", &"_verify_bus_route_changes"]:
		if call(scenario) != true:
			_check(false, "Bus scenario did not complete " + String(scenario))
	for scenario: Callable in [_verify_taxi_targets_and_horn, _verify_taxi_transfers, _verify_taxi_payouts]:
		if scenario.call() != true:
			_check(false, "Taxi scenario did not complete " + String(scenario.get_method()))
	var storage := DirAccess.create_temp("metro-transit-smoke")
	if _check(storage != null, "Temporary record directory is available"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(1280, 800)
		game = preload("res://scenes/main.tscn").instantiate()
		game.record_path = storage.get_current_dir().path_join("record.cfg")
		root.add_child(game)
		await process_frame
		RenderingServer.render_loop_enabled = false
		if await _verify_gameplay() != true:
			_check(false, "Metro gameplay scenario did not complete")
		else:
			await _verify_paid_routes()
		RenderingServer.render_loop_enabled = true
		game.queue_free()
		await process_frame
		OS.delay_msec(100)
		await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro transit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_routes() -> void:
	var landmarks := Roads.landmarks()
	var bus_stops := Roads.bus_stop_anchors()
	_check(landmarks.size() == LANDMARK_NAMES.size(), "Route Assist has eight landmark entrances")
	for i in landmarks.size():
		_check(landmarks[i].name == LANDMARK_NAMES[i], "Landmark order includes " + LANDMARK_NAMES[i])
		var entrance: Vector2 = landmarks[i].pos
		_check(Roads.distance_to_roads(entrance).dist_asphalt < -3.0 and bus_stops.all(func(stop: Dictionary) -> bool:
			return entrance != stop.pos and entrance != stop.curb_pos), "Landmark entrance is driveable and separate from all bays for " + LANDMARK_NAMES[i])
	for bus_only: bool in [false, true]:
		var destinations := bus_stops if bus_only else landmarks
		for start in destinations:
			for goal in destinations:
				var route := Roads.compute_route(start.pos, goal.pos, bus_only)
				var path: PackedVector2Array = route.polyline
				var context := "%s to %s, bus=%s" % [start.name, goal.name, bus_only]
				if start.id == goal.id:
					_check(route.valid and path.size() == 1 and route.distance_m == 0.0 and route.next_turn == "arrive", "Stationary route arrives at " + context)
					continue
				_check(route.valid and path.size() >= 2 and is_finite(route.distance_m) and route.distance_m > 0.0, "Reachable route from " + context)
				_check(_follows_roads(route, bus_only), "Contiguous directed road polyline from " + context)
				if not bus_only:
					_check(path[-1].is_equal_approx(goal.pos), "Road route ends at the landmark entrance from " + context)
	var circle_start := Roads.node_by_id("circle_0")
	var circle_goal := Roads.node_by_id("circle_5")
	var circle := Roads.compute_route(circle_start.pos, circle_goal.pos)
	var ccw := ["circle_0__circle_1", "circle_1__circle_2", "circle_2__circle_3", "circle_3__circle_4", "circle_4__circle_5"]
	_check(circle.edge_ids == ccw and circle.node_ids == ["circle_0", "circle_1", "circle_2", "circle_3", "circle_4", "circle_5"], "Civic Circle follows counter-clockwise nodes from circle_0 to circle_5")
	var arc := Roads.edge_by_id(ccw[0])
	var early := Roads.sample_edge(arc, arc.length * 0.25)
	var late := Roads.sample_edge(arc, arc.length * 0.75)
	var forward := Roads.compute_route(early.pos, late.pos)
	_check(forward.edge_ids == [arc.id] and is_equal_approx(forward.distance_m, arc.length * 0.5) and _follows_roads(forward, false), "Same-edge Civic Circle route clips the forward arc")
	var around := Roads.compute_route(late.pos, early.pos)
	var loop := ccw + ["circle_5__circle_0", arc.id]
	_check(around.edge_ids == loop and _follows_roads(around, false), "Behind-start Civic Circle destination approaches via a full forward loop")
	var alley_start := Roads.node_by_id("old_alley_w")
	var alley_goal := Roads.node_by_id("old_lane_t")
	var taxi := Roads.compute_route(alley_start.pos, alley_goal.pos)
	var bus := Roads.compute_route(alley_start.pos, alley_goal.pos, true)
	_check(bus.valid and _follows_roads(bus, true) and bus.polyline[0] != alley_start.pos, "Bus origin projects off the alley and uses only permitted roads")
	_check(taxi.valid and "old_alley_e__old_lane_t" in taxi.edge_ids and taxi.distance_m < bus.distance_m, "Taxi chooses the shorter Old Town alley route")
	var junction := Roads.node_by_id("old_shortcut_n")
	var weighted := Roads.compute_route(junction.pos, alley_goal.pos)
	var heavier := Roads.compute_route(junction.pos, alley_goal.pos, true)
	_check("old_alley_e__old_lane_t" in weighted.edge_ids and weighted.distance_m > heavier.distance_m, "A* chooses the cheaper weighted edges even when they add distance")
	var outside := Roads.compute_route(Vector2(-1240, -40), Vector2(60, 195))
	_check(outside.valid and outside.polyline[0] == Vector2(-1070, -40) and _follows_roads(outside, false), "A route from outside Foundry Row starts at the nearest road and leads back into the city")


func _follows_roads(route: Dictionary, bus_only: bool) -> bool:
	var path: PackedVector2Array = route.polyline
	var edges: Array[Dictionary] = []
	for id: String in route.edge_ids:
		var edge := Roads.edge_by_id(id)
		if edge.is_empty() or (bus_only and not edge.bus_allowed):
			return false
		edges.append(edge)
	var length := 0.0
	var edge_index := 0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if a == b or not a.is_finite() or not b.is_finite():
			return false
		length += a.distance_to(b)
		while edge_index < edges.size() and not _fits_edge(a, b, edges[edge_index]):
			edge_index += 1
		if edge_index == edges.size():
			return false
	return path.size() >= 2 and edge_index == edges.size() - 1 and is_equal_approx(length, route.distance_m)


func _verify_bus_route_approaches() -> void:
	var anchors := Roads.bus_stop_anchors()
	var service := Transit.BusService.new()
	service.reset(anchors)
	var outer_legs := 0
	for route: Dictionary in Transit.BusService.ROUTES.values():
		service.reset(anchors)
		for switch in int(route.code.substr(1)) - 1:
			service.cycle_route()
		for i in route.stops.size():
			var start := service.stop_state(route.stops[i]).anchor
			var stop := service.stop_state(route.stops[(i + 1) % route.stops.size()]).anchor
			var path := Roads.compute_bus_route(start.pos, start.dir, stop)
			var context := "%s %s to %s" % [route.code, start.name, stop.name]
			var points: PackedVector2Array = path.polyline
			if not _check(_bus_route_approaches(path, stop), context + " approaches the marked bay on bus-permitted roads"):
				continue
			_check(points[0] == start.pos and points[0].direction_to(points[1]).dot(start.dir) >= 0.98 and path.edge_ids[0] == start.edge_id, context + " pulls out forward from the prior bay")
			_check(path.edge_ids.count(stop.edge_id) == 1, context + " only enters the destination street in its arrival direction")
			if _check(_bus_route_stays_in_lanes(path), context + " stays within the right-hand lanes at 1 m intervals and has continuous turns") and (start.outer or stop.outer):
				outer_legs += 1
			service.step(0.4, start.pos, -start.dir, 0.0, true)
			_check(service.phase == Transit.BusService.Phase.DRIVING and service.current_passenger == null, context + " rejects a wrong-way stop")
			var fare := service.fare_total
			var due := service.onboard.filter(func(rider) -> bool: return rider.destination_id == start.id)
			for passenger in due:
				var event := service.step(0.28, start.pos, start.dir, 0.0, true)
				_check(event.earned_delta == 1 and event.boarded_delta == 0 and not service.onboard.has(passenger), context + " alights first")
			for seat in 3:
				var event := service.step(0.28, start.pos, start.dir, 0.0, true)
				var expected: String = route.stops[(i + 1 + seat % 2) % route.stops.size()]
				_check(event.boarded_delta == 1 and service.onboard[-1].destination_id == expected, context + " boards for " + expected)
			_check(service.stop_completed and service.fare_total == fare + due.size() and service.next_stop_anchor() == stop, context + " advances after single fares")
			_bus_leave(service)
			for edge_index in range(1, path.edge_ids.size()):
				_check(path.edge_ids[edge_index - 1] != path.edge_ids[edge_index], context + " never immediately reverses on the same street")
			if start.id == "midtown_plaza" and stop.id == "financial_core":
				_check(path.node_ids == ["core_e_n", "fin_e_n", "fin_w_n", "core_w_n"] and path.turns.values() == ["left", "left", "left"], "Midtown reaches Financial Core via the neighboring avenues and enters eastbound without passing the stop")

	_check(outer_legs == 12, "M4–M7 have twelve directed legs including returns")
	print("Outer bus paths: %d/12 at <=1 m intervals" % outer_legs)


func _bus_route_approaches(route: Dictionary, stop: Dictionary) -> bool:
	var points: PackedVector2Array = route.polyline
	return route.valid and points.size() >= 2 and points[-1] == stop.pos and points[-2].direction_to(points[-1]).dot(stop.dir) >= 0.99 \
		and route.edge_ids[-1] == stop.edge_id \
		and route.edge_ids.all(func(id: String) -> bool: return Roads.edge_by_id(id).bus_allowed)


func _bus_route_stays_in_lanes(route: Dictionary) -> bool:
	var junctions := PackedVector2Array()
	for id: String in route.node_ids:
		junctions.append(Roads.node_by_id(id).pos)
	var points: PackedVector2Array = route.polyline
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var direction := a.direction_to(b)
		if a.is_equal_approx(b) or (i + 1 < points.size() and direction.dot(b.direction_to(points[i + 1])) <= 0.5):
			return false
		var intervals := ceili(a.distance_to(b))
		for step in range(intervals + 1):
			var point := a.lerp(b, float(step) / intervals)
			var road := Roads.distance_to_roads(point)
			if road.dist_asphalt > -1.4:
				return false
			var in_junction := false
			for junction in junctions:
				if point.distance_squared_to(junction) <= 17.0 * 17.0:
					in_junction = true
					break
			if in_junction:
				continue
			var tangent: Vector2 = road.tangent
			var lane_heading := tangent if direction.dot(tangent) > 0.0 else -tangent
			if (road.edge.one_way and lane_heading != tangent) or Roads.right_of(lane_heading).dot(point - road.closest_point) <= 1.0:
				return false
	return true


func _fits_edge(a: Vector2, b: Vector2, edge: Dictionary) -> bool:
	var points: PackedVector2Array = edge.points
	for i in range(1, points.size()):
		var from := points[i - 1]
		var to := points[i]
		if edge.one_way and (b - a).dot(to - from) <= 0.0:
			continue
		if a.distance_to(Geometry2D.get_closest_point_to_segment(a, from, to)) < 0.003 \
				and b.distance_to(Geometry2D.get_closest_point_to_segment(b, from, to)) < 0.003:
			return true
	return false


func _verify_maneuvers() -> void:
	var left := Roads.compute_route(Vector2(62, 115), Vector2(12, 60))
	var right := Roads.compute_route(Vector2(62, 115), Vector2(117, 60))
	_check(left.next_turn == "left" and is_equal_approx(left.turn_dist_m, 55.0), "Northbound to westbound is left in the XZ plane")
	_check(right.next_turn == "right" and is_equal_approx(right.turn_dist_m, 55.0), "Northbound to eastbound is right in the XZ plane")
	var trim := Roads.analyze_maneuver(left, Vector2(64, 100), Vector2.UP)
	var expected := PackedVector2Array([Vector2(60, 100), Vector2(60, 60), Vector2(12, 60)])
	_check(trim.trimmed_polyline == expected and trim.off_route_m == 4.0 and trim.turn_dist_m == 40.0 and trim.remaining_m == 88.0, "Player projection trims the polyline and measures lateral, turn and remaining distances")
	var corner := Roads.analyze_maneuver(left, Vector2(60, 60), Vector2.LEFT)
	_check(corner.next_turn == "straight" and corner.trimmed_polyline.size() == 2 and corner.remaining_m == 48.0, "Outbound heading advances guidance at a shared vertex without duplicating it")
	var circle_goal: Vector2 = Roads.node_by_id("circle_4").pos
	var circle := Roads.compute_route(Vector2(-280, -40), circle_goal)
	_check(circle.next_turn == "roundabout" and is_equal_approx(circle.turn_dist_m, 56.0), "Civic West Avenue announces the roundabout at the entrance")
	var straight := Roads.compute_route(Vector2(60, 195), Vector2(60, 125))
	_check(straight.next_turn == "straight" and straight.edge_ids == ["core_e_s__south_mid"] and is_equal_approx(straight.turn_dist_m, 70.0), "Straight route travels backward along the same two-way street")
	var before := Roads.analyze_maneuver(straight, Vector2(60, 160.1), Vector2.UP)
	var near := Roads.analyze_maneuver(straight, Vector2(60, 160), Vector2.UP)
	_check(before.next_turn == "straight" and near.next_turn == "arrive" and near.turn_dist_m == 35.0, "Arrival maneuver begins at exactly 35 metres remaining")


func _verify_bus_initial_state() -> bool:
	var service := Transit.BusService.new()
	service.reset(Roads.bus_stop_anchors())
	_check(service.all_stops().size() == 16 and service.onboard.is_empty() and service.fare_total == 0 and service.delivered_total == 0, "Bus reset creates sixteen stops, empty seats and zero fares")
	_check(service.elapsed == 0.0 and service.perfect_stops == 0 and service.smooth_streak == 0 and service.phase == Transit.BusService.Phase.DRIVING, "Bus reset clears all timing and stop awards")
	_check(service.active_route().code == "M1" and service.route_index == 0 and service.next_stop_index == 0 and service.next_stop_anchor().id == "midtown_plaza", "Bus reset starts M1 at Midtown Plaza")
	var ids := {}
	for stop in service.all_stops():
		_check(stop.waiting.size() == 3 and stop.refill_timer == 0.0 and not stop.rush_active, "Bus stop starts with three passengers " + stop.anchor.id)
		for passenger in stop.waiting:
			_check(not ids.has(passenger.id) and passenger.destination_id != stop.anchor.id and passenger.coat_idx >= 0 and passenger.skin_idx >= 0, "Initial bus passenger has a unique identity and another destination %d" % passenger.id)
			ids[passenger.id] = true
	var midtown := service.stop_state("midtown_plaza")
	_check(midtown.waiting[0].destination_id == "financial_core" and midtown.waiting[1].destination_id == "civic_circle" and midtown.waiting[2].destination_id == "financial_core", "Midtown initial destinations deterministically deliver two at Financial Core")
	var previous_id: int = midtown.waiting[0].id
	service.reset(Roads.bus_stop_anchors())
	_check(service.stop_state("midtown_plaza").waiting[0].id == previous_id and service.destination_counts().is_empty(), "Bus reset reproduces passenger identities and clears destination summaries")
	return true


func _bus_stop_step(service: Transit.BusService, stop_id: String, delta: float, speed := 0.0) -> Dictionary:
	var anchor: Dictionary = service.stop_state(stop_id).anchor
	return service.step(delta, anchor.pos, anchor.dir, speed, true)


func _bus_leave(service: Transit.BusService) -> void:
	service.step(0.0, Vector2(900, 900), Vector2.UP, 5.0, true)


func _bus_board_midtown(service: Transit.BusService) -> void:
	_bus_stop_step(service, "midtown_plaza", 0.0)
	for passenger in 3:
		_bus_stop_step(service, "midtown_plaza", Transit.BusService.PERFECT_TRANSFER_SECONDS)


func _verify_bus_transfers() -> bool:
	var service := Transit.BusService.new()
	service.reset(Roads.bus_stop_anchors())
	var queue := service.stop_state("midtown_plaza")
	var first = queue.waiting[0]
	var result := _bus_stop_step(service, "midtown_plaza", 0.0, 2.5)
	var snapshot := service.transfer_snapshot()
	_check(service.phase == Transit.BusService.Phase.BOARDING and service.current_passenger == first and snapshot.passenger == first and snapshot.stop_id == "midtown_plaza" and snapshot.progress == 0.0, "Stopping at exactly 2.5 km/h begins an automatic boarding transfer")
	_check(result.earned_delta == 0 and result.boarded_delta == 0 and not result.just_completed_stop and result.perfect_stop, "Entering a perfect bay commits no transfer or fare")
	_bus_stop_step(service, "midtown_plaza", 0.14)
	_check(service.onboard.is_empty() and queue.waiting.has(first) and is_equal_approx(service.transfer_snapshot().progress, 0.5), "Half a perfect boarding transfer leaves queue ownership intact")
	result = _bus_stop_step(service, "midtown_plaza", 0.14)
	_check(result.boarded_delta == 1 and result.earned_delta == 0 and service.onboard.size() == 1 and service.onboard[0] == first and not queue.waiting.has(first), "Perfect boarding commits one passenger after exactly 0.28 seconds")
	_bus_stop_step(service, "midtown_plaza", 0.28)
	result = _bus_stop_step(service, "midtown_plaza", 0.28)
	_check(service.onboard.size() == 3 and queue.waiting.is_empty() and service.fare_total == 0, "Automatic boarding takes all initial passengers without collecting fares")
	_check(result.just_completed_stop and result.perfect_stop and service.phase == Transit.BusService.Phase.STOP_COMPLETE and service.perfect_stops == 1 and service.smooth_streak == 1 and service.next_stop_anchor().id == "financial_core", "Completed perfect stop awards one streak and advances M1 to Financial Core")
	result = _bus_stop_step(service, "midtown_plaza", 0.28)
	_check(not result.just_completed_stop and service.perfect_stops == 1 and service.smooth_streak == 1, "Remaining in a completed bay never repeats its stop award")
	var destinations := service.destination_counts()
	_check(destinations.size() == 2 and destinations[0].stop_id == "financial_core" and destinations[0].count == 2 and destinations[1].stop_id == "civic_circle" and destinations[1].count == 1, "Onboard summary follows upcoming route order and counts destinations")
	_bus_leave(service)
	result = _bus_stop_step(service, "financial_core", 0.0)
	var financial := service.stop_state("financial_core")
	var financial_queue: int = financial.waiting.size()
	_check(service.phase == Transit.BusService.Phase.ALIGHTING and result.earned_delta == 0 and service.fare_total == 0, "Financial Core begins alighting before boarding or charging")
	_bus_stop_step(service, "financial_core", 0.14)
	_check(service.fare_total == 0 and service.delivered_total == 0 and service.onboard.size() == 3 and financial.waiting.size() == financial_queue, "An incomplete alighting walk charges nothing and leaves waiting passengers untouched")
	result = _bus_stop_step(service, "financial_core", 0.14)
	_check(result.earned_delta == 1 and result.boarded_delta == 0 and service.fare_total == 1 and service.delivered_total == 1 and service.onboard.size() == 2, "First completed alighting walk earns exactly one dollar")
	_check(service.phase == Transit.BusService.Phase.ALIGHTING and financial.waiting.size() == financial_queue, "Second Financial Core passenger alights before any boarding")
	result = _bus_stop_step(service, "financial_core", 0.28)
	_check(result.earned_delta == 1 and service.fare_total == 2 and service.delivered_total == 2 and service.onboard.size() == 1 and service.phase == Transit.BusService.Phase.BOARDING, "Two Financial Core deliveries earn exactly two dollars before boarding resumes")
	for passenger in financial_queue:
		result = _bus_stop_step(service, "financial_core", 0.28)
	_check(result.just_completed_stop and service.fare_total == 2 and service.onboard.size() == 4 and service.smooth_streak == 2 and service.perfect_stops == 2, "Second perfect stop preserves exact fares and builds the smooth streak")
	_check(not service.register_impact(11999.0) and service.smooth_streak == 2, "Impact below 12000 preserves the smooth streak")
	_check(service.register_impact(12000.0) and service.smooth_streak == 0 and service.fare_total == 2, "A hard impact at 12000 resets the streak without deducting fares")
	service.reset(Roads.bus_stop_anchors())
	_check(not service.register_impact(24000.0), "A hard impact with no onboard passengers reports no passenger reaction")
	return true


func _verify_bus_cancellation() -> bool:
	for reason: String in ["speed", "length", "width", "grounded", "heading"]:
		for alighting: bool in [false, true]:
			var service := Transit.BusService.new()
			service.reset(Roads.bus_stop_anchors())
			var stop_id := "financial_core" if alighting else "midtown_plaza"
			if alighting:
				_bus_board_midtown(service)
				_bus_leave(service)
			_bus_stop_step(service, stop_id, 0.14)
			var passenger = service.current_passenger
			var stop := service.stop_state(stop_id)
			var waiting_before: int = stop.waiting.size()
			var onboard_before: int = service.onboard.size()
			var pos: Vector2 = stop.anchor.pos
			var forward: Vector2 = stop.anchor.dir
			var speed := 0.0
			var grounded := true
			match reason:
				"speed": speed = 4.001
				"length": pos += forward * 5.21
				"width": pos += Roads.right_of(forward) * 2.21
				"grounded": grounded = false
				"heading": forward = -forward
			var result := service.step(0.14, pos, forward, speed, grounded)
			var context := "%s during %s" % [reason, "alighting" if alighting else "boarding"]
			_check(service.phase == Transit.BusService.Phase.DRIVING and result.earned_delta == 0 and result.boarded_delta == 0 and service.fare_total == 0, "Departure cancels the uncommitted transfer " + context)
			_check(stop.waiting.size() == waiting_before and service.onboard.size() == onboard_before and ((service.onboard.has(passenger) and not stop.waiting.has(passenger)) if alighting else (stop.waiting.has(passenger) and not service.onboard.has(passenger))), "Cancelled passenger retains exactly one original owner " + context)
			_bus_stop_step(service, stop_id, 0.0)
			_check(service.current_passenger == passenger and service.transfer_snapshot().progress == 0.0, "Returning restarts the same pending passenger from zero " + context)
			result = _bus_stop_step(service, stop_id, 0.28)
			_check(result.earned_delta == (1 if alighting else 0) and result.boarded_delta == (0 if alighting else 1) and service.fare_total == (1 if alighting else 0), "Resumed transfer commits exactly once " + context)
			for remaining in 5:
				_bus_stop_step(service, stop_id, 0.28)
			_check(service.phase == Transit.BusService.Phase.STOP_COMPLETE and service.fare_total == (2 if alighting else 0) and service.onboard.size() == (4 if alighting else 3) and stop.waiting.is_empty(), "All remaining transfers finish cleanly after departure " + context)
			var owned_passengers := service.onboard.duplicate()
			for other_stop in service.all_stops():
				owned_passengers.append_array(other_stop.waiting)
			var unique_ids := {}
			for owned_passenger in owned_passengers:
				unique_ids[owned_passenger.id] = true
			_check(owned_passengers.size() == 48 - service.delivered_total and unique_ids.size() == owned_passengers.size(), "Cancellation preserves every undelivered passenger exactly once " + context)
	return true


func _verify_bus_bay_rules() -> bool:
	var service := Transit.BusService.new()
	var anchor: Dictionary = Roads.bus_stop_anchors()[0]
	var direction: Vector2 = anchor.dir
	var right := Roads.right_of(direction)
	for stop in Roads.bus_stop_anchors():
		var road := Roads.edge_by_id(stop.edge_id)
		var center: Vector2 = Roads.sample_edge(road, stop.dist_m).pos
		var outward := Roads.right_of(stop.dir)
		var opposing_lane := center - outward * float(road.width) * 0.25
		service.reset(Roads.bus_stop_anchors())
		service.step(1.0, opposing_lane, -stop.dir, 0.0, true)
		service.step(1.0, opposing_lane, stop.dir, 0.0, true)
		_check(service.phase == Transit.BusService.Phase.DRIVING and service.onboard.is_empty(), "%s rejects a stopped bus in the opposing lane regardless of heading" % stop.name)
		service.step(1.0, stop.pos, -stop.dir, 0.0, true)
		_check(service.phase == Transit.BusService.Phase.DRIVING and service.onboard.is_empty(), "%s rejects a bus facing backward in its bay" % stop.name)
	for invalid: String in ["speed", "length", "width", "heading", "grounded"]:
		service.reset(Roads.bus_stop_anchors())
		var pos: Vector2 = anchor.pos
		var forward := direction
		var speed := 0.0
		var grounded := true
		match invalid:
			"speed": speed = 2.501
			"length": pos += direction * 5.21
			"width": pos += right * 2.21
			"heading": forward = direction.rotated(deg_to_rad(40.1))
			"grounded": grounded = false
		service.step(1.0, pos, forward, speed, grounded)
		_check(service.phase == Transit.BusService.Phase.DRIVING and service.onboard.is_empty() and service.stop_state(anchor.id).waiting.size() == 3, "Bus cannot begin service with invalid " + invalid)
	for offset: Vector2 in [direction * 5.19, right * 2.19]:
		service.reset(Roads.bus_stop_anchors())
		service.step(0.0, anchor.pos + offset, direction.rotated(deg_to_rad(39.9)), 2.5, true)
		_check(service.phase == Transit.BusService.Phase.BOARDING and not service.perfect_stop, "A bay edge inside the 40 degree heading allowance permits a normal stop")
	service.reset(Roads.bus_stop_anchors())
	var normal_pos: Vector2 = anchor.pos + direction * 1.81
	service.step(0.0, normal_pos, direction, 0.0, true)
	service.step(0.28, normal_pos, direction, 0.0, true)
	_check(not service.perfect_stop and service.onboard.is_empty() and is_equal_approx(service.transfer_snapshot().progress, 0.7), "Normal stop does not commit at the faster perfect cadence")
	var result := service.step(0.12, normal_pos, direction, 0.0, true)
	_check(result.boarded_delta == 1 and service.onboard.size() == 1, "Normal stop commits one boarding transfer after exactly 0.40 seconds")
	service.step(0.4, normal_pos, direction, 0.0, true)
	result = service.step(0.4, normal_pos, direction, 0.0, true)
	_check(result.just_completed_stop and not result.perfect_stop and service.perfect_stops == 0 and service.smooth_streak == 0, "Normal stop completes without a perfect award or smooth streak")
	for test_case: Dictionary in [
		{"offset": direction * 1.79, "angle": 14.9, "perfect": true},
		{"offset": right * 0.89, "angle": 0.0, "perfect": true},
		{"offset": right * 0.91, "angle": 0.0, "perfect": false},
		{"offset": Vector2.ZERO, "angle": 15.1, "perfect": false},
	]:
		service.reset(Roads.bus_stop_anchors())
		service.step(0.0, anchor.pos + test_case.offset, direction.rotated(deg_to_rad(test_case.angle)), 0.0, true)
		_check(service.perfect_stop == test_case.perfect, "Perfect stop checks length, width and fifteen degree alignment %s" % test_case)
	service.reset(Roads.bus_stop_anchors())
	_bus_stop_step(service, anchor.id, 0.0)
	_bus_stop_step(service, anchor.id, 0.14, 4.0)
	_check(service.phase == Transit.BusService.Phase.BOARDING and is_equal_approx(service.transfer_snapshot().progress, 0.5), "A servicing bus at exactly 4.0 km/h retains its in-progress passenger")
	return true


func _verify_bus_capacity() -> bool:
	var service := Transit.BusService.new()
	service.reset(Roads.bus_stop_anchors())
	for stop in service.all_stops():
		if stop.anchor.id == "midtown_plaza":
			continue
		while not stop.waiting.is_empty() and service.onboard.size() < 11:
			var passenger = stop.waiting.pop_front()
			passenger.destination_id = "civic_circle"
			service.onboard.append(passenger)
	_bus_stop_step(service, "midtown_plaza", 0.0)
	var result := _bus_stop_step(service, "midtown_plaza", 0.28)
	_check(service.onboard.size() == 12 and service.stop_state("midtown_plaza").waiting.size() == 2 and result.boarded_delta == 1 and result.just_completed_stop and service.phase == Transit.BusService.Phase.STOP_COMPLETE, "Last seat boards one passenger and completes at capacity twelve")
	result = _bus_stop_step(service, "midtown_plaza", 0.4)
	_check(service.onboard.size() == 12 and result.boarded_delta == 0 and not result.just_completed_stop, "A full bus never exceeds twelve or repeats stop completion")
	_bus_leave(service)
	result = _bus_stop_step(service, "midtown_plaza", 0.4)
	_check(service.onboard.size() == 12 and service.stop_state("midtown_plaza").waiting.size() == 2 and not result.just_completed_stop, "A fresh visit with no available seat transfers nobody and awards no stop")
	_bus_leave(service)
	_bus_stop_step(service, "civic_circle", 0.0)
	_check(service.phase == Transit.BusService.Phase.ALIGHTING, "A full bus still prioritizes passengers alighting at their destination")
	return true


func _verify_bus_refill_and_rush() -> bool:
	var service := Transit.BusService.new()
	service.reset(Roads.bus_stop_anchors())
	_bus_board_midtown(service)
	var midtown := service.stop_state("midtown_plaza")
	var refill_before: float = midtown.refill_timer
	_bus_stop_step(service, "midtown_plaza", 18.0)
	_check(midtown.waiting.is_empty() and midtown.refill_timer == refill_before, "Refill is deferred while the bus remains servicing its current stop")
	_bus_leave(service)
	service.step(17.99, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(midtown.waiting.is_empty(), "A depleted stop does not refill before eighteen unserviced seconds")
	service.step(0.01, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(midtown.waiting.size() == 1, "A depleted stop gains exactly one passenger after eighteen unserviced seconds")
	service.reset(Roads.bus_stop_anchors())
	service.step(17.99, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(service.all_stops().all(func(stop) -> bool: return stop.waiting.size() == 3), "All fresh queues retain three passengers before the first refill boundary")
	service.step(0.01, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(service.all_stops().all(func(stop) -> bool: return stop.waiting.size() == 4), "The first normal refill raises every queue to four")
	service.step(36.0, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(service.all_stops().all(func(stop) -> bool: return stop.waiting.size() == 4), "Normal replenishment respects the four-person queue cap")
	var result := service.step(1.0, Vector2(900, 900), Vector2.UP, 5.0, true)
	var rush_id: String = result.rush_stop_id
	_check(not rush_id.is_empty() and rush_id in service.active_route().stops and result.rush_stop_name == service.stop_state(rush_id).anchor.name and service.stop_state(rush_id).waiting.size() == 6 and service.stop_state(rush_id).rush_active, "Fifty-five seconds triggers a named active-route Rush Hour queue of six")
	result = service.step(0.0, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(result.rush_stop_id.is_empty(), "Rush Hour emits its stop notification once per interval")
	_bus_stop_step(service, rush_id, 0.0)
	_bus_stop_step(service, rush_id, 0.28)
	_check(service.stop_state(rush_id).waiting.size() == 5 and service.stop_state(rush_id).rush_active, "Rush marker remains while five passengers are waiting")
	_bus_stop_step(service, rush_id, 0.28)
	_check(service.stop_state(rush_id).waiting.size() == 4 and not service.stop_state(rush_id).rush_active, "Boarding the surge back to four clears Rush Hour at that stop")
	service.reset(Roads.bus_stop_anchors())
	_bus_stop_step(service, "midtown_plaza", 0.0)
	result = _bus_stop_step(service, "midtown_plaza", 55.0)
	_check(result.rush_stop_id != "midtown_plaza" and result.rush_stop_id in service.active_route().stops and service.stop_state(result.rush_stop_id).waiting.size() == 6, "Rush Hour excludes the stop currently being serviced")
	service.reset(Roads.bus_stop_anchors())
	result = service.step(55.0, Vector2(900, 900), Vector2.UP, 5.0, true)
	_check(result.rush_stop_id == rush_id, "Reset makes the Rush Hour sequence fully deterministic")
	return true


func _verify_bus_route_changes() -> bool:
	var service := Transit.BusService.new()
	service.reset(Roads.bus_stop_anchors())
	_bus_board_midtown(service)
	var passengers := service.onboard.duplicate()
	var destinations: Array[String] = []
	for passenger in passengers:
		destinations.append(passenger.destination_id)
	for code: String in ["M2", "M3", "M4", "M5", "M6", "M7", "M1"]:
		var route := service.cycle_route()
		_check(route.code == code and service.active_route().code == code and service.next_stop_index == 0 and service.next_stop_anchor().name == ROUTE_STARTS[code], "Route cycle selects " + code + " and its first stop")
		var aligned := true
		for stop_id: String in route.stops:
			for passenger in service.stop_state(stop_id).waiting:
				aligned = aligned and passenger.destination_id in route.stops and passenger.destination_id != stop_id
		_check(aligned, "Waiting destinations align with the selected route " + code)
		var preserved := service.onboard.size() == passengers.size()
		for index in passengers.size():
			preserved = preserved and service.onboard[index] == passengers[index] and service.onboard[index].destination_id == destinations[index]
		_check(preserved and service.fare_total == 0, "Route switch preserves every onboard passenger and original destination " + code)
	service.cycle_route()
	service.cycle_route()
	_check(service.active_route().code == "M3" and "financial_core" not in service.active_route().stops, "Off-route delivery scenario uses M3 with Financial Core riders")
	var summary := service.destination_counts()
	_check(summary.size() == 2 and summary.any(func(entry: Dictionary) -> bool: return entry.stop_id == "financial_core" and entry.count == 2) and summary.any(func(entry: Dictionary) -> bool: return entry.stop_id == "civic_circle" and entry.count == 1), "Off-route onboard destinations remain visible in destination summaries")
	_bus_leave(service)
	service.stop_state("financial_core").waiting.clear()
	_bus_stop_step(service, "financial_core", 0.0)
	var first := _bus_stop_step(service, "financial_core", 0.28)
	var second := _bus_stop_step(service, "financial_core", 0.28)
	_check(first.earned_delta == 1 and second.earned_delta == 1 and service.fare_total == 2 and service.delivered_total == 2 and service.onboard.size() == 1 and service.onboard[0].destination_id == "civic_circle", "Passengers retained through route switches still earn one dollar at their off-route destination")
	_check(second.just_completed_stop and service.next_stop_anchor().id == "central_terminal", "Completing an off-route stop preserves the selected route's next stop")
	service.reset(Roads.bus_stop_anchors())
	_check(service.active_route().code == "M1" and service.onboard.is_empty() and service.fare_total == 0 and service.delivered_total == 0 and service.perfect_stops == 0 and service.smooth_streak == 0 and service.stop_state("financial_core").waiting.size() == 3, "Reset after route changes rebuilds the complete initial bus session")
	for code: String in ["M5", "M6", "M5"]:
		for change in Transit.BusService.ROUTES.size():
			if service.cycle_route().code == code:
				break
		if service.onboard.size() == Transit.BusService.CAPACITY:
			break
		var hub: String = service.next_stop_anchor().id
		_bus_stop_step(service, hub, Transit.BusService.RUSH_INTERVAL_SECONDS, 10.0)
		for seat in 6:
			_bus_stop_step(service, hub, Transit.BusService.PERFECT_TRANSFER_SECONDS)
		_bus_leave(service)
	var terminal := service.stop_state("central_terminal").anchor
	_check(service.active_route().code == "M5" and service.next_stop_anchor() == terminal and service.onboard.size() == 12
		and service.destination_counts() == [
			{"stop_id": "northgate", "count": 3}, {"stop_id": "north_heights", "count": 3},
			{"stop_id": "east_shore", "count": 3}, {"stop_id": "quayside", "count": 3}],
		"Returning to M5 keeps six M5 and six M6 passengers aboard")
	service.step(0.4, terminal.pos, -terminal.dir, 0.0, true)
	service.step(0.4, terminal.pos + Roads.right_of(terminal.dir) * 3.0, terminal.dir, 0.0, true)
	_check(service.phase == Transit.BusService.Phase.DRIVING and service.next_stop_anchor() == terminal, "Wrong-way and out-of-bay stops cannot advance M5")
	for visit in 2:
		var event := _bus_stop_step(service, "central_terminal", 0.4)
		_check(service.phase == Transit.BusService.Phase.STOP_COMPLETE and service.next_stop_anchor().id == "northgate"
			and service.onboard.size() == 12 and event.earned_delta == 0 and event.boarded_delta == 0 and not event.just_completed_stop
			and service.fare_total == 0 and service.delivered_total == 0 and service.perfect_stops == 2 and service.smooth_streak == 2,
			"Full bus at Central Terminal advances once to Northgate without transfers or stop awards")
	return true


func _verify_taxi_roster(city: City) -> bool:
	var pois := Roads.taxi_poi_anchors()
	var valid := 0
	for pickup in pois:
		_check(Roads.taxi_poi_by_id(pickup.id) == pickup, "Stable taxi lookup " + pickup.id)
		for destination in pois:
			if pickup.id == destination.id:
				continue
			var route := Roads.compute_route(pickup.pos, destination.pos)
			if _check(route.valid and route.distance_m > 1.0 and _follows_roads(route, false),
					"Reachable taxi trip from %s to %s" % [pickup.name, destination.name]):
				valid += 1
				if longest_route.is_empty() or route.distance_m > longest_route.distance_m:
					longest_route = route
					longest_pickup = pickup
					longest_destination = destination
	_check(valid == 992, "All 992 distinct taxi journeys are reachable")
	print("Taxi routes: %d/992, longest %s to %s %.2f m" % [valid, longest_pickup.name, longest_destination.name, longest_route.distance_m])
	var service := TaxiService.new()
	service.reset(pois)
	var tiers := {}
	var pickup_ids := {}
	var districts := {}
	_check(pois.size() == 32 and service.hailers.size() == 5 and service.phase == TaxiService.Phase.SEARCHING and not service.is_occupied(), "Taxi reset creates five waiting hailers at the thirty-two city POIs")
	for hailer in service.hailers:
		_check(not pickup_ids.has(hailer.pickup.id) and not districts.has(hailer.pickup.district) and hailer.pickup.id != hailer.destination.id, "Taxi hailer has a distinct pickup, district and destination at " + hailer.pickup.name)
		pickup_ids[hailer.pickup.id] = true
		districts[hailer.pickup.district] = true
		tiers[hailer.tier] = true
	var spawn := Vector2(62.4, 112.0)
	var first := service.target_hailer(spawn)
	_check(first.pickup.id == "midtown_cinema" and spawn.distance_to(first.pickup.pos) < 75.0 and tiers.size() == 3, "Taxi starts near Midtown Cinema with all three fare tiers available")
	var initial := _taxi_roster(service)
	var arrivals := {}
	var local := {}
	var outbound := {}
	var extended_outer_vips := 0
	for trip in 80:
		var hailer := service.hailers[0]
		var route := Roads.compute_route(hailer.pickup.pos, hailer.destination.pos)
		var tier := "short" if route.distance_m < 280.0 else ("cross" if route.distance_m <= 520.0 else "vip")
		var terms: Array = {"short": [3, 55.0], "cross": [5, 80.0], "vip": [8, maxf(105.0, ceilf(route.distance_m / 7.0))]}[tier]
		_check(route.valid and route.distance_m > 1.0 and is_equal_approx(hailer.route_distance_m, route.distance_m) and hailer.tier == tier
			and hailer.base_fare == terms[0] and hailer.duration == terms[1], "Dispatched fare and timer use road distance from " + hailer.pickup.name)
		if hailer.pickup.outer and tier == "vip" and terms[1] > 105.0:
			extended_outer_vips += 1
		pickup_ids[hailer.pickup.id] = true
		districts[hailer.pickup.district] = true
		var pickup := _taxi_transfer(city, service, hailer.pickup)
		_check(pickup.get("picked_up", false) and service.active_fare == hailer and service.trip_remaining == terms[1], "Board with the correct meter at " + hailer.pickup.name)
		var payout := _taxi_transfer(city, service, hailer.destination)
		_check(payout.get("destination_name") == hailer.destination.name and payout.base_fare == hailer.base_fare and service.delivered_total == trip + 1, "Deliver once to " + hailer.destination.name)
		arrivals[hailer.destination.id] = true
		if hailer.pickup.district == hailer.destination.district:
			local[hailer.pickup.district] = true
		else:
			outbound[hailer.pickup.district] = true
		var waiting := {}
		for rider in service.hailers:
			waiting[rider.pickup.district] = true
		_check(service.hailers.size() == 5 and waiting.size() == 5, "Five distinct districts after leaving " + hailer.destination.name)
	_check(extended_outer_vips > 0, "Replenishment dispatches outer VIP trips beyond the 105-second minimum")
	for poi in pois:
		if poi.outer:
			_check(arrivals.has(poi.id) and local.has(poi.district) and outbound.has(poi.district), "Local dropoff and cross-district fare for " + poi.name)
	city.guidance.sync_taxi(service, Transform3D.IDENTITY, false, 0.0)
	print("Taxi rotation: %d pickups in %d districts, %d trips, %d extended outer VIP fares" % [pickup_ids.size(), districts.size(), service.delivered_total, extended_outer_vips])
	_check(pickup_ids.size() == 32 and districts.size() == 16, "Continuing Taxi Service rotates through all thirty-two pickups across sixteen districts")
	service.reset(pois)
	_check(_taxi_roster(service) == initial and service.hailers[0] != first and service.fare_total == 0 and service.delivered_total == 0 \
		and service.trip_streak == 0 and service.elapsed == 0.0 and service.trip_remaining == 0.0 and service.trip_rough_hits == 0 \
		and service.pinned_hailer_id == -1 and service.active_fare == null, "Taxi reset reproduces the starting roster and clears trip state, income and time")
	return true


func _taxi_transfer(city: City, service: TaxiService, anchor: Dictionary) -> Dictionary:
	var pose := Roads.road_pose(anchor.pos, anchor.dir, 1.0).translated(Vector3.UP * 0.76)
	city.guidance.sync_taxi(service, pose, true, 0.0)
	if service.is_occupied():
		var zone := city.guidance.get_node("TaxiTransit/TaxiDropoffZone") as Node3D
		_check(zone.visible and zone.position.is_equal_approx(pose.origin - Vector3.UP * 0.76), "Grounded dropoff at " + anchor.name)
	else:
		var hailer: Node3D = city.guidance._taxi_hailers[0].figure.node
		_check(hailer.is_visible_in_tree() and _passenger_clear(hailer), "Hailer clear of walls at " + anchor.name)
	service.step(0.0, anchor.pos, 0.0, true)
	var clear := true
	var event: Dictionary
	for step in 5:
		city.guidance.sync_taxi(service, pose, true, 0.0)
		var walker: Node3D = city.guidance._taxi_walker.node
		clear = clear and walker.is_visible_in_tree() and _passenger_clear(walker)
		event = service.step(TaxiService.TRANSFER_SECONDS / 5.0, anchor.pos, 0.0, true)
	_check(clear, "Clear path between door and sidewalk at " + anchor.name)
	return event


func _passenger_clear(person: Node3D) -> bool:
	var point := person.global_position
	var ground := Roads.ground_height(Vector2(point.x, point.z))
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = [game.car.get_rid()]
	query.transform.origin = point + Vector3.UP * 0.88
	var hits := game.get_world_3d().direct_space_state.intersect_shape(query)
	return point.y >= ground and hits.all(func(hit: Dictionary) -> bool: return hit.collider is City.CityActors.TrafficCar)


func _taxi_roster(service: TaxiService) -> Array:
	return service.hailers.map(func(hailer: TaxiService.TaxiHailer) -> Array:
		return [hailer.id, hailer.pickup.id, hailer.destination.id, hailer.tier])


func _verify_taxi_targets_and_horn() -> bool:
	var service := TaxiService.new()
	service.reset(Roads.taxi_poi_anchors())
	var first := service.hailers[0]
	var pickup: Vector2 = first.pickup.pos
	_check(service.target_hailer(pickup) == first and service.target_hailer(service.hailers[1].pickup.pos) == service.hailers[1], "Vacant GPS tracks the nearest unpinned fare")
	for slot in range(1, service.hailers.size() + 1):
		var expected := service.hailers[slot % service.hailers.size()]
		_check(service.cycle_target_hailer(pickup) == expected and service.pinned_hailer_id == expected.id \
			and service.target_hailer(service.hailers[1].pickup.pos) == expected, "Fare cycling pins the next waiting hailer and wraps at slot %d" % slot)
	var exact := pickup + Vector2.RIGHT * 35.0
	_check(service.honk_near(exact + Vector2.RIGHT * 0.01).is_empty() and first.excited_timer == 0.0, "Horn ignores a hailer beyond 35 m")
	_check(service.honk_near(exact) == [first] and first.excited_timer == 2.4 and service.hailers[1].excited_timer == 0.0, "Horn excites waiting hailers within 35 m inclusive")
	service.step(0.4, exact, 0.0, true)
	_check(is_equal_approx(first.excited_timer, 2.0), "Hailer excitement decays with service time")
	service.step(3.0, exact, 0.0, true)
	_check(first.excited_timer == 0.0, "Hailer excitement clamps at zero")
	return true


func _verify_taxi_transfers() -> bool:
	var service := TaxiService.new()
	service.reset(Roads.taxi_poi_anchors())
	var hailer := service.hailers[0]
	var pickup: Vector2 = hailer.pickup.pos
	var edge := pickup + Vector2.RIGHT * 5.5
	var fast_pickup := service.step(0.0, edge, 8.01, true)
	_check(fast_pickup.get("prompt", "") == "BRAKE TO PICK UP", "A taxi inside the pickup ring receives a brake prompt above the boarding speed")
	service.step(0.0, edge, 8.0, false)
	service.step(0.0, edge + Vector2.RIGHT * 0.01, 8.0, true)
	_check(service.phase == TaxiService.Phase.SEARCHING, "Taxi pickup requires ground contact, at most 8 km/h and the pickup radius")
	service.step(0.0, edge, 8.0, true)
	service.step(0.2, edge, 12.0, true)
	_check(service.phase == TaxiService.Phase.BOARDING and service.transfer_snapshot().hailer == hailer \
		and service.transfer_snapshot().progress == 0.5 and not service.is_occupied(), "Taxi boards at exactly 5.5 m and 8 km/h and keeps boarding at 12 km/h")
	service.step(0.2, edge, 12.01, true)
	_check(service.phase == TaxiService.Phase.SEARCHING and service.hailers.has(hailer) and service.active_fare == null \
		and service.transfer_snapshot().progress == 0.0, "Pulling away cancels boarding and preserves the original hailer")
	var curb: Vector2 = hailer.pickup.curb_pos
	service.step(0.0, curb, 0.0, true)
	_check(service.phase == TaxiService.Phase.BOARDING, "Grounded taxi can board from the curb anchor")
	service.step(0.4, curb, 0.0, false)
	_check(service.phase == TaxiService.Phase.SEARCHING and service.hailers.has(hailer), "Losing ground contact during boarding returns the hailer to the curb")
	service.step(0.0, edge, 0.0, true)
	service.step(0.4, edge + Vector2.RIGHT * 1.01, 0.0, true)
	_check(service.phase == TaxiService.Phase.SEARCHING and service.hailers.has(hailer), "Rolling beyond the boarding tolerance cancels the transfer")
	var pickup_event := _board_taxi(service, hailer)
	if not _check(pickup_event.get("picked_up", false) and pickup_event.destination_name == hailer.destination.name \
		and service.is_occupied() and service.active_fare == hailer and service.hailers.size() == 4 and service.trip_remaining == hailer.duration, "Completed boarding starts the fare clock and takes the hailer off the curb"):
		return false
	var dropoff: Vector2 = hailer.destination.pos
	var dropoff_edge := dropoff + Vector2.RIGHT * 6.5
	var fast_dropoff := service.step(0.0, dropoff_edge, 8.01, true)
	_check(fast_dropoff.get("prompt", "") == "BRAKE TO DROP OFF", "A taxi inside the drop-off ring receives a brake prompt above the transfer speed")
	service.step(0.0, dropoff_edge, 8.0, false)
	service.step(0.0, dropoff_edge + Vector2.RIGHT * 0.01, 8.0, true)
	_check(service.phase == TaxiService.Phase.CARRYING, "Dropoff also requires ground contact, at most 8 km/h and the dropoff radius")
	service.step(hailer.duration - 0.125, dropoff_edge, 8.0, true)
	service.step(0.2, dropoff_edge, 12.0, true)
	_check(service.phase == TaxiService.Phase.ALIGHTING and service.is_occupied() and service.trip_remaining == 0.125 \
		and service.transfer_snapshot().progress == 0.5, "Arrival at 6.5 m freezes the timer while the rider alights")
	service.step(0.2, dropoff_edge, 12.01, true)
	_check(service.phase == TaxiService.Phase.CARRYING and service.active_fare == hailer and service.fare_total == 0 \
		and service.trip_remaining == 0.125, "Pulling away cancels alighting and retains the unpaid passenger")
	service.step(0.0625, dropoff_edge, 8.0, true)
	var payout := service.step(0.4, dropoff_edge, 0.0, true)
	_check(payout.get("earned_delta", 0) == hailer.base_fare + 1 and not payout.overtime and service.delivered_total == 1 \
		and service.trip_streak == 1 and not service.is_occupied(), "Stopping again completes the full dropoff at the frozen on-time fare")
	_check(service.step(0.4, dropoff, 0.0, true).is_empty() and service.fare_total == payout.earned_delta and service.delivered_total == 1, "Remaining at the dropoff cannot pay twice")
	service.reset(Roads.taxi_poi_anchors())
	hailer = service.hailers[0]
	var curbside := pickup + pickup.direction_to(curb) * 7.0
	service.step(0.0, curbside, 0.0, true)
	var curbside_pickup := service.step(0.4, curbside, 0.0, true)
	_check(curbside_pickup.get("picked_up", false) and service.active_fare == hailer,
		"A taxi accepted for boarding on the curb side of the ring finishes the transfer at the same spot")
	return true


func _board_taxi(service: TaxiService, hailer: TaxiService.TaxiHailer) -> Dictionary:
	service.step(0.0, hailer.pickup.pos, 0.0, true)
	return service.step(0.4, hailer.pickup.pos, 0.0, true)


func _verify_taxi_payouts() -> bool:
	var service := TaxiService.new()
	service.reset(Roads.taxi_poi_anchors())
	_check(not service.register_impact(12000.0), "Impacts while vacant leave Taxi Service unaffected")
	var cases := [
		{"ratio": 0.41, "speed": 2, "smooth": 1, "bonus": 0, "streak": 1},
		{"ratio": 0.40, "speed": 1, "smooth": 0, "bonus": 0, "streak": 2},
		{"ratio": 0.75, "speed": 2, "smooth": 1, "bonus": 1, "streak": 3},
		{"ratio": 0.16, "speed": 1, "smooth": 1, "bonus": 1, "streak": 4},
		{"ratio": 0.15, "speed": 0, "smooth": 1, "bonus": 1, "streak": 5},
		{"ratio": 0.00, "speed": 0, "smooth": 0, "bonus": 0, "streak": 0},
		{"ratio": -0.01, "speed": 0, "smooth": 0, "bonus": 0, "streak": 0},
		{"ratio": 0.28, "speed": 1, "smooth": 1, "bonus": 0, "streak": 1},
	]
	var running_total := 0
	for i in cases.size():
		var expected: Dictionary = cases[i]
		var hailer := service.hailers[0]
		if not _check(_board_taxi(service, hailer).get("picked_up", false), "Taxi boards test fare %d" % (i + 1)):
			return false
		if i == 1:
			_check(not service.register_impact(11999.0) and service.register_impact(12000.0) and service.trip_rough_hits == 1, "Exactly 12000 impact strength removes the smooth ride tip")
		var old_hailers := service.hailers.duplicate()
		service.step(hailer.duration - hailer.duration * expected.ratio, hailer.destination.pos, 0.0, true)
		var payout := service.step(0.4, hailer.destination.pos, 0.0, true)
		var overtime: bool = expected.ratio <= 0.0
		var base := 2 if overtime else hailer.base_fare
		var total: int = base + expected.speed + expected.smooth + expected.bonus
		running_total += total
		_check(payout == {
			"earned_delta": total, "base_fare": base, "speed_tip": expected.speed, "smooth_tip": expected.smooth,
			"streak_bonus": expected.bonus, "overtime": overtime, "destination_name": hailer.destination.name, "tier": hailer.tier,
		} and service.trip_streak == expected.streak and service.fare_total == running_total \
			and service.delivered_total == i + 1, "Taxi payout and consecutive on-time streak match at %.0f%% remaining" % (expected.ratio * 100.0))
		if i == 2:
			_check(payout.get("earned_delta", 0) == 12 and hailer.tier == "vip", "Third consecutive on-time VIP fare can pay $12")
		_check(service.hailers.size() == 5 and service.hailers.slice(0, 4) == old_hailers \
			and service.hailers[-1].pickup.id != hailer.destination.id, "Delivery keeps the four waiting hailers and replenishes away from the dropoff")
	return true


func _verify_gameplay() -> bool:
	var hud := game.hud
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"pedal_height"] = 52
	prefs.values[&"pedal_size"] = 125
	prefs.values[&"hud_size"] = 1
	hud.preferences_applied.emit(prefs)
	_check(_navigation_hidden(), "GPS is hidden in the starting Garage")
	hud.open_free_drive_maps()
	hud._destination_buttons[DrivingHud.Destination.METRO_CITY].pressed.emit()
	await _frames(3)
	var city := game.track as City
	if not _check(city != null and game.running and game.free_drive, "Garage starts Metro City Free Drive"):
		return false
	_check(game.vehicle_index == 0 and city.active_service_mode == "free" and not hud._metro_status_panel.visible, "Rally Pickup keeps landmark exploration and hides the transit card")
	_verify_stop_scenery(city)
	if not _verify_taxi_roster(city):
		return false
	if DisplayServer.get_name() != "headless":
		await _view_outer_stops(city)
	_verify_landmark_frontage(city)
	var guidance := city.guidance
	var chevrons := guidance.get_node("RouteChevrons") as MultiMeshInstance3D
	var marker := guidance.get_node("DestinationMarker") as Node3D
	_check(city.route_assist_enabled and hud._metro_gps_button.text == _shortcut("GPS ON", "N") and hud._metro_mode_button.text == _shortcut("DEST", "L"), "Metro City starts with Route Assist ON and both shortcuts")
	_check(_no_destination(city), "Free driving starts with destination controls and no guidance")
	game.car.damage = RacingGame.REPAIR_NAVIGATION_DAMAGE
	_press_key(KEY_J)
	_check(city.repair_navigation_active and marker.visible and hud._metro_nav_panel.visible, "Repair GPS works without a landmark")
	_press_key(KEY_J)
	_check(_no_destination(city), "Cancelling repair GPS returns to free driving without a destination")
	game.car.damage = 0.0
	_tap(hud._metro_mode_button)
	_check(hud._metro_nav_panel.is_visible_in_tree(), "Tapping DEST starts landmark guidance")
	_check(hud._metro_target_label.text == LANDMARK_NAMES[0] and hud._metro_turn_icon.texture == hud._metro_turn_icons["left"] and hud._metro_turn_text.text.begins_with("TURN LEFT") and hud._metro_turn_text.text.ends_with(" m"), "Banner shows the initial maneuver, metres and landmark")
	_check(hud._map.nav_path.size() > 1 and hud._map.poi_markers.size() == 8 and hud._map.nav_color == city.nav_color, "Minimap shows the route and eight landmark markers")
	_check(chevrons.is_visible_in_tree() and chevrons.multimesh.visible_instance_count > 0 and chevrons.multimesh.instance_count == 36 and guidance.find_children("*", "MultiMeshInstance3D", false, false).size() == 1, "Road uses one visible chevron batch with capacity 36")
	_check(marker.is_visible_in_tree() and marker.get_child_count() == 2 and Vector2(marker.position.x, marker.position.z) == city.nav_target_pos, "Ring and beacon mark the selected landmark")
	await _verify_layout(Vector2i(1280, 800), 360.0)
	await _verify_layout(Vector2i(1024, 768), 266.0)
	_check(hud._metro_gps_button.focus_mode == Control.FOCUS_NONE and hud._metro_mode_button.focus_mode == Control.FOCUS_NONE, "Metro touch utility buttons leave keyboard focus alone")
	_press_key(KEY_N)
	_check(not city.route_assist_enabled and hud._metro_gps_button.text == _shortcut("GPS OFF", "N") and hud._metro_mode_button.is_visible_in_tree(), "N switches GPS off and keeps destination controls available")
	_check(hud._map.nav_path.is_empty() and hud._map.poi_markers.is_empty() and not hud._metro_nav_panel.visible and hud._message.offset_top == 77.0, "N clears minimap and banner and restores the toast position")
	_check(not chevrons.visible and chevrons.multimesh.visible_instance_count == 0 and not marker.visible, "N also hides the chevrons and destination beacon")
	_press_key(KEY_N)
	_check(city.route_assist_enabled and hud._metro_nav_panel.visible and hud._map.nav_path.size() > 1 and chevrons.visible and marker.visible, "N restores all three guidance layers")
	_tap(hud._metro_gps_button)
	_check(not city.route_assist_enabled, "Touch GPS switch disables guidance")
	_tap(hud._metro_gps_button)
	_check(city.route_assist_enabled, "Touch GPS switch restores guidance")
	for index in range(1, LANDMARK_NAMES.size()):
		var previous: PackedVector2Array = city.active_route.polyline
		_press_key(KEY_L)
		_check(city.free_landmark_index == index and city.nav_target_name == LANDMARK_NAMES[index] and hud._metro_target_label.text == LANDMARK_NAMES[index], "Destination control selects " + LANDMARK_NAMES[index])
		_check(city.active_route.valid and city.active_route.polyline != previous and hud._map.nav_path[-1] == city.active_route.polyline[-1], "Destination control recalculates immediately for " + LANDMARK_NAMES[index])
	_press_key(KEY_L)
	_check(_no_destination(city), "Cycling past the last landmark clears guidance")
	_press_key(KEY_L)
	_check(city.nav_target_name == LANDMARK_NAMES[0], "L starts again at the first landmark")
	await _verify_motion(city)
	await _verify_pause_and_restart(city)
	return await _verify_other_modes(city)


func _verify_layout(viewport_size: Vector2i, pill_width: float, transit := false) -> void:
	root.size = viewport_size
	await _frames(2)
	var hud := game.hud
	var context := "%s %s" % [RacingGame.VEHICLE_IDS[game.vehicle_index], viewport_size]
	_check(hud.size == Vector2(viewport_size), "HUD uses the requested viewport " + context)
	var center_left := (hud.size.x - pill_width) * 0.5
	var nav_bounds := hud._metro_nav_panel.get_rect()
	var status_bounds := hud._metro_status_panel.get_rect()
	var nav_top := status_bounds.end.y + 4.0 if transit else 74.0
	_check(nav_bounds.position == Vector2(center_left, nav_top) and nav_bounds.size.x == pill_width, "Centered GPS banner fits the gap at " + context)
	var button_x := hud.size.x - 211.0 - (2.0 if transit else 12.0) - 148.0
	_check(hud._metro_gps_button.get_rect() == Rect2(button_x, 24, 148, 36) and hud._metro_mode_button.get_rect() == Rect2(button_x, 66, 148, 36), "Metro utility buttons maintain map clearance at " + context)
	var obstacles: Array[Rect2] = []
	for control: Control in [hud._timing, hud._duty_panel, hud._map, hud._top_actions, hud._horn_button, hud._siren_button, hud._work_button]:
		obstacles.append(Rect2(control.position, control.size * control.scale))
	for pedal: TouchScreenButton in [hud._brake, hud._accelerator]:
		var hit_size := DrivingHud.PEDAL_HIT_SIZE * pedal.scale
		obstacles.append(Rect2(pedal.position + (DrivingHud.PEDAL_TEXTURE_SIZE * pedal.scale - hit_size) * 0.5, hit_size))
	var controls := [hud._metro_gps_button.get_rect(), hud._metro_mode_button.get_rect(), hud._metro_nav_panel.get_rect()]
	if transit:
		_check(hud._metro_status_panel.is_visible_in_tree() and status_bounds.position == Vector2(center_left, 74) and status_bounds.size.x == pill_width, "Transit card fits below the top actions at " + context)
		controls.append(status_bounds)
	var bounds := Rect2(Vector2.ZERO, hud.size)
	for control: Rect2 in controls:
		_check(bounds.encloses(control) and obstacles.all(func(other: Rect2) -> bool: return not other.intersects(control)), "Metro control stays within bounds and clears each HUD control at " + context)
		obstacles.append(control)
	_check(hud._message.offset_top == nav_bounds.end.y + 6.0 and not hud._message.get_rect().intersects(nav_bounds), "Toast clears the GPS banner at " + context)


func _verify_stop_scenery(city: City) -> void:
	for anchor in Roads.bus_stop_anchors():
		var shelter := city.get_node("StreetFurniture/BusShelter_" + String(anchor.id))
		var marking := shelter.get_node("BusGroundMarking") as Label3D
		var bay := shelter.get_node("DesignatedStopBay") as MeshInstance3D
		var sign := shelter.get_node("IlluminatedBusStopSign")
		var stop_name := sign.get_node("StopName") as Label3D
		var codes := sign.get_node("RouteCodes") as Label3D
		var routes := PackedStringArray()
		for route: Dictionary in Transit.BusService.ROUTES.values():
			if anchor.id in route.stops:
				routes.append(route.code)
		_check(bay.get_meta("size") == Vector2(4.2, 12.5) and bay.get_meta("center") == anchor.pos and marking.text == "BUS STOP", "Yellow bay and ground marking at " + anchor.name)
		_check(stop_name.text == String(anchor.name).to_upper() and codes.text == " · ".join(routes), "Illuminated sign lists the stop and its routes at " + anchor.name)
		var figures: Array = city.guidance._bus_visuals[anchor.id].queue
		_check(figures.all(func(figure: Dictionary) -> bool: return _passenger_clear(figure.node)), "All six queue positions clear of walls and shelter at " + anchor.name)
		var visible := figures.filter(func(figure: Dictionary) -> bool: return figure.node.is_visible_in_tree())
		var direction: Vector2 = anchor.dir
		var right := Roads.right_of(direction)
		var sign_point := Vector2(sign.position.x, sign.position.z)
		var queue_head := figures[0].node as Node3D
		var queue_point := Vector2(queue_head.position.x, queue_head.position.z)
		var highlight := city.guidance._bus_visuals[anchor.id].highlight as Node3D
		_check(Vector2(highlight.position.x, highlight.position.z) == anchor.pos and shelter.get_meta("curb_pos") == anchor.curb_pos \
			and right.dot(sign_point - anchor.curb_pos) > 0.0 and right.dot(queue_point - anchor.curb_pos) > 0.0, "Sign, waiting queue and highlight share the service bay on the right at " + anchor.name)
		_check(figures.size() == 6 and visible.size() == 3 and city.guidance._bus_visuals[anchor.id].bodies.visible_instance_count == 3 and not city.guidance._bus_visuals[anchor.id].highlight.visible, "Decorative stop has three waiting passengers in a six-figure pool at " + anchor.name)


func _verify_landmark_frontage(city: City) -> void:
	var landmarks := Roads.landmarks()
	var fountain := city.get_node("MetroPlazaFountain") as Node3D
	var midtown: Vector2 = landmarks[0].pos
	_check(is_equal_approx(midtown.x, fountain.position.x) and absf(midtown.y - City.CityLayout.PLAZA.end.y) <= 18.0, "Midtown Plaza leads to the road beside the fountain plaza")
	var tower := city.get_node("CityBuildings/CityBuilding_000") as StaticBody3D
	var tower_shape := (tower.get_child(0) as CollisionShape3D).shape as BoxShape3D
	var financial: Vector2 = landmarks[1].pos
	var west_frontage := Vector2(tower.position.x - tower_shape.size.x * 0.5, tower.position.z)
	_check(financial.x < west_frontage.x and financial.distance_to(west_frontage) <= 18.0, "Financial Core leads to the west frontage of Metro Tower")
	var museum: Vector2 = landmarks[5].pos
	var plaza := City.CityLayout.MUSEUM_PLAZA
	var hall := city.get_node("ArtsMuseumPlaza/MuseumLowerHall") as StaticBody3D
	var hall_shape := (hall.get_child(0) as CollisionShape3D).shape as BoxShape3D
	_check(museum.x >= plaza.position.x and museum.x < hall.position.x - hall_shape.size.x * 0.5 \
		and absf(museum.y - plaza.position.y) <= 18.0, "Arts Museum leads to the plaza approach beside the hall")


func _verify_motion(city: City) -> void:
	var previous: PackedVector2Array = city.active_route.polyline
	var across_town := Vector3(-60, 0.76, 112)
	var deviation := Roads.analyze_maneuver(city.active_route, Vector2(across_town.x, across_town.z), Vector2.UP)
	_check(deviation.off_route_m > 14.0 and city._nav_recalc_remaining > 0.20, "Off-route scenario starts before the scheduled replan")
	game.car.reset_to(Transform3D(Basis.IDENTITY, across_town))
	await _frames(2)
	_check(city.active_route.polyline != previous and city.active_route.polyline[0].distance_to(Vector2(-60, 112)) < 1.0, "Leaving the route replans in the next frame")
	var approach := Vector3(city.nav_target_pos.x - 22.0, 0.76, city.nav_target_pos.y + 3.0)
	game.car.reset_to(Transform3D(Basis(Vector3.UP, -PI * 0.5), approach))
	await _frames(6)
	_check(not city.nav_arrived and game.hud._metro_turn_icon.texture == game.hud._metro_turn_icons["arrive"], "Approaching the landmark shows arriving before entering the arrival zone")
	var first_origin: Vector2 = city.active_route.polyline[0]
	Input.action_press("accelerate")
	for frame in 90:
		await process_frame
		if city.nav_arrived:
			break
	Input.action_release("accelerate")
	var hud := game.hud
	var car_point := Vector2(game.car.position.x, game.car.position.z)
	_check(city.active_route.polyline[0].distance_to(first_origin) > 0.1, "Driving forward refreshes A* on its timed cadence")
	_check(city.nav_arrived and car_point.distance_to(city.nav_target_pos) <= 18.0 and game.car.position.x > approach.x + 2.0, "Driving into the 18 metre zone arrives at the landmark")
	_check(hud._message.is_visible_in_tree() and hud._message.text == "ARRIVED  ·  MIDTOWN PLAZA" and game.audio._cues["stamp"].playing, "Arrival plays the stamp cue and shows its toast")
	await _frames(2)
	_check(city.nav_arrived and not hud._metro_navigation.just_arrived, "The arrival event fires once for the selected landmark")


func _verify_pause_and_restart(city: City) -> void:
	var hud := game.hud
	var phase: float = city.guidance._phase
	_press_key(KEY_P)
	await _frames(12)
	_check(not game.running and hud._overlay_kind == "pause" and _navigation_hidden(), "Pause hides all Metro HUD controls and map guidance")
	_check(city.guidance._phase == phase, "Pause freezes the chevron wave")
	_press_key(KEY_N)
	_press_key(KEY_L)
	_check(city.route_assist_enabled and city.free_landmark_index == 0, "Navigation shortcuts are inactive while paused")
	_press_key(KEY_P)
	await _frames(2)
	_check(game.running and city.guidance._phase != phase and hud._metro_nav_panel.visible, "Resume restores navigation and advances the wave")
	await _verify_activity_destination(city, false)
	_press_key(KEY_L)
	_press_key(KEY_N)
	city.set_activity_destination(Vector2(-60, 760), "Service target", Color.SEA_GREEN)
	_press_key(KEY_R)
	_check(city.route_assist_enabled and not city.nav_arrived and city.guidance._phase == 0.0, "Restart resets GPS, arrival and animation state")
	_check(_no_destination(city), "Restart clears activity and previously selected landmark guidance")


func _verify_activity_destination(city: City, bus: bool) -> void:
	var hud := game.hud
	var usual_target := city.nav_target_name
	var usual_color := city.nav_color
	var mode_label := city.nav_mode_button_label
	var target := Vector2(-60, 760)
	var marker := city.guidance.get_node("DestinationMarker") as Node3D
	city.set_activity_destination(target, "Service target", Color.SEA_GREEN)
	await _frames(2)
	_check(city.nav_bus_only == bus and _follows_roads(city.active_route, bus) and hud._map.nav_path[-1] == target \
		and hud._map.nav_path == city.guidance._path and hud._map.nav_color == Color.SEA_GREEN, "Activity guides the current vehicle over permitted roads to its own target")
	_check(hud._map.poi_markers == [{"pos": target, "color": Color.SEA_GREEN, "kind": "destination"}] \
		and Vector2(marker.position.x, marker.position.z) == target and marker.visible and hud._metro_target_label.text.begins_with("Service target"), "Activity has its own marker on the map, ground and HUD")
	_press_key(KEY_L)
	_check(city.nav_target_pos == target and not hud._metro_mode_button.visible, "Destination control respects the active activity")
	_press_key(KEY_N)
	_check(hud._map.nav_path.is_empty() and not marker.visible and city.guidance._path.is_empty(), "GPS switch hides the activity path and marker")
	_press_key(KEY_N)
	city.clear_activity_destination()
	await _frames(2)
	_check(city.nav_target_name == usual_target and city.nav_color == usual_color and hud._metro_nav_panel.visible \
		and hud._metro_mode_button.visible and hud._metro_mode_button.text == _shortcut(mode_label, "L"), "Ending the activity restores the current vehicle's guidance")


func _isolate_moving_traffic(city: City) -> void:
	var traffic := city.actors.traffic_root
	for body in traffic.get_children():
		game.car.add_collision_exception_with(body)
	if not traffic.child_entered_tree.is_connected(game.car.add_collision_exception_with):
		traffic.child_entered_tree.connect(game.car.add_collision_exception_with)


func _verify_hud_cycle(city: City, codes: Array) -> void:
	var hud := game.hud
	for code: String in codes:
		_tap(hud._metro_mode_button)
		_check(city.bus_service.active_route().code == code and city.nav_target_name == ROUTE_STARTS[code]
			and city.nav_bus_only and hud._metro_service_badge.text == code and hud._metro_mode_button.text == _shortcut(code, "L")
			and hud._metro_target_label.text.begins_with(ROUTE_STARTS[code]), "HUD switches to %s at %s" % [code, ROUTE_STARTS[code]])


func _verify_bus_activation(city: City, vehicle_index: int) -> bool:
	_isolate_moving_traffic(city)
	var hud := game.hud
	var context: String = RacingGame.VEHICLE_IDS[vehicle_index]
	if not _check(game.running and game.vehicle_index == vehicle_index and city.active_service_mode == "bus", "%s activates transit from the Garage" % context):
		return false
	var next := city.bus_service.next_stop_anchor()
	_check(city.nav_bus_only and city.nav_target_pos == next.pos and _bus_route_approaches(city.active_route, next), "%s GPS uses bus-permitted roads to the first bay" % context)
	_check(hud._metro_service_badge.text == "M1" and hud._metro_service_fare.text == "$0" and hud._metro_service_occupancy.text == "0 / 12" and hud._metro_status_panel.visible, "%s opens the shared card at M1, $0 and 0 / 12" % context)
	_check(hud._map.nav_color == City.BUS_ROUTE_COLOR and hud._metro_mode_button.text == _shortcut("M1", "L") and city.guidance._bus_visuals[next.id].highlight.visible, "%s highlights its next stop in the map and on the road" % context)
	await _verify_layout(Vector2i(1280, 800), 360.0, true)
	await _verify_layout(Vector2i(1024, 768), 286.0, true)
	_press_key(KEY_N)
	_check(hud._metro_status_panel.visible and not hud._metro_nav_panel.visible and hud._map.nav_path.is_empty(), "%s keeps its service status with GPS off" % context)
	_press_key(KEY_N)
	_check(hud._metro_nav_panel.visible and hud._map.nav_path.size() > 1, "%s restores its GPS path" % context)
	return true


func _verify_bus_driving(city: City) -> bool:
	var hud := game.hud
	var service := city.bus_service
	var midtown := service.stop_state("midtown_plaza")
	var financial := service.stop_state("financial_core")
	var walker := city.guidance._bus_walker.node as Node3D
	await _frames(8)
	if not _check(await _drive_bus_guidance(city, 1250), "Metro Bus follows GPS from the Midtown spawn and brakes in the first bay"):
		return false
	if not _check(service.phase == Transit.BusService.Phase.BOARDING and service.perfect_stop and service.current_stop_id == midtown.anchor.id and walker.visible, "Grounded Metro Bus begins a perfect stop and shows the boarding walker, phase %s at %s facing %s" % [service.phase, _car_point(), -game.car.global_basis.z]):
		return false
	var queue: Array = city.guidance._bus_visuals[midtown.anchor.id].queue
	var waiting_bodies: MultiMesh = city.guidance._bus_visuals[midtown.anchor.id].bodies
	_check(waiting_bodies.visible_instance_count == midtown.waiting.size() - 1 and not queue[0].node.visible and queue[1].node.visible and queue[1].right_arm.rotation.z > 2.0 and hud._metro_service_detail.text == "BOARDING", "Queue head walks while the other waiting passengers wave and the card shows boarding")
	var start_walk := walker.position
	await _frames(4)
	_check(walker.position.distance_to(start_walk) > 0.05 and service.transfer_progress > 0.0, "Boarding walker advances from the queue toward the bus door")

	var elapsed := service.elapsed
	var rush_time := service._rush_elapsed
	var refill_time := financial.refill_timer
	var transfer := service.transfer_snapshot()
	var walker_pose := walker.transform
	var visual_elapsed := city.guidance._bus_elapsed
	_press_key(KEY_P)
	await _frames(24)
	_check(not game.running and _navigation_hidden(), "Pause hides the bus card, map guidance and Metro controls")
	_check(service.elapsed == elapsed and service._rush_elapsed == rush_time and financial.refill_timer == refill_time and service.transfer_snapshot() == transfer, "Pause freezes transfer, refill and Rush Hour timers")
	_check(walker.transform == walker_pose and city.guidance._bus_elapsed == visual_elapsed, "Pause freezes the 3D boarding walker and queue animation")
	_press_key(KEY_P)
	if not _check(await _wait_service_frames(func() -> bool: return service.stop_completed, 70), "Resuming finishes the first stop"):
		return false
	_check(service.onboard.size() == 3 and midtown.waiting.is_empty() and service.fare_total == 0 and not walker.visible, "Midtown boards its three initial riders and collects no fare")
	_check(hud._message.text == "PERFECT STOP · ALL ABOARD" and game.audio._cues["split"].playing and hud._metro_service_occupancy.text == "3 / 12", "Perfect stop plays the split cue and updates occupancy")
	_check(city.nav_target_name == "Financial Core" and _bus_route_approaches(city.active_route, financial.anchor), "Completed Midtown stop directs the bus to the correct approach at Financial Core")
	_check(hud._map.poi_markers.any(func(marker: Dictionary) -> bool: return marker.kind == "bus_next" and marker.dropoffs == 2) \
		and hud._map.poi_markers.any(func(marker: Dictionary) -> bool: return marker.kind == "bus_dropoff" and marker.dropoffs == 1), "Map distinguishes the next bay and its two dropoffs from an upcoming single dropoff")
	_verify_bus_wrong_way_recovery(city, financial.anchor)

	if not _check(await _drive_bus_guidance(city, 6800, 6.8), "Metro Bus follows the recommended right-hand lanes from Midtown to Financial Core and brakes inside the second bay"):
		return false
	_check(game.car.damage == 0.0 and service.phase == Transit.BusService.Phase.ALIGHTING and service.fare_total == 0 and walker.visible and hud._metro_service_detail.text == "ALIGHTING", "Financial Core begins alighting before boarding or taking fares")
	var door := game.car.global_position + game.car.global_basis.x * 1.45
	_check(walker.position.distance_to(door) < 0.5, "Alighting walker starts at the right-side bus door")
	var midtown_figures: Array = city.guidance._bus_visuals[midtown.anchor.id].queue
	_check(midtown.rush_active and midtown.waiting.size() == 6 and waiting_bodies.visible_instance_count == 6 and midtown_figures.all(func(figure: Dictionary) -> bool: return figure.node.visible) \
		and city.guidance._bus_visuals[midtown.anchor.id].accent.visible \
		and hud._map.poi_markers.any(func(marker: Dictionary) -> bool: return marker.kind == "bus_rush" and marker.pos == midtown.anchor.pos), "The in-drive Rush Hour surge shows six waiting actors, a bay accent and a minimap marker")
	var waiting_before := financial.waiting.size()
	if not _check(await _wait_service_frames(func() -> bool: return service.fare_total == 1, 25), "The first Financial Core delivery earns one dollar"):
		return false
	_check(hud._metro_service_fare.text == "$1" and hud._metro_fare_pop.visible and hud._metro_fare_pop.text == "+$1" and game.audio._cues["stamp"].playing, "Delivery updates the HUD fare, flashes +$1 and plays the stamp cue")
	var second := service.current_passenger
	var before_departure := service.onboard.size()
	Input.action_release("brake")
	Input.action_press("accelerate_max")
	var pulled_away := await _wait_service_frames(func() -> bool: return service.phase == Transit.BusService.Phase.DRIVING, 25)
	Input.action_release("accelerate_max")
	Input.action_press("brake")
	if not _check(pulled_away and game.car.speed_kph > Transit.BusService.LEAVE_SPEED_KPH and service.fare_total == 1 and service.onboard.size() == before_departure and service.onboard.has(second) and financial.waiting.size() == waiting_before and not walker.visible, "Accelerating away cancels the second alighting walk and keeps that rider aboard"):
		return false
	var prior_streak := service.smooth_streak
	if not _check(await _wait_service_frames(func() -> bool: return service.stop_completed, 180), "Braking again resumes and completes the remaining transfers, at %s, phase %d, %d waiting" % [_car_point(), service.phase, financial.waiting.size()]):
		return false
	_check(service.fare_total == 2 and service.delivered_total == 2 and not service.onboard.has(second) and hud._metro_service_fare.text == "$2" and financial.waiting.is_empty(), "Financial Core pays exactly $2 for two riders before boarding its waiting queue")
	var award := int(service.perfect_stop)
	_check(service.perfect_stops == 1 + award and service.smooth_streak == prior_streak + award \
		and hud._metro_service_streak.visible == (service.smooth_streak >= 2), "Financial Core gives the stop award and HUD streak badge that match the final alignment")
	var ground := city.get_node("MetroCityTerrain/MetroCityGroundBody") as PhysicsBody3D
	game.car.free_drive_impact.emit(ground, Transit.BusService.ROUGH_IMPACT_STRENGTH, Vector3.RIGHT)
	await _frames(2)
	_check(service.smooth_streak == 0 and service.fare_total == 2 and not hud._metro_service_streak.visible and hud._message.text == "HOLD ON!  ·  ROUGH BUMP", "Rough-impact signal breaks the streak and shows its toast while retaining fares")

	var riders := service.onboard.duplicate()
	_press_key(KEY_L)
	_check(service.active_route().code == "M2" and city.nav_target_name == "Old Town Market" and hud._metro_service_badge.text == "M2" and hud._message.text == "M2 DIAGONAL EXPRESS", "L selects M2, updates the card and redirects GPS")
	_press_key(KEY_L)
	_check(service.active_route().code == "M3" and city.nav_target_name == "Central Terminal" and service.onboard == riders and hud._metro_service_fare.text == "$2", "L selects M3 while retaining the existing riders and fares")
	_verify_hud_cycle(city, ["M4", "M5", "M6", "M7", "M1"])
	_check(service.onboard == riders and hud._metro_service_fare.text == "$2", "Outer route switches preserve riders and fare")
	Input.action_release("brake")
	_press_key(KEY_L)
	_press_key(KEY_P)
	_tap(hud._resume_button)
	_check(game.running and hud._metro_service_badge.text == "M2" and hud._message.visible and hud._message.text == "M2 DIAGONAL EXPRESS", "Pause and Resume preserve the current route and its active toast")
	_press_key(KEY_P)
	var restart := (hud._pages["pause"] as Control).find_children("*", "Button", false, false).filter(func(button: Button) -> bool: return button.text == "RESTART").front() as Button
	_tap(restart)
	_check(game.running and hud._metro_service_badge.text == "M1" and not hud._message.visible and hud._message.text.is_empty(), "Pause menu Restart clears the previous bus route toast")
	_check(city.active_service_mode == "bus" and service.elapsed == 0.0 and service.fare_total == 0 and service.onboard.is_empty() and service.phase == Transit.BusService.Phase.DRIVING, "Restart restores empty Bus Service on M1")
	_check(service.all_stops().all(func(stop: Transit.BusService.StopState) -> bool: return stop.waiting.size() == 3 and not stop.rush_active) \
		and _car_point().distance_to(Vector2(62.4, 112)) < 1.0 and not walker.visible and hud._metro_service_fare.text == "$0", "Restart restores the spawn, all initial queues, the walker and $0 on the card")
	return true


func _car_point() -> Vector2:
	return Vector2(game.car.global_position.x, game.car.global_position.z)


func _verify_bus_wrong_way_recovery(city: City, target: Dictionary) -> void:
	var original := city.active_route
	var opposing_lane := Vector3(-52.0, 0.75, -65.5)
	var opposing_point := Vector2(opposing_lane.x, opposing_lane.z)
	var stale := Roads.analyze_maneuver(original, opposing_point, Vector2.LEFT)
	_check(stale.off_route_m < City.OFF_ROUTE_DISTANCE and stale.path_heading.dot(Vector2.LEFT) < -0.67, "A westbound bus close to the eastbound Financial Core route needs a heading-based recalculation")
	var rerouted := city.step_navigation(opposing_lane, Vector3.LEFT, City.ROUTE_RECALC_INTERVAL)
	var points: PackedVector2Array = rerouted.polyline
	_check(_bus_route_approaches(city.active_route, target) and points.size() > 1 \
		and points[0].direction_to(points[1]).dot(Vector2.LEFT) > 0.9, "A bus in the opposing lane continues forward before returning to the eastbound Financial Core bay")
	city.active_route = original
	game._update_metro_navigation(city, 0.0)


func _drive_bus_guidance(city: City, frame_limit: int, cruise_speed := 5.8, inner_loop := false) -> bool:
	var route: PackedVector2Array = game.hud._map.nav_path
	var target := city.bus_service.next_stop_anchor()
	if not _check(route.size() > 1 and route[-1] == target.pos and route == city.guidance._path, "The minimap and ground arrows guide the bus to " + target.name):
		return false
	var curve := Curve2D.new()
	for point in route:
		curve.add_point(point)
	return await _drive_service_stop(curve, frame_limit, Transit.BusService.STOP_SPEED_KPH, cruise_speed, target.dir, inner_loop)


func _drive_service_stop(curve: Curve2D, frame_limit: int, stop_speed := Transit.BusService.STOP_SPEED_KPH, cruise_speed := 5.8, stop_heading := Vector2.ZERO, inner_loop := false) -> bool:
	var length := curve.get_baked_length()
	var braking := false
	var stopped := false
	var progress := 0.0
	for frame in frame_limit:
		var point := _car_point()
		var distance := curve.get_closest_offset(point)
		if inner_loop:
			if absf(distance - progress) > 5.0:
				var start := curve.sample_baked(progress)
				var ahead := curve.sample_baked(minf(progress + 1.0, length))
				distance = progress + clampf((point - start).dot(start.direction_to(ahead)), 0.0, 1.0)
			progress = maxf(progress, distance)
		var remaining := length - distance
		var forward := Vector2(-game.car.global_basis.z.x, -game.car.global_basis.z.z).normalized()
		var approach := smoothstep(8.0, 27.0, remaining) if inner_loop else 0.0
		var lead := 4.2 + 2.6 * approach
		var aim := curve.sample_baked(minf(distance + lead, length), true) + stop_heading * maxf(0.0, lead - remaining)
		aim -= Roads.right_of(curve.sample_baked(distance).direction_to(aim)) * (1.6 * approach)
		var steering := clampf(forward.angle_to(point.direction_to(aim)) * 3.1, -1.0, 1.0)
		Input.action_release("steer_left")
		Input.action_release("steer_right")
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		Input.action_release("accelerate")
		Input.action_release("brake")
		braking = braking or remaining <= 1.35
		var speed := game.car.speed_kph / 3.6
		var requested_speed := cruise_speed if remaining > 12.0 else 4.4
		var red := false
		if inner_loop and (absf(steering) > 0.3 or forward.dot(point.direction_to(curve.sample_baked(minf(distance + 16.0, length)))) < 0.985):
			requested_speed = minf(requested_speed, 5.8)
		if game.metro_rules_active:
			var ahead := curve.sample_baked(minf(distance + 20.0, length))
			if remaining < 22.0 or absf(steering) > 0.3 or forward.dot(point.direction_to(ahead)) < 0.985:
				requested_speed = minf(requested_speed, 6.0)
			var signals := game._traffic_rules
			if signals.color == City.CityActors.SignalColor.RED or signals.color == City.CityActors.SignalColor.AMBER:
				var gap := Roads.stop_line_distance(signals.approach, signals.front_position(game.car), forward)
				red = gap >= 0.0 and gap <= 14.0
		if braking or red:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("accelerate", clampf((requested_speed - speed) * 0.75, 0.01, 1.0))
		elif speed > requested_speed + 0.3:
			Input.action_press("brake", clampf((speed - requested_speed) * 0.4, 0.2, 1.0))
		await process_frame
		stopped = braking and game.car.grounded and game.car.speed_kph <= stop_speed
		if stopped or game.car.damage >= 1.0 or game._road_crash.active or game._road_response != null:
			break
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	if not stopped:
		Input.action_release("brake")
	await process_frame
	return stopped


func _wait_service_frames(condition: Callable, frame_limit: int) -> bool:
	for frame in frame_limit:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _verify_taxi_gameplay(city: City) -> bool:
	var hud := game.hud
	var service := city.taxi_service
	var taxi_root := city.guidance.get_node("TaxiTransit") as Node3D
	if not _check(game.running and game.vehicle_index == TAXI_INDEX and city.active_service_mode == "taxi", "Metro Taxi enters Taxi Service through the Metro City Garage"):
		return false
	var first := service.hailers[0]
	_check(taxi_root.is_visible_in_tree() and taxi_root.get_child_count() == 7 and hud._map.poi_markers.size() == 5, "Taxi presents five roadside hailer slots and five minimap markers")
	for slot in service.hailers.size():
		var hailer := service.hailers[slot]
		var visual := city.guidance._taxi_hailers[slot]
		var color: Color = City.Guidance.TAXI_TIER_COLORS[hailer.tier]
		var beacon_color: Color = visual.beacon.material_override.albedo_color
		_check(visual.root.name == "TaxiHailer_%d" % slot and visual.figure.node.is_visible_in_tree() and visual.figure.right_arm.rotation.z > 1.8 \
			and visual.ring.is_visible_in_tree() and visual.beacon.is_visible_in_tree() and Color(beacon_color, 1.0) == color \
			and hud._map.poi_markers[slot] == {"pos": hailer.pickup.pos, "color": color, "kind": "taxi_hail_" + hailer.tier}, "Roadside figure waves next to a tier-colored beacon and minimap marker at " + hailer.pickup.name)
	_check(city.guidance._bus_visuals.values().all(func(visual: Dictionary) -> bool:
		return visual.queue[0].node.is_visible_in_tree() and not visual.highlight.visible and not visual.accent.visible), "Taxi mode keeps decorative bus queues without bay highlights")
	_check(not city.nav_bus_only and city.nav_target_pos == first.pickup.pos and city.nav_color == City.TAXI_VACANT_COLOR \
		and hud._metro_mode_button.text == _shortcut("FARE", "L") and hud._metro_service_badge.text == "TAXI" \
		and hud._metro_service_occupancy.text == "VACANT" and hud._metro_service_detail.text == "5 HAILERS · MIDTOWN CINEMA", "Vacant HUD card and GPS identify the closest fare")
	await _verify_layout(Vector2i(1280, 800), 360.0, true)
	_verify_taxi_layout_preferences()
	await _verify_layout(Vector2i(1024, 768), 286.0, true)
	_verify_taxi_layout_preferences()

	_press_key(KEY_L)
	_check(service.pinned_hailer_id == service.hailers[1].id and city.nav_target_name == service.hailers[1].pickup.name, "L pins the next waiting fare and refreshes GPS")
	_tap(hud._metro_mode_button)
	_check(service.pinned_hailer_id == service.hailers[2].id and service.hailers[2].tier == "vip", "HUD FARE selects the VIP hailer")
	_press_key(KEY_L)
	var alley_start: Vector2 = Roads.node_by_id("old_alley_e").pos
	city.step_navigation(Vector3(alley_start.x, 0.0, alley_start.y), Vector3.FORWARD, 0.0)
	_check(city.nav_target_name == "Market Hall" and city.active_route.valid and "old_alley_w__old_alley_e" in city.active_route.edge_ids \
		and city.active_route.distance_m < Roads.compute_route(alley_start, city.nav_target_pos, true).distance_m, "Taxi GPS to Market Hall uses a shorter Old Town alley route")
	_press_key(KEY_L)
	_press_key(KEY_L)
	_check(service.pinned_hailer_id == first.id and city.nav_target_name == first.pickup.name, "L wraps to the first hailer")

	_isolate_moving_traffic(city)
	var completed := await _verify_taxi_trip(city)
	Input.action_release("brake")
	if not completed:
		return false
	_press_key(KEY_P)
	hud.selection_requested.emit()
	var lens := (game.car._fleet_bodywork as ArcadeCar.VEHICLE_BODYWORK).taxi_sign_lens
	_check(hud._overlay_kind == "start" and _navigation_hidden() and hud._metro_service_status.is_empty() and not taxi_root.is_visible_in_tree() \
		and service.active_fare == null and service.hailers.size() == 5 and lens.albedo_color == Color("ffe4a0"), "Returning to Garage while occupied clears Taxi Service and restores the Vacant roof sign")
	hud._fly_button.pressed.emit()
	hud._vehicle_flight_button.pressed.emit()
	await _frames(2)
	var world := game.flight.world as City
	_check(game.flight.vehicle == game.car and world != null and world.for_flight and world.taxi_service == null \
		and world.find_child("TaxiTransit", true, false) == null and _navigation_hidden(), "Metro Taxi in Flight has no taxi service, roadside visuals or HUD")
	_press_key(KEY_P)
	hud.flight_garage_requested.emit()
	return true


func _verify_taxi_layout_preferences() -> void:
	var hud := game.hud
	var preferences := DrivingPreferences.new()
	preferences.values.assign(game._driving_preferences.values)
	var overlaps: Array[Vector3i] = []
	var controls := [hud._metro_status_panel, hud._metro_nav_panel, hud._metro_gps_button, hud._metro_mode_button]
	for height in range(52, 69, 2):
		preferences.values[&"pedal_height"] = height
		for pedal_size in range(75, 126, 5):
			preferences.values[&"pedal_size"] = pedal_size
			for hud_size in range(2):
				preferences.values[&"hud_size"] = hud_size
				hud.set_preferences(preferences)
				var obstacles: Array[Rect2] = []
				for control: Control in [hud._timing, hud._map, hud._top_actions, hud._horn_button, hud._siren_button, hud._work_button, hud._speed_group]:
					if control.is_visible_in_tree():
						obstacles.append(control.get_global_rect())
				for pedal: TouchScreenButton in [hud._brake, hud._accelerator]:
					var hit_size := DrivingHud.PEDAL_HIT_SIZE * pedal.scale
					obstacles.append(Rect2(pedal.position + (DrivingHud.PEDAL_TEXTURE_SIZE * pedal.scale - hit_size) * 0.5, hit_size))
				for control: Control in controls:
					var rect := control.get_global_rect()
					if not Rect2(Vector2.ZERO, hud.size).encloses(rect) or obstacles.any(func(other: Rect2) -> bool: return rect.intersects(other)):
						overlaps.append(Vector3i(height, pedal_size, hud_size))
						break
					obstacles.append(rect)
	hud.set_preferences(game._driving_preferences)
	_check(overlaps.is_empty(), "Taxi HUD clears the pedals, speedometer and other controls at %s for all 198 layout settings (overlaps %s)" % [hud.size, overlaps.slice(0, 3)])


func _verify_taxi_trip(city: City) -> bool:
	var hud := game.hud
	var service := city.taxi_service
	var hailer := service.hailers[0]
	var initial := _taxi_roster(service)
	var lens := (game.car._fleet_bodywork as ArcadeCar.VEHICLE_BODYWORK).taxi_sign_lens
	var dropoff := city.guidance.get_node("TaxiTransit/TaxiDropoffZone") as Node3D
	var walker := city.guidance.get_node("TaxiTransit/TaxiTransferWalker") as Node3D
	if not _check(await _drive_taxi_to_pickup(city, hailer, true), "Metro Taxi reaches Midtown Cinema under normal steering, throttle and brake inputs"):
		return false
	if not _check(service.phase == TaxiService.Phase.BOARDING and game.car.speed_kph <= 8.0 and game.car.grounded and walker.is_visible_in_tree() \
		and not city.guidance._taxi_hailers[0].figure.node.visible and hud._metro_service_detail.text == "PICKING UP", "Braking inside the pickup ring starts the curb-to-door walk"):
		return false
	var on_curb := walker.position
	await _frames(4)
	_check(walker.position.distance_to(on_curb) > 0.05 and service.transfer_snapshot().progress > 0.0, "Boarding walker advances toward the taxi door")
	var transfer := service.transfer_snapshot()
	var walker_pose := walker.transform
	var elapsed := service.elapsed
	_press_key(KEY_P)
	await _frames(25)
	_check(not game.running and _navigation_hidden() and service.elapsed == elapsed and service.transfer_snapshot() == transfer \
		and walker.transform == walker_pose, "Pause freezes the boarding transfer, timer and animation")
	_press_key(KEY_P)
	if not _check(await _wait_service_frames(service.is_occupied, 75), "Resuming completes the taxi pickup"):
		return false
	_check(lens.albedo_color == Color("ff7a48") and lens.emission == Color("ff7a48") and is_equal_approx(lens.emission_energy_multiplier, 0.22), "Aboard passenger switches the roof sign to Occupied")
	_check(hud._message.text == "PASSENGER ABOARD  ·  HARBOR CAFE" and game.audio._cues["split"].playing \
		and hud._metro_service_badge.text == "SHORT $3" and hud._metro_service_occupancy.text.ends_with(" s"), "Boarding plays the split cue and displays the destination, tier and countdown")
	_check(city.nav_target_pos == hailer.destination.pos and city.nav_color == City.TAXI_CARRYING_COLOR and not city.nav_bus_only \
		and hud._map.poi_markers.size() == 1 and hud._map.poi_markers[0].kind == "taxi_dropoff", "Occupied GPS and minimap switch to the destination")
	var ring := dropoff.get_node("CheckeredRing") as MeshInstance3D
	var colors: PackedColorArray = (ring.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var beam := dropoff.get_node("Beacon") as MeshInstance3D
	_check(dropoff.is_visible_in_tree() and Vector2(dropoff.position.x, dropoff.position.z) == hailer.destination.pos \
		and is_equal_approx(ring.get_aabb().size.x, 13.0) and Color("f8c23a") in colors and Color("28d8c8") in colors \
		and beam.is_visible_in_tree() and city.guidance._taxi_hailers.all(func(visual: Dictionary) -> bool: return not visual.beacon.is_visible_in_tree()), "Occupied taxi sees the gold-and-teal 6.5 m dropoff ring and beam while waiting beacons hide")
	_press_key(KEY_L)
	_check(city.nav_target_pos == hailer.destination.pos and service.pinned_hailer_id == -1, "Fare cycling leaves the destination locked while occupied")
	var before_pause := service.trip_remaining
	var glow: Color = beam.material_override.albedo_color
	_press_key(KEY_P)
	await _frames(30)
	_check(service.trip_remaining == before_pause and beam.material_override.albedo_color == glow, "Pause freezes the occupied countdown and destination glow")
	_press_key(KEY_P)
	await _frames(4)
	_check(service.trip_remaining < before_pause and beam.material_override.albedo_color != glow, "Resume advances the countdown and pulses the destination beam")

	var to_harbor := Curve2D.new()
	to_harbor.add_point(_car_point(), Vector2.ZERO, Vector2(8, 0))
	to_harbor.add_point(Vector2(140, 64.2), Vector2(-11, 0), Vector2(23, 0))
	to_harbor.add_point(Vector2(207, 64.2), Vector2(-23, 0), Vector2(11, 0))
	to_harbor.add_point(Vector2(228, 82), Vector2(-3.3, -7), Vector2(4.8, 13))
	to_harbor.add_point(Vector2(242, 121), Vector2(-4, -9), Vector2(6, 7))
	to_harbor.add_point(Vector2(274, 155), Vector2(-9, -9), Vector2(4, 6))
	to_harbor.add_point(hailer.destination.pos, -hailer.destination.dir * 8.0)
	if not _check(await _drive_service_stop(to_harbor, 2350, 8.0, 11.0), "Metro Taxi drives continuously to Harbor Cafe and brakes inside the dropoff ring at %s" % _car_point()):
		return false
	var door := game.car.global_position + game.car.global_basis.x * 1.15
	_check(service.phase == TaxiService.Phase.ALIGHTING and walker.is_visible_in_tree() and walker.position.distance_to(door) < 0.6 \
		and hud._metro_service_detail.text == "DROPPING OFF" and service.fare_total == 0, "Alighting starts at the right-side door before payment")
	var arrival_time := service.trip_remaining
	if not _check(await _wait_service_frames(func() -> bool: return service.delivered_total == 1, 60), "Passenger finishes alighting at Harbor Cafe"):
		return false
	_check(service.fare_total == 6 and game.car.damage == 0.0 and service.trip_streak == 1 and hud._metro_service_fare.text == "$6" \
		and hud._metro_fare_pop.is_visible_in_tree() and hud._metro_fare_pop.text == "+$6" and hud._metro_service_streak.text == "×1" \
		and hud._message.text == "+$6  ·  $3 + $2 FAST + $1 SMOOTH" and game.audio._cues["stamp"].playing, \
		"A fast smooth short fare pays $6 with the correct HUD flash, streak, breakdown and sound (%.2f s remaining, damage %.3f, total %d, flash %s, streak %s, toast %s, cue %s)" % [
			arrival_time, game.car.damage, service.fare_total, hud._metro_fare_pop.text, hud._metro_service_streak.text, hud._message.text, game.audio._cues["stamp"].playing,
		])
	_check(service.hailers.size() == 5 and hud._map.poi_markers.size() == 5 and not dropoff.visible and not walker.visible \
		and lens.albedo_color == Color("ffe4a0") and lens.emission == Color("ffe4a0") and is_equal_approx(lens.emission_energy_multiplier, 0.78), "Delivery restores the five hailer beacons and the Vacant roof sign")
	var flash_status := hud._metro_service_status.duplicate()
	flash_status.fare_total += 12
	hud.set_metro_service_status(flash_status)
	var flash_y := hud._metro_fare_pop.position.y
	await _frames(4)
	var flash_rect := hud._metro_fare_pop.get_global_rect()
	_check(hud._metro_fare_pop.text == "+$12" and hud._metro_fare_pop.is_visible_in_tree() and hud._metro_fare_pop.position.y < flash_y \
		and hud._metro_status_panel.get_global_rect().encloses(flash_rect) and not flash_rect.intersects(hud._metro_service_fare.get_global_rect()), "The shared card fits and animates a double-digit fare increase")
	Input.action_release("brake")
	_press_key(KEY_R)
	_check(service.fare_total == 0 and service.delivered_total == 0 and service.trip_streak == 0 and service.elapsed == 0.0 \
		and _taxi_roster(service) == initial and lens.albedo_color == Color("ffe4a0") and hud._metro_service_fare.text == "$0" \
		and not hud._metro_fare_pop.visible and _car_point().distance_to(Vector2(62.4, 112)) < 1.0, "Restart clears fares and restores the spawn, first hailer roster and Vacant sign")
	if not _check(await _drive_taxi_to_pickup(city, service.hailers[0]) and await _wait_service_frames(service.is_occupied, 75), "Restarted Metro Taxi can board a fresh passenger"):
		return false
	var ground := city.get_node("MetroCityTerrain/MetroCityGroundBody") as PhysicsBody3D
	game.car.free_drive_impact.emit(ground, 12000.0, Vector3.RIGHT)
	_check(service.trip_rough_hits == 1 and hud._message.text == "CAREFUL!  ·  ROUGH RIDE", "Rough-impact signal marks the occupied fare and shows the ride warning")
	return true


func _drive_taxi_to_pickup(city: City, hailer: TaxiService.TaxiHailer, honk := false) -> bool:
	await _frames(8)
	var approach := Curve2D.new()
	approach.add_point(_car_point(), Vector2.ZERO, Vector2(0, -18))
	approach.add_point(Vector2(64, 81), Vector2(0, 14), Vector2(0, -9.5))
	approach.add_point(Vector2(81, 64), Vector2(-9.5, 0), Vector2(5, 0))
	approach.add_point(Vector2(93, 64), Vector2(-6, 0))
	if not await _drive_service_stop(approach, 1050, 2.5, 8.5):
		return false
	if honk:
		var figure: Dictionary = city.guidance._taxi_hailers[0].figure
		var wave: float = figure.right_arm.rotation.z
		_press_key(KEY_B)
		_check(hailer.excited_timer == 2.4 and game.hud._message.text == "TAXI!  ·  MIDTOWN CINEMA", "B excites the hailer and shows the nearby response")
		await _frames(5)
		_check(hailer.excited_timer > 0.0 and hailer.excited_timer < 2.4 and figure.right_arm.rotation.z != wave, "Excited hailer waves while the horn response timer runs")
		game.hud.horn_requested.emit()
		_check(hailer.excited_timer == 2.4, "The HUD horn renews hailer excitement")
	var to_curb := Curve2D.new()
	to_curb.add_point(_car_point(), Vector2.ZERO, Vector2(8, 0))
	to_curb.add_point(hailer.pickup.pos, Vector2(-8, 0))
	return await _drive_service_stop(to_curb, 540, 8.0, 9.0)


func _verify_other_modes(city: City) -> bool:
	var hud := game.hud
	_press_key(KEY_P)
	hud.selection_requested.emit()
	_check(hud._overlay_kind == "start" and _navigation_hidden() and not city.guidance.get_node("RouteChevrons").visible, "Returning to Garage clears Metro navigation")
	_select_vehicle("metro_bus")
	_check(RacingGame.VEHICLE_IDS[game.vehicle_index] == "metro_bus" and _garage_metro_navigation_cleared(city), "Selecting Metro Bus in the Garage keeps service guidance inactive")
	hud._drive_button.pressed.emit()
	if await _verify_bus_activation(city, RacingGame.VEHICLE_IDS.find("metro_bus")) != true:
		return false
	await _verify_activity_destination(city, true)
	if await _verify_bus_driving(city) != true:
		Input.action_release("brake")
		return false
	_press_key(KEY_P)
	hud.selection_requested.emit()
	_check(_garage_metro_navigation_cleared(city), "Returning from Bus Service clears the route, stop highlights and all Metro controls in the Garage")
	_select_vehicle("rally_pickup_v1")
	hud._drive_button.pressed.emit()
	_check(RacingGame.VEHICLE_IDS[game.vehicle_index] == "rally_pickup_v1" and city.active_service_mode == "free" and _no_destination(city) \
		and not city.nav_bus_only and hud._metro_service_status.is_empty() and not hud._metro_fare_pop.visible, "Switching from a bus to the pickup clears all guidance")
	_press_key(KEY_P)
	hud.selection_requested.emit()
	_select_vehicle("metro_bus")
	hud._drive_button.pressed.emit()
	_check(city.active_service_mode == "bus" and city.bus_service.active_route().code == "M1" and hud._metro_service_fare.text == "$0" \
		and city.guidance._bus_visuals.midtown_plaza.highlight.visible, "Selecting Metro Bus again starts fresh bus service")
	_press_key(KEY_P)
	hud.selection_requested.emit()
	_select_vehicle("metro_taxi")
	hud._drive_button.pressed.emit()
	await _verify_activity_destination(city, false)
	if await _verify_taxi_gameplay(city) != true:
		return false
	for cycle in posmod(7 - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		hud.vehicle_requested.emit()
	hud._drive_button.pressed.emit()
	if await _verify_bus_activation(city, 7) != true or await _verify_city_bus_driving(city) != true:
		Input.action_release("brake")
		return false
	_press_key(KEY_P)
	hud._pause_maps.pressed.emit()
	hud._destination_buttons[DrivingHud.Destination.PORT_ALDER].pressed.emit()
	_check(game.running and not game.track is City and _navigation_hidden() and not hud._metro_fare_pop.visible \
		and hud._metro_service_status.is_empty(), "Changing maps from active bus service clears the stops, route and fare")
	_press_key(KEY_P)
	hud._pause_maps.pressed.emit()
	hud._destination_buttons[DrivingHud.Destination.METRO_CITY].pressed.emit()
	city = game.track as City
	if not _check(city != null and city.active_service_mode == "bus" and hud._metro_service_fare.text == "$0", "Changing back to Metro City starts fresh City Bus service"):
		return false
	_press_key(KEY_P)
	hud.selection_requested.emit()
	_check(_garage_metro_navigation_cleared(city), "Returning City Bus to Garage removes ground and minimap guidance before flight")
	hud._fly_button.pressed.emit()
	hud._vehicle_flight_button.pressed.emit()
	await _frames(2)
	var world := game.flight.world as City
	_check(world != null and world.for_flight and world.guidance == null and world.bus_service == null and world.active_service_mode == "free" and _navigation_hidden(), "Metro City Flight keeps transit state, queue actors and navigation inactive even with a bus")
	_press_key(KEY_P)
	hud.flight_garage_requested.emit()
	hud.open_free_drive_maps()
	hud._destination_buttons[DrivingHud.Destination.PORT_ALDER].pressed.emit()
	await _frames(2)
	_press_key(KEY_N)
	_press_key(KEY_L)
	_check(game.running and game.free_drive and hud.selected_free_drive_map == DrivingHud.Destination.PORT_ALDER and _navigation_hidden(), "Port Alder Free Drive has no Metro controls, path or shortcuts")
	return true


func _garage_metro_navigation_cleared(city: City) -> bool:
	var hud := game.hud
	return hud._overlay_kind == "start" and _navigation_hidden() and hud._metro_service_status.is_empty() and not hud._metro_fare_pop.visible \
		and city.active_service_mode == "free" and city.active_route.is_empty() and city.nav_target_name.is_empty() and not city.nav_bus_only \
		and not city.guidance.get_node("RouteChevrons").visible and city.guidance._bus_visuals.values().all(func(visual: Dictionary) -> bool:
			return not visual.highlight.visible and not visual.accent.visible)


func _select_vehicle(vehicle_id: String) -> void:
	var target := RacingGame.VEHICLE_IDS.find(vehicle_id)
	assert(target >= 0)
	game._cycle_vehicle(target - game.vehicle_index)


func _verify_city_bus_driving(city: City) -> bool:
	var service := city.bus_service
	_verify_hud_cycle(city, ["M2", "M3", "M4", "M5", "M6", "M7", "M1"])
	if not _check(await _drive_bus_guidance(city, 1250) and service.phase == Transit.BusService.Phase.BOARDING \
		and service.current_stop_id == "midtown_plaza", "City Bus drives into Midtown Plaza and boards at the right-hand curb"):
		return false
	if not _check(await _wait_service_frames(func() -> bool: return service.stop_completed, 100) \
		and service.onboard.size() >= 3 and service.fare_total == 0, "City Bus leaves Midtown with its riders and the next stop set"):
		return false
	if not _check(await _drive_bus_guidance(city, 6800, 6.8) and service.phase == Transit.BusService.Phase.ALIGHTING \
		and service.current_stop_id == "financial_core" and service.fare_total == 0, "City Bus follows the same Financial Core approach and alights first"):
		return false
	if not _check(await _wait_service_frames(func() -> bool: return service.phase == Transit.BusService.Phase.BOARDING, 65) \
		and service.fare_total == 2, "City Bus collects both Financial Core fares before starting to board"):
		return false
	if not _check(await _wait_service_frames(func() -> bool: return service.stop_completed, 105) \
		and service.onboard.size() >= 4 and service.next_stop_anchor().id == "civic_circle", "City Bus boards new riders and continues on M1"):
		return false
	Input.action_release("brake")
	return true


func _no_destination(city: City) -> bool:
	var hud := game.hud
	return city.nav_target_name.is_empty() and city.active_route.is_empty() and not hud._metro_navigation.has_target \
		and hud._metro_mode_button.is_visible_in_tree() and hud._metro_gps_button.is_visible_in_tree() \
		and not hud._metro_nav_panel.visible and hud._map.nav_path.is_empty() and hud._map.poi_markers.is_empty() \
		and not city.guidance.get_node("RouteChevrons").visible and not city.guidance.get_node("DestinationMarker").visible


func _navigation_hidden() -> bool:
	var hud := game.hud
	return not hud._metro_status_panel.visible and not hud._metro_nav_panel.visible and not hud._metro_gps_button.visible and not hud._metro_mode_button.visible \
		and hud._map.nav_path.is_empty() and hud._map.poi_markers.is_empty()


func _shortcut(label: String, key: String) -> String:
	return label if OS.has_feature("mobile") else label + "  /  " + key


func _tap(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)


func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + label)
	return condition


func _view_outer_stops(city: City) -> void:
	var camera := Camera3D.new()
	city.add_child(camera)
	game.hud.hide()
	camera.make_current()
	camera.fov = 48.0
	RenderingServer.render_loop_enabled = true
	for language in [AppLocale.LanguageMode.ZH_TW, AppLocale.LanguageMode.EN]:
		AppLocale.set_mode(language)
		for stop in Roads.bus_stop_anchors():
			if not stop.outer:
				continue
			var curb: Vector2 = stop.curb_pos
			var pose := Roads.road_pose(curb, stop.dir, 1.0)
			camera.global_position = pose * Vector3(-11.5, 6.8, 2.8)
			camera.look_at(pose * Vector3(0, 1.45, 0))
			camera.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			var shelter := city.get_node("StreetFurniture/BusShelter_" + stop.id)
			var sign := shelter.get_node("IlluminatedBusStopSign/StopName") as Label3D
			var queue: Node3D = city.guidance._bus_visuals[stop.id].queue[0].node
			_check(camera.is_current() and camera.is_position_in_frustum(sign.global_position) and camera.is_position_in_frustum(queue.global_position)
				and camera.is_position_in_frustum(shelter.get_node("BusGroundMarking").global_position), "Desktop frames stop, queue and marking at " + stop.name)
			if OS.get_cmdline_user_args().has("--pictures"):
				var path := "/tmp/wtfc04-%s-%s.png" % [stop.id, AppLocale.active_locale()]
				_check(root.get_texture().get_image().save_png(path) == OK, "Saved " + path)
	RenderingServer.render_loop_enabled = false
	camera.free()
	game.camera.make_current()
	game.hud.show()


func _verify_paid_routes() -> void:
	_press_key(KEY_P)
	game.hud.selection_requested.emit()
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(prefs)
	game._cycle_vehicle(TAXI_INDEX - game.vehicle_index)
	game.hud.open_free_drive_maps()
	game.hud._destination_buttons[DrivingHud.Destination.METRO_CITY].pressed.emit()
	await _frames(3)
	var city := game.track as City
	_isolate_moving_traffic(city)
	_check(game.metro_rules_active and city.active_service_mode == "taxi", "Meter and wallet use Metro rules")
	await _verify_longest_trip(city)
	Input.action_release("brake")
	_press_key(KEY_P)
	game.hud.selection_requested.emit()
	game.hud.vehicle_requested.emit()
	game.hud._drive_button.pressed.emit()
	_isolate_moving_traffic(city)
	game._driving_preferences.values[&"metro_rules"] = 0
	var parked_hits: Array[StringName] = []
	var watch_curb := func(body: PhysicsBody3D, _strength: float, _normal: Vector3) -> void:
		if body.is_in_group(&"metro_city_parked_cars"):
			parked_hits.append(body.name)
	game.car.free_drive_impact.connect(watch_curb)
	var inner_legs := 0
	for line in range(1, 4):
		_press_key(KEY_R)
		for change in line - 1:
			_press_key(KEY_L)
		inner_legs += await _drive_bus_loop(city)
		Input.action_release("brake")
	game.car.free_drive_impact.disconnect(watch_curb)
	_check(parked_hits.is_empty(), "M1–M3 clear parked cars through the inner turns %s" % [parked_hits])
	_check(inner_legs == 16, "M1–M3 complete full passenger loops including returns")
	print("Inner bus drives: %d/16 legs" % inner_legs)
	game._driving_preferences.values[&"metro_rules"] = 1
	var legs := 0
	for line in range(4, 8):
		_press_key(KEY_R)
		for change in line - 1:
			_press_key(KEY_L)
		legs += await _drive_bus_loop(city)
		Input.action_release("brake")
	_check(legs == 12, "All outer bus loops drive continuously back to the hub")
	print("Outer bus drives: %d/12 legs" % legs)


func _verify_longest_trip(city: City) -> void:
	var service := city.taxi_service
	var balance := game.metro_wallet.balance
	var path: PackedVector2Array = longest_route.polyline
	var departure := path[0].direction_to(path[1])
	var arrival := path[-2].direction_to(path[-1])
	var trip := TaxiService.TaxiHailer.new(service.hailers[0].id, longest_pickup, longest_destination, longest_route.distance_m)
	service.hailers[0] = trip
	game.car.reset_to(Roads.road_pose(trip.pickup.pos, departure, 1.0).translated(Vector3.UP * 0.76))
	if not _check(await _wait_service_frames(service.is_occupied, 80) and service.active_fare == trip and trip.tier == "vip", "Board longest VIP fare at " + trip.pickup.name):
		return
	var lane := Roads.offset_points(path, 3.0)
	var curve := Curve2D.new()
	curve.add_point(trip.pickup.pos)
	curve.add_point(lane[0] + departure * 35.0)
	for i in range(1, lane.size() - 1):
		curve.add_point(lane[i])
	curve.add_point(lane[-1] - arrival * 35.0)
	curve.add_point(trip.destination.pos)
	var start := service.elapsed
	var drove := await _drive_service_stop(curve, 24000, TaxiService.STOP_SPEED_KPH, 11.0, arrival)
	print("Taxi drove %.2f m in %.2f s of %.0f s, %.2f s left at %s" % [longest_route.distance_m, service.elapsed - start, trip.duration, service.trip_remaining, _car_point()])
	if not _check(drove and service.phase == TaxiService.Phase.ALIGHTING and service.trip_remaining > 0.0 and game.car.damage == 0.0,
			"Longest VIP ride reaches the dropoff under normal steering and braking"):
		return
	var ratio := service.trip_remaining / trip.duration
	var speed_tip := 2 if ratio > 0.40 else (1 if ratio > 0.15 else 0)
	await _frames(60)
	_check(service.delivered_total == 1 and service.fare_total == 8 + speed_tip + 1 and game.metro_wallet.balance == balance + service.fare_total, "On-time VIP fare and tips post once")
	Input.action_release("brake")
	var next := service.hailers[0]
	game.car.reset_to(Roads.road_pose(next.pickup.pos, next.pickup.dir, 1.0).translated(Vector3.UP * 0.76))
	if not _check(await _wait_service_frames(service.is_occupied, 80), "Board another fare for red and late checks"):
		return
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(-56.5, 0.76, -33)))
	city.actors.elapsed = 12.0
	await _frames(20)
	var before := service.trip_remaining
	await _frames(55)
	_check(game._traffic_rules.waiting and before > 0 and service.trip_remaining == before, "Occupied meter freezes at the red stop line")
	city.actors.elapsed = 0.0
	await _frames(10)
	_check(not game._traffic_rules.waiting and service.trip_remaining < before, "Green resumes the trip clock")
	game._update_metro_service(city, next.duration + 1.0)
	_check(service.trip_remaining == 0.0 and game.hud._metro_service_occupancy.text == "LATE", "Expired fare remains aboard")
	balance = game.metro_wallet.balance
	game.car.reset_to(Roads.road_pose(next.destination.pos, next.destination.dir, 1.0).translated(Vector3.UP * 0.76))
	await _frames(90)
	_check(service.delivered_total == 2 and service.trip_streak == 0 and game.metro_wallet.balance == balance + 2, "Late delivery pays two dollars once even when parked")


func _drive_bus_loop(city: City) -> int:
	var service := city.bus_service
	var route := service.active_route()
	var hub := service.next_stop_anchor()
	game.car.reset_to(Roads.road_pose(hub.pos, hub.dir, 1.0).translated(Vector3.UP * 0.76))
	if not _check(await _wait_service_frames(func() -> bool: return service.stop_completed, 100) and service.onboard.size() == 3,
			route.code + " boards its first three passengers at " + hub.name):
		return 0
	var inner: bool = route.code in ["M1", "M2", "M3"]
	_check(game.metro_rules_active != inner, route.code + " uses the selected traffic rules")
	for leg in route.stops.size():
		var target := service.next_stop_anchor()
		var label := "%s to %s" % [route.code, target.name]
		var due := service.onboard.filter(func(rider) -> bool: return rider.destination_id == target.id)
		var balance := game.metro_wallet.balance
		var fare := service.fare_total
		var drove := await _drive_bus_guidance(city, 20000, 9.0 if inner else 11.0, inner)
		print(label, " stopped at ", _car_point(), " target ", target.pos, " damage ", game.car.damage, " due ", due.size())
		if not _check(drove and game.car.damage == 0 and not due.is_empty() and service.current_stop_id == target.id
				and service.phase == Transit.BusService.Phase.ALIGHTING and service.fare_total == fare, label + " docks on the right and alights first"):
			return leg
		var clear := true
		var walker: Node3D = city.guidance._bus_walker.node
		for frame in 200:
			if service.phase != Transit.BusService.Phase.ALIGHTING:
				break
			clear = clear and walker.visible and _passenger_clear(walker)
			await process_frame
		if not _check(service.phase == Transit.BusService.Phase.BOARDING and service.fare_total == fare + due.size() and game.metro_wallet.balance == balance + (0 if inner else due.size())
				and due.all(func(rider) -> bool: return not service.onboard.has(rider)), label + " credits each alighting rider exactly once before boarding"):
			return leg
		for frame in 180:
			if service.stop_completed:
				break
			clear = clear and walker.visible and _passenger_clear(walker)
			await process_frame
		_check(clear, label + " keeps transfer walkers clear of the shelter and buildings")
		if not _check(service.stop_completed and service.onboard.size() <= Transit.BusService.CAPACITY and service.onboard.all(func(rider) -> bool:
					return rider.destination_id in route.stops and rider.destination_id != target.id)
				and service.next_stop_anchor().id == route.stops[(leg + 2) % route.stops.size()], label + " boards for the next two stops and advances"):
			return leg
	return route.stops.size()

class_name MetroCityTransit
extends RefCounted

const Roads = preload("res://scripts/metro_city_roads.gd")

const BAY_SIZE := Vector2(4.2, 12.5)


class BusService extends RefCounted:
	const CAPACITY := 12
	const INITIAL_QUEUE := 3
	const NORMAL_QUEUE_CAP := 4
	const RUSH_QUEUE_CAP := 6
	const REFILL_SECONDS := 18.0
	const RUSH_INTERVAL_SECONDS := 55.0
	const STOP_SPEED_KPH := 2.5
	const LEAVE_SPEED_KPH := 4.0
	const BAY_HALF_LENGTH := 5.2
	const BAY_HALF_WIDTH := 2.2
	const MAX_HEADING_COS := cos(deg_to_rad(40.0))
	const PERFECT_HALF_LENGTH := 1.8
	const PERFECT_HALF_WIDTH := 0.9
	const PERFECT_HEADING_COS := cos(deg_to_rad(15.0))
	const TRANSFER_SECONDS := 0.40
	const PERFECT_TRANSFER_SECONDS := 0.28
	const ROUGH_IMPACT_STRENGTH := 12000.0
	const ROUTES := {
		"M1": {
			"code": "M1", "name": "M1 City Loop",
			"stops": ["midtown_plaza", "financial_core", "civic_circle", "uptown_park", "central_terminal", "harbor_pier"],
		},
		"M2": {
			"code": "M2", "name": "M2 Diagonal Express",
			"stops": ["old_town_market", "civic_circle", "financial_core", "arts_museum", "harbor_pier"],
		},
		"M3": {
			"code": "M3", "name": "M3 Harbor Ring",
			"stops": ["central_terminal", "arts_museum", "harbor_pier", "old_town_market", "uptown_park"],
		},
		"M4": {
			"code": "M4", "name": "M4 West Loop",
			"stops": ["civic_circle", "west_end", "foundry_row"],
		},
		"M5": {
			"code": "M5", "name": "M5 North Loop",
			"stops": ["central_terminal", "northgate", "north_heights"],
		},
		"M6": {
			"code": "M6", "name": "M6 East Loop",
			"stops": ["arts_museum", "east_shore", "quayside"],
		},
		"M7": {
			"code": "M7", "name": "M7 South Loop",
			"stops": ["harbor_pier", "southbank", "south_gardens"],
		},
	}

	enum Phase { DRIVING, ALIGHTING, BOARDING, STOP_COMPLETE }

	class BusPassenger extends RefCounted:
		var id: int
		var destination_id: String
		var coat_idx: int
		var skin_idx: int

	class StopState extends RefCounted:
		var anchor: Dictionary
		var waiting: Array[BusPassenger] = []
		var refill_timer := 0.0
		var dest_cursor := 0
		var rush_active := false

	var elapsed := 0.0
	var fare_total := 0
	var delivered_total := 0
	var perfect_stops := 0
	var smooth_streak := 0
	var route_index := 0
	var next_stop_index := 0
	var phase: Phase = Phase.DRIVING
	var onboard: Array[BusPassenger] = []
	var current_stop_id := ""
	var current_passenger: BusPassenger
	var perfect_stop := false
	var stop_completed := false
	var transfer_progress: float:
		get:
			return _transfer_elapsed / _transfer_duration() if current_passenger != null else 0.0
	var _stops: Dictionary[String, StopState] = {}
	var _next_passenger_id := 1
	var _transfer_elapsed := 0.0
	var _rush_elapsed := 0.0
	var _rush_cursor := 0

	func reset(anchors: Array) -> void:
		_leave_stop()
		elapsed = 0.0
		fare_total = 0
		delivered_total = 0
		perfect_stops = 0
		smooth_streak = 0
		route_index = 0
		next_stop_index = 0
		onboard.clear()
		_stops.clear()
		_next_passenger_id = 1
		_rush_elapsed = 0.0
		_rush_cursor = 0
		for anchor: Dictionary in anchors:
			var stop := StopState.new()
			stop.anchor = anchor
			for slot in INITIAL_QUEUE:
				_add_waiting_passenger(stop)
			_stops[anchor.id] = stop

	func step(delta: float, bus_pos: Vector2, bus_forward: Vector2, speed_kph: float, grounded: bool) -> Dictionary:
		elapsed += delta
		_update_stop(bus_pos, bus_forward, speed_kph, grounded)
		_refill_stops(delta)
		_rush_elapsed += delta
		var rush_stop: StopState
		if _rush_elapsed >= RUSH_INTERVAL_SECONDS:
			_rush_elapsed = fposmod(_rush_elapsed, RUSH_INTERVAL_SECONDS)
			rush_stop = _surge()

		var earned := 0
		var boarded := 0
		var just_completed := false
		if current_passenger != null:
			_transfer_elapsed += delta
			if _transfer_elapsed >= _transfer_duration():
				if phase == Phase.ALIGHTING:
					onboard.erase(current_passenger)
					fare_total += 1
					delivered_total += 1
					earned = 1
				else:
					var stop := stop_state(current_stop_id)
					stop.waiting.pop_front()
					onboard.append(current_passenger)
					if stop.waiting.size() <= NORMAL_QUEUE_CAP:
						stop.rush_active = false
					boarded = 1
				_select_transfer()
				if phase == Phase.STOP_COMPLETE:
					_award_stop()
					just_completed = true
		return {
			"earned_delta": earned,
			"boarded_delta": boarded,
			"just_completed_stop": just_completed,
			"perfect_stop": perfect_stop,
			"rush_stop_id": rush_stop.anchor.id if rush_stop != null else "",
			"rush_stop_name": rush_stop.anchor.name if rush_stop != null else "",
			"phase": phase,
		}

	func cycle_route() -> Dictionary:
		route_index = (route_index + 1) % ROUTES.size()
		next_stop_index = 0
		_rush_cursor = 0
		var route := active_route()
		for stop_id: String in route.stops:
			var stop := stop_state(stop_id)
			stop.dest_cursor = 0
			for passenger in stop.waiting:
				passenger.destination_id = _next_destination(stop)
		return route

	func register_impact(strength: float) -> bool:
		if onboard.is_empty() or strength < ROUGH_IMPACT_STRENGTH:
			return false
		smooth_streak = 0
		return true

	func active_route() -> Dictionary:
		return ROUTES[ROUTES.keys()[route_index]]

	func next_stop_anchor() -> Dictionary:
		return stop_state(active_route().stops[next_stop_index]).anchor

	func stop_state(stop_id: String) -> StopState:
		return _stops[stop_id]

	func all_stops() -> Array[StopState]:
		var stops: Array[StopState] = []
		stops.assign(_stops.values())
		return stops

	func destination_counts() -> Array[Dictionary]:
		var counts: Dictionary[String, int] = {}
		for passenger in onboard:
			counts[passenger.destination_id] = counts.get(passenger.destination_id, 0) + 1
		var result: Array[Dictionary] = []
		var stops: Array = active_route().stops
		for offset in stops.size():
			var stop_id: String = stops[(next_stop_index + offset) % stops.size()]
			if counts.has(stop_id):
				result.append({"stop_id": stop_id, "count": counts[stop_id]})
				counts.erase(stop_id)
		for stop_id in counts:
			result.append({"stop_id": stop_id, "count": counts[stop_id]})
		return result

	func transfer_snapshot() -> Dictionary:
		return {"phase": phase, "stop_id": current_stop_id, "passenger": current_passenger, "progress": transfer_progress}

	func _update_stop(pos: Vector2, forward: Vector2, speed_kph: float, grounded: bool) -> void:
		if phase != Phase.DRIVING:
			if not grounded or speed_kph > LEAVE_SPEED_KPH or not _inside_bay(stop_state(current_stop_id), pos, forward):
				_leave_stop()
			return
		if not grounded or speed_kph > STOP_SPEED_KPH:
			return
		for stop in _stops.values():
			if not _inside_bay(stop, pos, forward):
				continue
			var direction: Vector2 = stop.anchor.dir
			var offset: Vector2 = pos - stop.anchor.pos
			current_stop_id = stop.anchor.id
			perfect_stop = absf(offset.dot(direction)) <= PERFECT_HALF_LENGTH \
				and absf(direction.cross(offset)) <= PERFECT_HALF_WIDTH \
				and forward.dot(direction) >= PERFECT_HEADING_COS
			_select_transfer()
			return

	func _inside_bay(stop: StopState, pos: Vector2, forward: Vector2) -> bool:
		var offset: Vector2 = pos - stop.anchor.pos
		var direction: Vector2 = stop.anchor.dir
		return absf(offset.dot(direction)) <= BAY_HALF_LENGTH \
			and absf(direction.cross(offset)) <= BAY_HALF_WIDTH \
			and forward.dot(direction) >= MAX_HEADING_COS

	func _leave_stop() -> void:
		phase = Phase.DRIVING
		current_stop_id = ""
		current_passenger = null
		perfect_stop = false
		stop_completed = false
		_transfer_elapsed = 0.0

	func _select_transfer() -> void:
		_transfer_elapsed = 0.0
		for passenger in onboard:
			if passenger.destination_id == current_stop_id:
				phase = Phase.ALIGHTING
				current_passenger = passenger
				return
		var waiting := stop_state(current_stop_id).waiting
		if not waiting.is_empty() and onboard.size() < CAPACITY:
			phase = Phase.BOARDING
			current_passenger = waiting[0]
			return
		phase = Phase.STOP_COMPLETE
		current_passenger = null
		var stops: Array = active_route().stops
		var stop_index := stops.find(current_stop_id)
		if stop_index >= 0:
			next_stop_index = (stop_index + 1) % stops.size()

	func _award_stop() -> void:
		stop_completed = true
		if perfect_stop:
			smooth_streak += 1
			perfect_stops += 1

	func _transfer_duration() -> float:
		return PERFECT_TRANSFER_SECONDS if perfect_stop else TRANSFER_SECONDS

	func _refill_stops(delta: float) -> void:
		for stop in _stops.values():
			if stop.anchor.id == current_stop_id or stop.waiting.size() >= NORMAL_QUEUE_CAP:
				continue
			stop.refill_timer += delta
			while stop.refill_timer >= REFILL_SECONDS and stop.waiting.size() < NORMAL_QUEUE_CAP:
				stop.refill_timer -= REFILL_SECONDS
				_add_waiting_passenger(stop)
			if stop.waiting.size() >= NORMAL_QUEUE_CAP:
				stop.refill_timer = 0.0

	func _surge() -> StopState:
		var stops: Array = active_route().stops
		for offset in stops.size():
			var index := (_rush_cursor + offset) % stops.size()
			var stop := stop_state(stops[index])
			if stop.anchor.id == current_stop_id or stop.waiting.size() >= RUSH_QUEUE_CAP:
				continue
			while stop.waiting.size() < RUSH_QUEUE_CAP:
				_add_waiting_passenger(stop)
			stop.rush_active = true
			stop.refill_timer = 0.0
			_rush_cursor = (index + 1) % stops.size()
			return stop
		return null

	func _add_waiting_passenger(stop: StopState) -> void:
		var passenger := BusPassenger.new()
		passenger.id = _next_passenger_id
		passenger.destination_id = _next_destination(stop)
		passenger.coat_idx = (_next_passenger_id - 1) % 8
		passenger.skin_idx = (_next_passenger_id - 1) % 4
		_next_passenger_id += 1
		stop.waiting.append(passenger)

	func _next_destination(stop: StopState) -> String:
		var stops: Array = active_route().stops
		var index := stops.find(stop.anchor.id)
		if index < 0:
			for route: Dictionary in ROUTES.values():
				index = route.stops.find(stop.anchor.id)
				if index >= 0:
					stops = route.stops
					break
		assert(index >= 0)
		var destination: String = stops[(index + 1 + stop.dest_cursor) % stops.size()]
		stop.dest_cursor = (stop.dest_cursor + 1) % 2
		return destination


class TaxiService extends RefCounted:
	const ACTIVE_HAILERS := 5
	const PICKUP_RADIUS := 5.5
	const DROPOFF_RADIUS := 6.5
	const STOP_SPEED_KPH := 8.0
	const LEAVE_SPEED_KPH := 12.0
	const TRANSFER_SECONDS := 0.40
	const HORN_RADIUS := 35.0
	const HORN_EXCITE_SECONDS := 2.4
	const ROUGH_IMPACT_STRENGTH := 12000.0
	const SHORT_MAX_M := 280.0
	const CROSS_MAX_M := 520.0
	const SHORT_FARE := 3
	const CROSS_FARE := 5
	const VIP_FARE := 8
	const OVERTIME_FARE := 2
	const SHORT_SECONDS := 55.0
	const CROSS_SECONDS := 80.0
	const VIP_SECONDS := 105.0
	const TRIP_AVERAGE_MPS := 7.0
	const FAST_TIP_THRESHOLD := 0.40
	const TIMELY_TIP_THRESHOLD := 0.15
	const SMOOTH_TIP := 1
	const STREAK_MIN := 3
	const STREAK_BONUS := 1
	const TIERS := ["short", "cross", "vip"]

	enum Phase { SEARCHING, BOARDING, CARRYING, ALIGHTING }

	class TaxiHailer extends RefCounted:
		var id: int
		var pickup: Dictionary
		var destination: Dictionary
		var tier: String
		var base_fare: int
		var duration: float
		var route_distance_m: float
		var coat_idx: int
		var skin_idx: int
		var excited_timer: float

		func _init(number: int, origin: Dictionary, target: Dictionary, distance: float) -> void:
			id = number
			pickup = origin
			destination = target
			coat_idx = (id - 1) % 8
			skin_idx = (id - 1) % 4
			route_distance_m = distance
			tier = tier_for(distance)
			match tier:
				"short":
					base_fare = SHORT_FARE
					duration = SHORT_SECONDS
				"cross":
					base_fare = CROSS_FARE
					duration = CROSS_SECONDS
				"vip":
					base_fare = VIP_FARE
					duration = maxf(VIP_SECONDS, ceilf(distance / TRIP_AVERAGE_MPS))

		static func tier_for(distance: float) -> String:
			return "short" if distance < SHORT_MAX_M else ("cross" if distance <= CROSS_MAX_M else "vip")

	var elapsed := 0.0
	var fare_total := 0
	var delivered_total := 0
	var trip_streak := 0
	var phase: Phase = Phase.SEARCHING
	var hailers: Array[TaxiHailer] = []
	var active_fare: TaxiHailer
	var pending_hailer: TaxiHailer
	var trip_remaining := 0.0
	var trip_rough_hits := 0
	var pinned_hailer_id := -1
	var _pois: Array[Dictionary] = []
	var _pickup_order: Array[Dictionary] = []
	var _local_next: Dictionary[String, bool] = {}
	var _pickup_cursor := 0
	var _destination_cursor := 0
	var _next_hailer_id := 1
	var _transfer_elapsed := 0.0

	func reset(pois: Array) -> void:
		elapsed = 0.0
		fare_total = 0
		delivered_total = 0
		trip_streak = 0
		phase = Phase.SEARCHING
		hailers.clear()
		active_fare = null
		pending_hailer = null
		trip_remaining = 0.0
		trip_rough_hits = 0
		pinned_hailer_id = -1
		_transfer_elapsed = 0.0
		_next_hailer_id = 1
		_local_next.clear()
		_pois.assign(pois)
		var first_by_district: Dictionary[String, Dictionary] = {}
		var alternate_pickups: Array[Dictionary] = []
		for poi in _pois:
			if first_by_district.has(poi.district):
				alternate_pickups.append(poi)
			else:
				first_by_district[poi.district] = poi
		_pickup_order.assign(first_by_district.values())
		_pickup_order.append_array(alternate_pickups)
		_pickup_cursor = maxi(0, _pickup_order.find_custom(func(poi: Dictionary) -> bool: return poi.id == "midtown_cinema"))
		_destination_cursor = maxi(0, _pois.find_custom(func(poi: Dictionary) -> bool: return poi.id == "harbor_cafe"))
		_replenish_hailers()

	func step(delta: float, taxi_pos: Vector2, speed_kph: float, grounded: bool, waiting_at_red := false) -> Dictionary:
		elapsed += delta
		for hailer in hailers:
			hailer.excited_timer = maxf(0.0, hailer.excited_timer - delta)
		match phase:
			Phase.SEARCHING:
				var candidate := _nearest_hailer(taxi_pos, PICKUP_RADIUS, true)
				if candidate != null:
					if not grounded or speed_kph > STOP_SPEED_KPH:
						return {"prompt": "BRAKE TO PICK UP"}
					pending_hailer = candidate
					phase = Phase.BOARDING
					_transfer_elapsed = 0.0
			Phase.BOARDING:
				if not grounded or speed_kph > LEAVE_SPEED_KPH or _pickup_distance_squared(taxi_pos, pending_hailer) > (PICKUP_RADIUS + 1.0) ** 2:
					phase = Phase.SEARCHING
					pending_hailer = null
					_transfer_elapsed = 0.0
				else:
					_transfer_elapsed += delta
					if _transfer_elapsed >= TRANSFER_SECONDS:
						hailers.erase(pending_hailer)
						active_fare = pending_hailer
						pending_hailer = null
						trip_remaining = active_fare.duration
						trip_rough_hits = 0
						pinned_hailer_id = -1
						phase = Phase.CARRYING
						_transfer_elapsed = 0.0
						return {"picked_up": true, "destination_name": active_fare.destination.name, "tier": active_fare.tier}
			Phase.CARRYING:
				if not waiting_at_red:
					trip_remaining = maxf(0.0, trip_remaining - delta)
				if taxi_pos.distance_to(active_fare.destination.pos) <= DROPOFF_RADIUS:
					if not grounded or speed_kph > STOP_SPEED_KPH:
						return {"prompt": "BRAKE TO DROP OFF"}
					phase = Phase.ALIGHTING
					_transfer_elapsed = 0.0
			Phase.ALIGHTING:
				if not grounded or speed_kph > LEAVE_SPEED_KPH or taxi_pos.distance_to(active_fare.destination.pos) > DROPOFF_RADIUS + 1.0:
					phase = Phase.CARRYING
					_transfer_elapsed = 0.0
				else:
					_transfer_elapsed += delta
					if _transfer_elapsed >= TRANSFER_SECONDS:
						return _complete_delivery()
		return {}

	func target_hailer(taxi_pos: Vector2) -> TaxiHailer:
		for hailer in hailers:
			if hailer.id == pinned_hailer_id:
				return hailer
		return _nearest_hailer(taxi_pos)

	func cycle_target_hailer(taxi_pos: Vector2) -> TaxiHailer:
		var current := target_hailer(taxi_pos)
		var next := hailers[(hailers.find(current) + 1) % hailers.size()]
		pinned_hailer_id = next.id
		return next

	func honk_near(taxi_pos: Vector2) -> Array[TaxiHailer]:
		var excited: Array[TaxiHailer] = []
		for hailer in hailers:
			if taxi_pos.distance_squared_to(hailer.pickup.pos) <= HORN_RADIUS * HORN_RADIUS:
				hailer.excited_timer = HORN_EXCITE_SECONDS
				excited.append(hailer)
		return excited

	func register_impact(strength: float) -> bool:
		if not is_occupied() or strength < ROUGH_IMPACT_STRENGTH:
			return false
		trip_rough_hits += 1
		return true

	func is_occupied() -> bool:
		return phase == Phase.CARRYING or phase == Phase.ALIGHTING

	func transfer_snapshot() -> Dictionary:
		var hailer: TaxiHailer
		if phase == Phase.BOARDING:
			hailer = pending_hailer
		elif phase == Phase.ALIGHTING:
			hailer = active_fare
		return {"phase": phase, "hailer": hailer, "progress": _transfer_elapsed / TRANSFER_SECONDS}

	func _nearest_hailer(taxi_pos: Vector2, radius := INF, include_curb := false) -> TaxiHailer:
		var nearest: TaxiHailer
		var nearest_distance := INF
		var radius_squared := radius * radius
		for hailer in hailers:
			var distance := _pickup_distance_squared(taxi_pos, hailer) if include_curb else taxi_pos.distance_squared_to(hailer.pickup.pos)
			if distance <= radius_squared and distance < nearest_distance:
				nearest = hailer
				nearest_distance = distance
		return nearest

	func _pickup_distance_squared(taxi_pos: Vector2, hailer: TaxiHailer) -> float:
		return minf(taxi_pos.distance_squared_to(hailer.pickup.pos), taxi_pos.distance_squared_to(hailer.pickup.curb_pos))

	func _complete_delivery() -> Dictionary:
		var overtime := trip_remaining <= 0.0
		var base := OVERTIME_FARE if overtime else active_fare.base_fare
		var speed_tip := 0
		var smooth_tip := 0
		var streak_bonus := 0
		if overtime:
			trip_streak = 0
		else:
			var ratio := trip_remaining / active_fare.duration
			if ratio > FAST_TIP_THRESHOLD:
				speed_tip = 2
			elif ratio > TIMELY_TIP_THRESHOLD:
				speed_tip = 1
			smooth_tip = SMOOTH_TIP if trip_rough_hits == 0 else 0
			trip_streak += 1
			streak_bonus = STREAK_BONUS if trip_streak >= STREAK_MIN else 0
		var total := base + speed_tip + smooth_tip + streak_bonus
		var event := {
			"earned_delta": total, "base_fare": base, "speed_tip": speed_tip,
			"smooth_tip": smooth_tip, "streak_bonus": streak_bonus, "overtime": overtime,
			"destination_name": active_fare.destination.name, "tier": active_fare.tier,
		}
		fare_total += total
		delivered_total += 1
		var dropoff_id: String = active_fare.destination.id
		active_fare = null
		phase = Phase.SEARCHING
		trip_remaining = 0.0
		trip_rough_hits = 0
		_transfer_elapsed = 0.0
		_replenish_hailers(dropoff_id)
		return event

	func _replenish_hailers(excluded_id := "") -> void:
		var districts := {}
		for hailer in hailers:
			districts[hailer.pickup.district] = true
		for attempt in _pickup_order.size():
			if hailers.size() == ACTIVE_HAILERS:
				break
			var pickup := _pickup_order[_pickup_cursor]
			_pickup_cursor = (_pickup_cursor + 1) % _pickup_order.size()
			if pickup.id == excluded_id or districts.has(pickup.district):
				continue
			_add_hailer(pickup)
			districts[pickup.district] = true
		assert(hailers.size() == ACTIVE_HAILERS)

	func _add_hailer(pickup: Dictionary) -> void:
		var preferred: String = TIERS[(_next_hailer_id - 1) % TIERS.size()]
		var local: bool = _local_next.get(pickup.id, true)
		var chosen_index := -1
		var distance := 0.0
		for offset in _pois.size():
			var index := (_destination_cursor + offset) % _pois.size()
			var destination := _pois[index]
			if destination.id == pickup.id:
				continue
			if pickup.outer and (destination.district == pickup.district) != local:
				continue
			var route := Roads.compute_route(pickup.pos, destination.pos)
			if not route.valid or route.distance_m <= 1.0:
				continue
			var matches := TaxiHailer.tier_for(route.distance_m) == preferred
			if chosen_index == -1 or matches:
				chosen_index = index
				distance = route.distance_m
			if matches or (pickup.outer and local):
				break
		assert(chosen_index >= 0)
		hailers.append(TaxiHailer.new(_next_hailer_id, pickup, _pois[chosen_index], distance))
		if pickup.outer:
			_local_next[pickup.id] = not local
		_destination_cursor = (chosen_index + 1) % _pois.size()
		_next_hailer_id += 1

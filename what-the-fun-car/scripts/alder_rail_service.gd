extends RefCounted

enum Phase { CLOSED, ALIGHTING, BOARDING, OPEN_IDLE }

const SEATS := 6
const QUEUE_CAPACITY := 3
const PATIENCE_SECONDS := 150.0
const TRANSFER_SECONDS := 0.45
const REFILL_SECONDS := 20.0

class Passenger:
	extends RefCounted
	var id: int
	var destination_id: String
	var deadline_at := INF
	var locked_fare := -1

	func _init(passenger_id: int, destination: String) -> void:
		id = passenger_id
		destination_id = destination

class StationQueue:
	extends RefCounted
	var waiting: Array[Passenger] = []
	var refill_at := INF
	var refill_destinations: Array[String] = []
	var refill_index := 0

var phase: Phase = Phase.CLOSED
var elapsed := 0.0
var fare_total := 0
var onboard: Array[Passenger] = []
var current_station_id := ""
var opened_at := 0.0
var boarding_aligned := false
var current_passenger: Passenger
var transfer_progress := 0.0
var _queues: Dictionary[String, StationQueue] = {}
var _alighting: Array[Passenger] = []
var _next_id := 1
var _transfer_elapsed := 0.0
var _route_station_ids: Array[String] = []


func reset(stations: Array, route_station_ids: Array[String] = []) -> void:
	close()
	elapsed = 0.0
	fare_total = 0
	onboard.clear()
	_queues.clear()
	_next_id = 1
	_route_station_ids.assign(route_station_ids)
	for station in stations:
		var queue := StationQueue.new()
		queue.refill_destinations.assign(station.refill_destinations)
		var destinations: Array[String] = []
		destinations.assign(station.initial_destinations)
		if station.id in _route_station_ids:
			var eligible: Array[String] = []
			var origin := _route_station_ids.find(station.id)
			for step in range(1, _route_station_ids.size()):
				eligible.append(_route_station_ids[(origin + step) % _route_station_ids.size()])
			assert(not eligible.is_empty())
			destinations.clear()
			for destination: String in station.initial_destinations:
				if destination not in _route_station_ids:
					destinations.append(destination)
					break
			for index in range(destinations.size(), QUEUE_CAPACITY):
				destinations.append(eligible[index % eligible.size()])
			queue.refill_destinations.assign(eligible)
		for destination: String in destinations:
			queue.waiting.append(Passenger.new(_next_id, destination))
			_next_id += 1
		_queues[station.id] = queue


func waiting_at(station_id: String) -> Array[Passenger]:
	return _queues[station_id].waiting


func open(station_id: String, aligned: bool) -> void:
	assert(phase == Phase.CLOSED)
	assert(_queues.has(station_id))
	current_station_id = station_id
	boarding_aligned = aligned
	opened_at = elapsed
	for passenger: Passenger in onboard:
		if passenger.destination_id == station_id or opened_at >= passenger.deadline_at:
			passenger.locked_fare = 1 if passenger.destination_id == station_id and opened_at < passenger.deadline_at else 0
			_alighting.append(passenger)
	_select_transfer()


func close() -> void:
	for passenger: Passenger in _alighting:
		passenger.locked_fare = -1
	_alighting.clear()
	current_passenger = null
	transfer_progress = 0.0
	_transfer_elapsed = 0.0
	current_station_id = ""
	boarding_aligned = false
	phase = Phase.CLOSED


func advance(delta: float) -> int:
	assert(delta >= 0.0)
	elapsed += delta
	for station_id: String in _queues:
		var queue := _queues[station_id]
		if queue.waiting.size() < QUEUE_CAPACITY and elapsed >= queue.refill_at:
			if phase != Phase.CLOSED and station_id == current_station_id:
				continue
			queue.waiting.append(Passenger.new(_next_id, queue.refill_destinations[queue.refill_index]))
			_next_id += 1
			queue.refill_index = (queue.refill_index + 1) % queue.refill_destinations.size()
			queue.refill_at = elapsed + REFILL_SECONDS if queue.waiting.size() < QUEUE_CAPACITY else INF
	if current_passenger == null:
		return 0
	_transfer_elapsed += delta
	transfer_progress = minf(_transfer_elapsed / TRANSFER_SECONDS, 1.0)
	if _transfer_elapsed < TRANSFER_SECONDS:
		return 0
	var earned := 0
	if phase == Phase.ALIGHTING:
		earned = current_passenger.locked_fare
		onboard.erase(current_passenger)
		_alighting.pop_front()
		fare_total += earned
	else:
		assert(phase == Phase.BOARDING)
		var queue := _queues[current_station_id]
		assert(queue.waiting.has(current_passenger))
		queue.waiting.erase(current_passenger)
		if queue.refill_at == INF:
			queue.refill_at = elapsed + REFILL_SECONDS
		current_passenger.deadline_at = elapsed + PATIENCE_SECONDS
		onboard.append(current_passenger)
	_select_transfer()
	return earned


func _select_transfer() -> void:
	_transfer_elapsed = 0.0
	transfer_progress = 0.0
	current_passenger = null
	if not _alighting.is_empty():
		phase = Phase.ALIGHTING
		current_passenger = _alighting[0]
	else:
		phase = Phase.OPEN_IDLE
		if boarding_aligned and onboard.size() < SEATS:
			for passenger: Passenger in _queues[current_station_id].waiting:
				if _route_station_ids.is_empty() or passenger.destination_id in _route_station_ids:
					phase = Phase.BOARDING
					current_passenger = passenger
					break

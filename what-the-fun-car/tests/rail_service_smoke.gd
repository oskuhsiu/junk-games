extends SceneTree

const Service := preload("res://scripts/alder_rail_service.gd")
const Network := preload("res://scripts/alder_rail_network.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for test: String in ["_transfer_boundaries", "_deadline_boundaries", "_refill_boundaries", "_capacity_and_reset", "_shuttle_passengers", "_door_geometry"]:
		if call(test) != true:
			_check(false, test + " completed without runtime errors")
	await process_frame
	print("Rail service: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _transfer_boundaries() -> bool:
	var service := Service.new()
	service.reset(Network.new().stations)
	var first_id: int = service.waiting_at("alder")[0].id
	service.open("alder", true)
	service.advance(0.44)
	_check(service.onboard.is_empty() and service.waiting_at("alder")[0].id == first_id, "Incomplete boarding retains original queue")
	service.close()
	_check(service.transfer_progress == 0.0 and service.waiting_at("alder")[0].id == first_id, "Closing cancels crossing without reordering")
	service.open("alder", true)
	service.advance(10.0)
	_check(service.onboard.size() == 1 and service.waiting_at("alder").size() == 2 and service.transfer_progress == 0.0, "Large update completes only one passenger")
	var deadline: float = service.onboard[0].deadline_at
	_check(is_equal_approx(deadline, service.elapsed + 150.0), "Patience starts at completed boarding")
	service.advance(0.45)
	_check(service.onboard.size() == 2 and service.onboard[1].deadline_at > deadline, "Individual boarding times create individual deadlines")
	service.close()
	service.open("orchard", false)
	var alighter = service.current_passenger
	service.advance(0.2)
	service.close()
	_check(service.onboard[0] == alighter and alighter.locked_fare == -1 and service.fare_total == 0, "Cancelled alighting retains original onboard order and clears fare lock")
	return true


func _deadline_boundaries() -> bool:
	var service := Service.new()
	service.reset(Network.new().stations)
	service.open("alder", true)
	service.advance(0.45)
	service.close()
	service.advance(service.onboard[0].deadline_at - service.elapsed - 0.01)
	service.open("orchard", false)
	_check(service.onboard[0].locked_fare == 1, "Opening strictly before deadline locks punctual fare")
	_check(service.advance(0.45) == 1 and service.fare_total == 1, "Locked fare survives expiry during crossing")
	service.advance(10.0)
	_check(service.fare_total == 1, "Completed passenger cannot collect twice")
	service.reset(Network.new().stations)
	service.open("alder", true)
	service.advance(0.45)
	service.close()
	service.advance(service.onboard[0].deadline_at - service.elapsed)
	service.open("orchard", false)
	_check(service.onboard[0].locked_fare == 0 and service.advance(0.45) == 0, "Opening exactly at deadline is late")
	service.reset(Network.new().stations)
	service.open("alder", true)
	service.advance(0.45)
	service.close()
	service.open("east", false)
	service.advance(151.0)
	_check(service.onboard.size() == 1 and service.phase == Service.Phase.OPEN_IDLE, "Passenger expiring after open waits until next opening")
	service.close()
	service.open("east", false)
	_check(service.phase == Service.Phase.ALIGHTING and service.current_passenger.locked_fare == 0, "Expired passenger alights at next station without fare")
	return true


func _refill_boundaries() -> bool:
	var service := Service.new()
	service.reset(Network.new().stations)
	service.open("alder", true)
	service.advance(0.45)
	service.advance(0.45)
	service.advance(0.45)
	service.advance(100.0)
	_check(service.waiting_at("alder").is_empty(), "Open station defers overdue generation")
	service.close()
	service.advance(0.0)
	_check(service.waiting_at("alder").size() == 1 and service.waiting_at("alder")[0].destination_id == "kiln", "First closed update generates only one overdue passenger")
	service.advance(19.99)
	_check(service.waiting_at("alder").size() == 1, "Remaining vacancies wait another twenty seconds")
	service.advance(0.01)
	_check(service.waiting_at("alder").size() == 2 and service.waiting_at("alder")[1].destination_id == "east", "Shared refill schedule preserves destination cycle")
	service.advance(100.0)
	_check(service.waiting_at("alder").size() == 3 and service.waiting_at("alder")[2].destination_id == "orchard", "Refill reaches capacity without catch-up burst")
	return true


func _capacity_and_reset() -> bool:
	var service := Service.new()
	var stations := Network.new().stations
	service.reset(stations)
	service.open("alder", true)
	for index in 3:
		service.advance(0.45)
	service.close()
	service.open("kiln", true)
	for index in 3:
		service.advance(0.45)
	_check(service.onboard.size() == 6 and service.phase == Service.Phase.OPEN_IDLE, "Coach fills six seats")
	service.close()
	service.open("orchard", true)
	_check(service.phase == Service.Phase.ALIGHTING, "Destination passengers leave before waiting passengers board")
	service.advance(0.45)
	service.advance(0.45)
	_check(service.fare_total == 2 and service.phase == Service.Phase.BOARDING, "All alighters complete before boarding begins")
	service.advance(0.45)
	service.advance(0.45)
	_check(service.onboard.size() == 6 and service.waiting_at("orchard").size() == 1 and service.phase == Service.Phase.OPEN_IDLE, "Full coach leaves excess passenger waiting")
	service.reset(stations)
	_check(service.elapsed == 0.0 and service.fare_total == 0 and service.onboard.is_empty() and service.phase == Service.Phase.CLOSED, "Reset clears session state")
	_check(service.waiting_at("alder")[0].id == 1 and service.waiting_at("alder")[0].destination_id == "orchard" and service.waiting_at("alder").size() == 3, "Reset restarts deterministic initial identities and destinations")
	service.open("alder", false)
	service.advance(1.0)
	_check(service.onboard.is_empty() and service.phase == Service.Phase.OPEN_IDLE, "Unaligned opening never boards")
	return true


func _shuttle_passengers() -> bool:
	var network := Network.new()
	var stations := network.stations
	var service := Service.new()
	var route: Array[String] = ["alder", "orchard"]
	service.reset(stations, route)
	for station_id in route:
		var eligible := 0
		for passenger in service.waiting_at(station_id):
			eligible += int(passenger.destination_id in route and passenger.destination_id != station_id)
		_check(eligible >= 2, "Every shuttle stop offers at least two on-route passengers")
	var rejected = service.waiting_at("alder")[0]
	_check(rejected.destination_id == "east", "Shuttle queue retains an off-route passenger at the front")
	service.open("alder", true)
	_check(service.current_passenger != rejected and service.current_passenger.destination_id == "orchard", "Eligible passengers board past an off-route queue leader")
	service.advance(0.2)
	service.close()
	_check(service.onboard.is_empty() and service.waiting_at("alder").size() == 3, "Closing an unfinished shuttle transfer preserves both passenger kinds")
	service.open("alder", true)
	service.advance(0.45)
	service.advance(0.45)
	service.advance(0.45)
	_check(service.onboard.size() == 2 and service.phase == Service.Phase.OPEN_IDLE, "Shuttle boarding completes without waiting on an ineligible passenger")
	_check(service.waiting_at("alder").size() == 1 and service.waiting_at("alder")[0] == rejected and rejected.deadline_at == INF, "Rejected passenger stays waiting with no deadline or fare")
	service.close()
	service.open("orchard", true)
	_check(service.phase == Service.Phase.ALIGHTING, "Shuttle unloads on-route passengers first")
	_check(service.advance(0.45) == 1 and service.advance(0.45) == 1 and service.fare_total == 2, "On-route passengers collect exactly two normal fares")
	service.advance(0.45)
	service.advance(0.45)
	_check(service.onboard.size() == 2 and service.onboard[0].destination_id == "alder" and service.onboard[1].destination_id == "alder", "Return shuttle passengers use the route destination")
	service.close()
	service.advance(20.0)
	_check(service.waiting_at("alder").size() == 2 and service.waiting_at("alder")[1].destination_id == "orchard", "Shuttle vacancies refill with an on-route destination")
	service.advance(20.0)
	_check(service.waiting_at("alder").size() == 3 and service.waiting_at("alder")[2].destination_id == "orchard", "Off-route candidates leave room for continued useful replenishment")
	_check(service.fare_total == 2 and rejected not in service.onboard, "Rejected passengers never affect fares or occupy seats")
	service.reset(stations)
	_check(service.waiting_at("alder")[0].destination_id == "orchard" and service.waiting_at("alder")[1].destination_id == "east", "Free reset restores the original unfiltered queue")
	service.open("alder", true)
	service.advance(0.45)
	service.advance(0.45)
	_check(service.onboard[1].destination_id == "east", "Free mode can board a previously excluded destination")
	for shuttle_id in ["underground", "cross_vale"]:
		var stops := network.shuttle_station_ids(shuttle_id)
		service.reset(stations, stops)
		for id in Network.UNDERGROUND_STOPS:
			var destinations: Array[String] = []
			for passenger in service.waiting_at(id):
				if passenger.destination_id in stops and passenger.destination_id != id:
					destinations.append(passenger.destination_id)
			_check(destinations.size() >= 2, "%s has eligible passengers at %s" % [shuttle_id, id])
	return true


func _door_geometry() -> bool:
	var stock := Stock.new()
	root.add_child(stock)
	stock.build_locomotive()
	stock.coach = Node3D.new()
	stock.coach.name = "ObservationCoach"
	stock.add_child(stock.coach)
	stock._build_coach()
	_check(stock.door_sill.get_parent() == stock.coach and stock.door_sill.position == Stock.SERVICE_DOOR_SILL, "Door sill belongs to coach at shared geometry coordinate")
	var door := stock.coach.get_node("ServiceDoorPanel") as Node3D
	var closed_position := door.position
	stock.set_doors_open(true)
	_check(door.position.is_equal_approx(closed_position + Vector3(0, 0, 0.88)), "Opening immediately slides panel along coach positive Z")
	stock.set_doors_open(false)
	_check(door.position == closed_position, "Closing restores panel exactly")
	stock.free()
	return true

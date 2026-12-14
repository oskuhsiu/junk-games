extends RefCounted

const Pit = preload("res://f1/pit_lane.gd")
const Pace = preload("res://f1/pace.gd")
const SERVICE := 2.8
const OPTIONS := ["", "soft", "medium", "hard"]

var id: int
var pace: Pace
var compound := ""
var active := false
var waiting := 0.0
var serviced := false
var stops := 0


func _init(number: int, planner: Pace) -> void:
	id = number
	pace = planner


func cycle() -> void:
	if not active:
		compound = OPTIONS[(OPTIONS.find(compound) + 1) % OPTIONS.size()]


func command(car, states: Array, delta: float, driver: Dictionary) -> Dictionary:
	var state: Dictionary = states[id]
	var at := Pit.offset(state.distance, pace.track.track_length)
	if not active and at >= Pit.ENTRY and at < -300 and car.gear > 0 and not compound.is_empty():
		active = true
		serviced = false
		waiting = SERVICE
	if not active:
		if Pit.contains(at, state.lateral) and at >= Pit.LIMIT_IN - 40 and at < Pit.LIMIT_OUT and state.speed > Pit.LIMIT - 1:
			driver.throttle = 0
			driver.boost = false
			driver.brake = maxf(driver.brake, 0.55)
		return driver
	if at >= Pit.EXIT or (at > Pit.LIMIT_IN and at < Pit.LIMIT_OUT and state.lateral < Pit.DIVIDER):
		active = false
		compound = ""
		return driver
	var remaining: float = Pit.STALLS[id] - at
	var speed: float = state.speed
	var limit := Pit.LIMIT - 0.75
	var blocked := false
	for i in states.size():
		if i == id or states[i].is_empty():
			continue
		var other: Dictionary = states[i]
		var gap := Pit.offset(other.distance - state.distance, pace.track.track_length)
		if at > Pit.LIMIT_OUT and gap > -other.speed * 1.5 - 9 and gap < 12 and other.lateral < Pit.DIVIDER:
			blocked = true
		if other.lateral > Pit.DIVIDER and absf(other.lateral - Pit.LANE) < 2.5:
			if gap > 0.0:
				limit = minf(limit, maxf(0.0, (gap - 9) * 0.65))
			if absf(remaining) < 1 and gap > -35 and gap < 10:
				blocked = true
	if not serviced:
		limit = minf(limit, sqrt(maxf(0.0, 11.0 * remaining)))
		if remaining <= 0.75:
			limit = 0
			if absf(speed) < 0.2:
				if remaining < -1.2 or absf(state.lateral - Pit.BOX) > 1.2:
					active = false
					compound = ""
					return driver
				waiting = maxf(0.0, waiting - delta)
				if waiting == 0:
					car.fit_tyres(compound, 55.0)
					serviced = true
					stops += 1
	if blocked:
		limit = 0
	var sight := 6.5 + maxf(speed, 0.0) * 0.43
	var lane := Pit.route(at + sight, id)
	var result := pace.command(state, lane, limit)
	if limit == 0:
		result.throttle = 0
		result.brake = 0.65
	return result

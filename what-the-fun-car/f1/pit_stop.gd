extends RefCounted

const Pit = preload("res://f1/pit_lane.gd")
const Pace = preload("res://f1/pace.gd")
const SERVICE := 2.8
const TIME_LOSS := 31.0
const OPTIONS := ["", "soft", "medium", "hard"]

var id: int
var pace: Pace
var compound := ""
var active := false
var waiting := 0.0
var serviced := false
var servicing := false
var stops := 0
var _planned_lap := 0


func _init(number: int, planner: Pace) -> void:
	id = number
	pace = planner


func cycle() -> void:
	if not active:
		compound = OPTIONS[(OPTIONS.find(compound) + 1) % OPTIONS.size()]


func plan(car, laps: Array[Dictionary], required: int, states: Array) -> void:
	var lap := laps.size() + 1
	if active or stops > 0 or lap < 2 or lap == required or _planned_lap == lap:
		return
	var at := Pit.offset(states[id].distance, pace.track.track_length)
	if at < Pit.ENTRY - 90 or at >= Pit.ENTRY:
		return
	_planned_lap = lap
	var wear := 0.0
	for wheel in car.wheels:
		wear = maxf(wear, wheel.tyre.wear)
	var last: float = laps.back().time
	var fading: bool = laps.size() >= 2 and last > laps[-2].time + 0.8
	var clear := true
	for other in states.size():
		if other == id or states[other].is_empty():
			continue
		var behind := Pit.offset(states[id].distance - states[other].distance, pace.track.track_length)
		if absf(behind * last / pace.track.track_length - TIME_LOSS) < 3.0:
			clear = false
	if wear > 0.43 or (clear and (wear > 0.27 or fading)) or lap >= required - 1:
		compound = "soft" if required - lap <= 2 else "medium"


func command(car, states: Array, delta: float, driver: Dictionary) -> Dictionary:
	servicing = false
	var state: Dictionary = states[id]
	var at := Pit.offset(state.distance, pace.track.track_length)
	if not active and at >= Pit.ENTRY and at < -300 and car.gear > 0 and not compound.is_empty():
		active = true
		serviced = false
		waiting = SERVICE
	if not active:
		if Pit.contains(at, state.lateral) and at < Pit.LIMIT_OUT and state.speed > Pit.LIMIT - 1:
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
				servicing = waiting > 0.0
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

extends RefCounted

const Car = preload("res://f1/car.gd")
const Pace = preload("res://f1/pace.gd")
const CLEARANCE := Car.WIDTH + 1.2
const LENGTH := 2 * Car.NOSE

var pace: Pace
var id: int
var rescue := false
var action := "race"
var defending := false
var _stalled := 0.0
var _target := INF


func _init(planner: Pace, number: int) -> void:
	pace = planner
	id = number


func command(states: Array, delta: float) -> Dictionary:
	var self_state: Dictionary = states[id]
	var speed: float = self_state.speed
	var lateral: float = self_state.lateral
	var metres: float = self_state.distance
	var width: float = (pace.track.road_width - Car.WIDTH) / 2 - 0.5
	var headway := 0.35 if pace.expert else 0.62
	var length: float = pace.track.track_length
	var horizon := maxf(20.0, pace.stopping_distance(speed) + LENGTH + speed * headway)
	var waiting := false
	var nearby: Array[Dictionary] = []
	var left := -width
	var right := width
	var limit := INF
	action = "race"
	defending = false
	for index in states.size():
		if index == id or states[index].is_empty():
			continue
		var state: Dictionary = states[index]
		var gap := wrapf(state.distance - metres, -length * 0.5, length * 0.5)
		var closure: float = speed - state.speed
		if gap < 0 and gap > -maxf(12.0, speed * 0.8) and closure < 2.0:
			defending = true
		if gap < -maxf(15.0, -closure * 2.0) or gap > horizon:
			continue
		nearby.append({"gap": gap, "lateral": state.lateral, "closure": closure})
		if absf(lateral) > pace.track.road_width / 2:
			waiting = waiting or (gap <= LENGTH and gap > -maxf(LENGTH, state.speed * 1.6))
		if absf(gap) < LENGTH + 1.5 and absf(lateral - state.lateral) > Car.WIDTH * 0.75:
			if lateral > state.lateral:
				left = maxf(left, state.lateral + CLEARANCE)
			else:
				right = minf(right, state.lateral - CLEARANCE)
			action = "alongside"
	_stalled = _stalled + delta if speed < 1.0 and not waiting else 0.0
	rescue = _stalled > 3.5
	if waiting:
		action = "yield"
		var hold := pace.command(self_state, lateral, 0.0)
		hold.throttle = 0.0
		hold.brake = 0.65
		return hold
	var desired := pace.line(metres + 6.5 + speed * 0.43)
	if absf(lateral) > width:
		action = "merge"
		limit = 12.0
		desired = clampf(lateral, -width + 1.0, width - 1.0)
	else:
		nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap < b.gap)
		for rival in nearby:
			var distance: float = rival.gap
			var ahead := maxf(0.0, speed - rival.closure)
			var approach := maxf(pace.stopping_distance(speed) - pace.stopping_distance(ahead), rival.closure * 2.3)
			if distance <= 0.0 or distance > LENGTH + 4.0 + speed * headway + maxf(0.0, approach):
				continue
			if absf(desired - rival.lateral) >= CLEARANCE and absf(lateral - rival.lateral) >= Car.WIDTH:
				continue
			var passing := false
			if rival.closure > 0.7 or absf(lateral - rival.lateral) > Car.WIDTH:
				var side := 1.0 if lateral >= rival.lateral else -1.0
				for direction: float in [side, -side]:
					var lane: float = rival.lateral + direction * CLEARANCE
					if lane < left or lane > right:
						continue
					if nearby.any(func(other: Dictionary) -> bool:
						return absf(other.lateral - lane) < CLEARANCE - 0.01 and other.gap < distance + LENGTH and other.gap > -LENGTH - maxf(0, -other.closure)):
						continue
					desired = lane
					passing = true
					action = "pass"
					break
			if not passing:
				action = "follow"
				var safe := maxf(0.0, distance - LENGTH - 2.5 - speed * headway)
				if ahead < 1.0 and distance < LENGTH + 4.0:
					limit = 0.0
				limit = minf(limit, sqrt(ahead * ahead + 2.0 * pace.braking(lerpf(ahead, speed, 0.6)) * safe))
			break
	if is_inf(_target):
		_target = lateral
	_target = move_toward(_target, clampf(desired, left, right), delta * 4.5)
	var input := pace.command(self_state, _target, limit)
	if limit < 0.1:
		input.throttle = 0.0
		input.brake = maxf(input.brake, 0.4)
	if self_state.charge > 0.0 and action != "merge" and input.throttle > 0.5 and input.brake == 0:
		input.wing = absf(input.steer) < 0.05
		var contest := defending or action in ["pass", "alongside"]
		input.boost = input.wing and action != "follow" and speed > 45.0 and (contest or self_state.charge > 0.48)
	return input

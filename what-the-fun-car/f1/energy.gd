extends RefCounted

const CAPACITY := 4000000.0
const INITIAL := 0.65
const MOTOR := 120000.0

var enabled := true
var charge := INITIAL
var wing_ready := false
var boost_ready := false
var recovering := false
var wing_open := false
var deploying := false
var recovered := 0.0
var deployed := 0.0


func boost(requested: bool, throttle: float, speed: float, dt: float) -> float:
	boost_ready = enabled and speed > 8 and throttle > 0.0 and charge > 0
	deploying = requested and boost_ready
	if not deploying:
		return 0.0
	var power := minf(MOTOR, 0.42 * speed * speed * speed) * throttle
	var cost := minf(charge * CAPACITY, power * dt)
	charge = maxf(0.0, (charge * CAPACITY - cost) / CAPACITY)
	deployed += cost
	return cost / (dt * speed)


func recover(watts: float, dt: float) -> void:
	var stored := minf((1.0 - charge) * CAPACITY, minf(MOTOR, watts) * 0.75 * dt)
	recovered += stored
	charge = minf(1.0, charge + stored / CAPACITY)

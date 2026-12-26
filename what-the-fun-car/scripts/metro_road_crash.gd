extends RefCounted

const Wallet = preload("res://scripts/metro_wallet.gd")
const MIN_CLOSING_SPEED := 3.0
const MIN_DRIVER_SPEED := 2.0
const CHAIN_SECONDS := 1.0
const FEE := 3

var involved: Array[PhysicsBody3D] = []
var responsible: Array[PhysicsBody3D] = []
var position: Vector3
var approach_velocity: Vector3
var active: bool:
	get:
		return not involved.is_empty()
var _elapsed := 0.0
var _driver_motion: Vector3
var _report: Dictionary


func contact(target: PhysicsBody3D, player_velocity: Vector3, other_velocity: Vector3, normal: Vector3, point: Vector3) -> void:
	if not (target.is_in_group(&"metro_city_traffic") or target.is_in_group(&"metro_city_parked_cars")):
		return
	if target.damage.wrecked or target in involved or _elapsed >= CHAIN_SECONDS:
		return
	var closing_speed := (other_velocity - player_velocity).dot(normal)
	if closing_speed < MIN_CLOSING_SPEED:
		return
	if not active:
		position = point
		approach_velocity = player_velocity
		_driver_motion = player_velocity
	involved.append(target)
	var driver_speed := -player_velocity.dot(normal)
	if _elapsed > 0.0:
		driver_speed = minf(driver_speed, -_driver_motion.dot(normal))
	if driver_speed >= MIN_DRIVER_SPEED and driver_speed * 2.0 >= closing_speed:
		responsible.append(target)


func record(wallet: Wallet) -> void:
	if not active or (not _report.is_empty() and _report.involved == involved.size()):
		return
	var prior_points: int = wallet.points if _report.is_empty() else _report.prior_points
	if not responsible.is_empty():
		wallet.points = mini(Wallet.POINT_LIMIT, prior_points + responsible.size())
		wallet.safe_metres = 0.0
	var amount := 0 if responsible.is_empty() else -FEE
	var facts := {"involved": involved.size(), "responsible": responsible.size()}
	if _report.is_empty():
		facts.prior_points = prior_points
		wallet.open_case("crash", amount, MetroCityRoads.district_at(Vector2(position.x, position.z)), facts)
		_report = wallet.pending.back()
	else:
		_report.merge(facts, true)
		_report.amount = amount
		wallet.save()


func advance(delta: float, wallet: Wallet) -> bool:
	if involved.size() > responsible.size():
		_driver_motion = Vector3.ZERO
	record(wallet)
	_elapsed += delta
	return _elapsed >= CHAIN_SECONDS


func settle(wallet: Wallet) -> Dictionary:
	var receipt := wallet.settle(_report.id)
	involved.clear()
	responsible.clear()
	_report = {}
	_elapsed = 0.0
	return receipt

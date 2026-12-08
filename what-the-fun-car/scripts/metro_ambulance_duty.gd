extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const CALL := ["old_town_transfer_v1", "Old Town Transfer", "Pick up the patient and drive to Metro Hospital. Choose the tight shortcut or the wide streets."]
const START := Vector3(-301.0, 0.76, 157.6)
const PICKUP := Vector3(-271.0, 0.045, 157.6)
const HOSPITAL := Vector3(-212.0, 0.045, 317.0)
const PICKUP_NAME := "Old Town Pickup"
const HOSPITAL_NAME := "Metro Hospital"
const ROUTE_DIRECTIONS := "Short · Market Passage\nWide · Arts Diagonal via Foundry"
const BAY_SIZE := Vector2(5.4, 9.4)
const PARK_HALF_SIZE := Vector2(1.7, 2.5)
const PARK_SPEED := 1.0 / 3.6
const HARD_BRAKE_INPUT := 0.72
const BRAKE_RELEASE_INPUT := 0.35
const HARD_BRAKE_SPEED_KPH := 24.0
const ROUGH_IMPACT_SPEED := 2.5
const ROUGH_WARNING_SECONDS := 2.0

enum Phase { PICKUP, TRANSFER, DELIVERED }

var _pickup_bay: Node3D
var _hospital_bay: Node3D
var _route_signs: Node3D
var _warning_remaining := 0.0
var _rough_merge_remaining := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), START)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var west := Basis(Vector3.UP, PI * 0.5)
	var east := Basis(Vector3.UP, -PI * 0.5)
	_pickup_bay = make_bay_at(Transform3D(east, PICKUP), AppLocale.t(PICKUP_NAME), BAY_SIZE)
	_hospital_bay = make_bay_at(Transform3D(east, HOSPITAL), AppLocale.t(HOSPITAL_NAME), BAY_SIZE)
	_world = SCENERY.new()
	add_child(_world)
	_world.setup_medical_sites(Transform3D(west, PICKUP + Vector3.BACK * 4.5), _hospital_bay.global_transform, AppLocale.t(HOSPITAL_NAME))
	_route_signs = Node3D.new()
	add_child(_route_signs)
	for route: Array in [[Vector3(-239, 3.2, 169), "Short · Market Passage"], [Vector3(-217, 3.2, 155), "Wide · Arts Diagonal"]]:
		var sign := Label3D.new()
		sign.position = route[0]
		sign.text = AppLocale.t(route[1])
		sign.pixel_size = 0.022
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = LINE_COLOR
		sign.outline_modulate = Color("163842")
		_route_signs.add_child(sign)
	_route_signs.hide()
	_guide_to(_pickup_bay, PICKUP_NAME, "Pick up the patient", "PICK UP")
	detail = "Stop in the marked bay"


func describe_work() -> String:
	return ["Awaiting patient", "Patient aboard", "Patient delivered"][stage]


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if stage != Phase.TRANSFER:
		return
	_rough_merge_remaining = maxf(0.0, _rough_merge_remaining - delta)
	_warning_remaining = maxf(0.0, _warning_remaining - delta)
	var hard_brake := not _hard_brake_held and brake_input >= HARD_BRAKE_INPUT and car.speed_kph >= HARD_BRAKE_SPEED_KPH
	if hard_brake:
		_hard_brake_held = true
		_warn_rough_event()
	elif brake_input < BRAKE_RELEASE_INPUT:
		_hard_brake_held = false
	var near_hospital := car.global_position.distance_squared_to(HOSPITAL) < SCENE_RADIUS * SCENE_RADIUS
	wants_siren = not near_hospital
	objective = "Rough ride · Metro Hospital" if _warning_remaining > 0.0 else HOSPITAL_NAME
	detail = "Stop in the marked bay" if near_hospital else ROUTE_DIRECTIONS


func operate(car: ArcadeCar) -> void:
	match stage:
		Phase.PICKUP:
			if not _parked_in(_pickup_bay, car):
				return
			stage = Phase.TRANSFER
			_world.set_medical_loaded(true)
			_route_signs.show()
			wants_siren = true
			_guide_to(_hospital_bay, HOSPITAL_NAME, HOSPITAL_NAME, "HAND OFF")
			detail = ROUTE_DIRECTIONS
		Phase.TRANSFER:
			if not _parked_in(_hospital_bay, car):
				return
			stage = Phase.DELIVERED
			work_done = 1
			completed = true
			_world.set_medical_loaded(false)
			_route_signs.hide()
			wants_siren = false
			action_label = ""


func register_impact(impact: float) -> void:
	if stage == Phase.TRANSFER and impact > ROUGH_IMPACT_SPEED:
		_warn_rough_event()


func _warn_rough_event() -> void:
	if _rough_merge_remaining > 0.0:
		return
	quality += 1.0
	_warning_remaining = ROUGH_WARNING_SECONDS
	_rough_merge_remaining = ArcadeCar.IMPACT_COOLDOWN


func _parked_in(bay: Node3D, car: ArcadeCar) -> bool:
	var offset := bay.to_local(car.global_position)
	return car.grounded and car.linear_velocity.length() < PARK_SPEED and absf(offset.x) <= PARK_HALF_SIZE.x and absf(offset.z) <= PARK_HALF_SIZE.y and absf(offset.y) < 1.2


func _guide_to(bay: Node3D, caption: String, instruction: String, action: String) -> void:
	set_target(bay, instruction, action)
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR)

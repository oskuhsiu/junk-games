class_name DrivingSoundscape
extends Node

const GRAND_TOURER := preload("res://assets/audio/world/gt_exhaust.wav")
const UTILITY := preload("res://assets/audio/world/utility_motor.wav")
const TRUCK := preload("res://assets/audio/world/truck_diesel.wav")
const MACHINERY := preload("res://assets/audio/world/plant_diesel.wav")
const TRACKED := preload("res://assets/audio/world/track_diesel.wav")
const PROPELLER := preload("res://assets/audio/world/piston_prop.wav")
const TURBOPROP := preload("res://assets/audio/world/twin_prop.wav")
const JET := preload("res://assets/audio/world/fan_jet.wav")
const ENGINES := {
	"comet_gt_v1": GRAND_TOURER,
	"patrol_car": GRAND_TOURER,
	"fire_engine": TRUCK,
	"ambulance": UTILITY,
	"box_truck": TRUCK,
	"road_roller": MACHINERY,
	"city_bus": TRUCK,
	"metro_bus": TRUCK,
	"parade_tank": TRACKED,
	"alder_locomotive": TRUCK,
	"airfield_plane": PROPELLER,
	"biplane": PROPELLER,
	"twin_turboprop": TURBOPROP,
	"jet_airliner": JET,
	"flatbed_tow": TRUCK,
	"mail_van": UTILITY,
	"baggage_tug": MACHINERY,
	"refuse_truck": TRUCK,
	"street_sweeper": MACHINERY,
	"snowplow": TRUCK,
	"bucket_truck": TRUCK,
	"mobile_crane": MACHINERY,
	"concrete_mixer": TRUCK,
	"excavator": TRACKED,
	"forklift": MACHINERY,
	"farm_tractor": MACHINERY,
	"broadcast_truck": UTILITY,
}
const ENGINE_RESPONSE := {
	GRAND_TOURER: Vector3(0.68, 1.50, 0.68),
	UTILITY: Vector3(0.81, 0.98, 0.35),
	TRUCK: Vector3(0.85, 0.74, 0.32),
	MACHINERY: Vector3(0.90, 0.66, 0.48),
	TRACKED: Vector3(0.84, 0.77, 0.44),
	PROPELLER: Vector3(0.80, 0.76, 0.44),
	TURBOPROP: Vector3(0.81, 0.65, 0.38),
	JET: Vector3(0.72, 0.91, 0.51),
}
const DESTINATIONS := {
	&"port_alder": preload("res://assets/audio/world/port_alder_waterfront.ogg"),
	&"copper_basin": preload("res://assets/audio/world/copper_basin_quarry.ogg"),
	&"pine_pass": preload("res://assets/audio/world/pine_pass_forest.ogg"),
	&"sunlit_room": preload("res://assets/audio/world/sunlit_room_ambience.ogg"),
	&"metro_city": preload("res://assets/audio/world/metro_city_ambience.ogg"),
}

var _ambience := AudioStreamPlayer.new()


func _ready() -> void:
	_ambience.volume_db = -16.0
	add_child(_ambience)


static func engine_for(vehicle_id: String) -> AudioStream:
	return ENGINES.get(vehicle_id)


static func engine_pitch(vehicle_id: String, speed: float, load: float) -> float:
	var sound := engine_for(vehicle_id)
	if sound == null:
		return 0.0
	var response: Vector3 = ENGINE_RESPONSE[sound]
	return response.x + speed * response.y + load * response.z


func update_destination(destination: StringName, delta: float) -> void:
	var stream: AudioStream = DESTINATIONS.get(destination)
	if _ambience.stream != stream:
		_ambience.stop()
		_ambience.stream = stream
		if stream != null:
			_ambience.volume_linear = 0.0
			_ambience.play()
	if stream != null:
		_ambience.volume_linear = lerpf(_ambience.volume_linear, db_to_linear(-16.0), 1.0 - exp(-5.0 * delta))

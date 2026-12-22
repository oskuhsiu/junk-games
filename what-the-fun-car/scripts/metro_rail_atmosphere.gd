extends Node

const Stock := preload("res://scripts/alder_rail_stock.gd")
const SURFACE_AMBIENCE := preload("res://assets/audio/rail/rail_surface_ambience.ogg")
const UNDERGROUND_AMBIENCE := preload("res://assets/audio/rail/rail_underground_ambience.ogg")
const UNDERGROUND_ROAR := preload("res://assets/audio/rail/rail_underground_roar.ogg")
const PORTAL_WHOOSH := preload("res://assets/audio/rail/rail_portal_whoosh.wav")

var enclosure := 0.0
var target_enclosure := 0.0
var consist_coverage := 0.0
var hall_enclosure := 0.0
var environment: Environment
var outdoor: AudioStreamPlayer
var ventilation: AudioStreamPlayer
var rail_echo: AudioStreamPlayer
var portal_whoosh: AudioStreamPlayer
var _camera: Camera3D
var _previous_environment: Environment
var _surface_ambient: Color
var _surface_energy := 0.0
var _surface_fog: Color
var _surface_density := 0.0
var _surface_exposure := 1.0
var _inside_portal := false
var _rail_eq: AudioEffectEQ6
var _rail_reverb: AudioEffectReverb
var _voices: Array[AudioStreamPlayer]
var _applied_enclosure := -1.0
var _applied_tunnel := -1.0
var _applied_hall := -1.0
var _applied_cab := false
var _acoustics_initialized := false
var _outdoor_vol := -1.0
var _vent_vol := -1.0
var _echo_vol := -1.0
var _echo_pitch := -1.0


func setup(camera: Camera3D) -> void:
	_camera = camera
	_previous_environment = camera.environment
	var source := camera.environment if camera.environment != null else camera.get_world_3d().environment
	environment = source.duplicate()
	_surface_ambient = environment.ambient_light_color
	_surface_energy = environment.ambient_light_energy
	_surface_fog = environment.fog_light_color
	_surface_density = environment.fog_density
	_surface_exposure = environment.tonemap_exposure
	camera.environment = environment
	var bus := AudioServer.get_bus_index(Stock.RAIL_BUS)
	_rail_eq = AudioServer.get_bus_effect(bus, 0)
	_rail_reverb = AudioServer.get_bus_effect(bus, 1)
	outdoor = Stock.rail_player(self, SURFACE_AMBIENCE)
	ventilation = Stock.rail_player(self, UNDERGROUND_AMBIENCE)
	rail_echo = Stock.rail_player(self, UNDERGROUND_ROAR)
	portal_whoosh = Stock.rail_player(self, PORTAL_WHOOSH)
	_voices = [outdoor, ventilation, rail_echo, portal_whoosh]
	for bed in [outdoor, ventilation, rail_echo]:
		bed.play()


func update(delta: float, camera_position: Vector3, network: RefCounted, speed_mps: float, running: bool, immediate := false, cab_view := false) -> void:
	var camera_mileage: float = network.metro_mileage(camera_position)
	var in_hall := false
	if camera_mileage < 0.0:
		target_enclosure = 0.0
	else:
		var entry := smoothstep(network.PORTAL_IN - 10.0, network.PORTAL_IN + 14.0, camera_mileage)
		var exit := 1.0 - smoothstep(network.PORTAL_OUT - 14.0, network.PORTAL_OUT + 10.0, camera_mileage)
		var frame: Transform3D = network.edge_frame(network.METRO_EDGE, camera_mileage)
		var local_camera := frame.affine_inverse() * camera_position
		in_hall = network.inside_metro_hall(camera_mileage)
		var right_wall := 10.5 if in_hall else 4.3
		var lateral := smoothstep(-4.3, -3.9, local_camera.x) * (1.0 - smoothstep(right_wall - 0.4, right_wall, local_camera.x))
		var below_roof := 1.0 - smoothstep(4.8, 5.15, local_camera.y)
		var above_floor := smoothstep(-1.0, -0.2, local_camera.y)
		var along_corridor := 1.0 - smoothstep(2.0, 5.0, absf(local_camera.z))
		target_enclosure = entry * exit * lateral * below_roof * above_floor * along_corridor
	var response := 1.0 if immediate else 1.0 - exp(-4.0 * delta)
	enclosure = lerpf(enclosure, target_enclosure, response)
	if target_enclosure == 0.0 and enclosure < 0.0005:
		enclosure = 0.0
	var target_hall := target_enclosure if in_hall else 0.0
	hall_enclosure = lerpf(hall_enclosure, target_hall, response)
	if target_hall == 0.0 and hall_enclosure < 0.0005:
		hall_enclosure = 0.0
	var on_metro: bool = network.route_uses_metro()
	if not on_metro:
		consist_coverage = 0.0
	else:
		var segments := ceili((network.rear_extent + network.front_extent) / 2.0)
		var coverage := 0.0
		for index in segments:
			var offset: float = lerpf(-network.rear_extent, network.front_extent, (float(index) + 0.5) / segments)
			var location: Vector2 = network.location_at(offset)
			if int(location.x) == network.METRO_EDGE:
				coverage += smoothstep(network.PORTAL_IN - 1.0, network.PORTAL_IN + 1.0, location.y) * (1.0 - smoothstep(network.PORTAL_OUT - 1.0, network.PORTAL_OUT + 1.0, location.y))
		consist_coverage = coverage / segments
	if _applied_enclosure < 0.0 or absf(enclosure - _applied_enclosure) > 0.0002:
		_applied_enclosure = enclosure
		environment.ambient_light_color = _surface_ambient.lerp(Color("a5bac3"), enclosure)
		environment.ambient_light_energy = lerpf(_surface_energy, 0.19, enclosure)
		environment.fog_light_color = _surface_fog.lerp(Color("344a53"), enclosure)
		environment.fog_density = lerpf(_surface_density, 0.008, enclosure)
		environment.fog_sky_affect = 0.0
		environment.tonemap_exposure = lerpf(_surface_exposure, _surface_exposure * 1.04, enclosure)
	for voice in _voices:
		if voice.stream_paused == running:
			voice.stream_paused = not running
	if not running:
		return
	var speed := absf(speed_mps)
	var pace := smoothstep(0.0, 12.0, speed)
	var cabin := 0.78 if cab_view else 1.0
	var outdoor_vol := (1.0 - enclosure) * (0.31 - 0.1 * pace) * cabin
	if _outdoor_vol < 0.0 or absf(outdoor_vol - _outdoor_vol) > 0.0005 or (outdoor_vol == 0.0) != (_outdoor_vol == 0.0):
		_outdoor_vol = outdoor_vol
		outdoor.volume_linear = outdoor_vol
	var vent_vol := enclosure * (0.2 + 0.12 * hall_enclosure) * cabin
	if _vent_vol < 0.0 or absf(vent_vol - _vent_vol) > 0.0005 or (vent_vol == 0.0) != (_vent_vol == 0.0):
		_vent_vol = vent_vol
		ventilation.volume_linear = vent_vol
	var echo_vol := lerpf(enclosure, consist_coverage, 0.24) * sqrt(pace) * (0.38 - 0.16 * hall_enclosure) * cabin
	if _echo_vol < 0.0 or absf(echo_vol - _echo_vol) > 0.0005 or (echo_vol == 0.0) != (_echo_vol == 0.0):
		_echo_vol = echo_vol
		rail_echo.volume_linear = echo_vol
	var echo_pitch := 0.77 + 0.021 * speed
	if _echo_pitch < 0.0 or absf(echo_pitch - _echo_pitch) > 0.0005:
		_echo_pitch = echo_pitch
		rail_echo.pitch_scale = echo_pitch
	var inside := false
	if on_metro:
		var nose: Vector2 = network.location_at()
		inside = int(nose.x) == network.METRO_EDGE and network.inside_tunnel(nose.y)
	if not immediate and inside != _inside_portal and speed > 2.0:
		portal_whoosh.pitch_scale = 0.81 + 0.017 * speed
		portal_whoosh.volume_linear = cabin * (0.22 + 0.44 * pace)
		portal_whoosh.play()
	_inside_portal = inside
	if not _acoustics_initialized or _applied_cab != cab_view or absf(enclosure - _applied_tunnel) > 0.0005 or absf(hall_enclosure - _applied_hall) > 0.0005:
		_acoustics_initialized = true
		_applied_tunnel = enclosure
		_applied_hall = hall_enclosure
		_applied_cab = cab_view
		_set_acoustics(enclosure, hall_enclosure, cab_view)


func _set_acoustics(tunnel: float, hall: float, cab: bool) -> void:
	_rail_eq.set_band_gain_db(1, 4.25 * tunnel - 1.35 * hall)
	_rail_eq.set_band_gain_db(4, -1.6 * tunnel - (2.5 if cab else 0.0))
	_rail_eq.set_band_gain_db(5, -2.8 * tunnel - (4.0 if cab else 0.0))
	_rail_reverb.room_size = 0.48 + 0.11 * tunnel + 0.28 * hall
	_rail_reverb.wet = 0.42 * tunnel + 0.15 * hall
	_rail_reverb.dry = 1.0 - 0.14 * tunnel


func _exit_tree() -> void:
	if is_instance_valid(_camera) and _camera.environment == environment:
		_camera.environment = _previous_environment
	_set_acoustics(0.0, 0.0, false)

extends Node

const SURFACE_AMBIENCE := preload("res://assets/audio/rail/rail_surface_ambience.ogg")
const UNDERGROUND_AMBIENCE := preload("res://assets/audio/rail/rail_underground_ambience.ogg")
const UNDERGROUND_ROAR := preload("res://assets/audio/rail/rail_underground_roar.ogg")
const PORTAL_WHOOSH := preload("res://assets/audio/rail/rail_portal_whoosh.wav")
const RAIL_BUS := &"Rail"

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
var _previous_inside_tunnel := false
var _portal_sampled := false
var _portal_cooldown := 0.0
var _rail_eq: AudioEffectEQ6
var _rail_reverb: AudioEffectReverb
var _applied_enclosure := -1.0
var _applied_hall := -1.0
var _applied_cab := false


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
	var bus := AudioServer.get_bus_index(RAIL_BUS)
	assert(bus != -1)
	_rail_eq = AudioServer.get_bus_effect(bus, 0) as AudioEffectEQ6
	_rail_reverb = AudioServer.get_bus_effect(bus, 1) as AudioEffectReverb
	assert(_rail_eq != null and _rail_reverb != null)
	outdoor = _player("SurfaceAmbience", SURFACE_AMBIENCE)
	ventilation = _player("TunnelVentilation", UNDERGROUND_AMBIENCE)
	rail_echo = _player("TunnelRailResonance", UNDERGROUND_ROAR)
	portal_whoosh = AudioStreamPlayer.new()
	portal_whoosh.name = "TunnelPortalWhoosh"
	portal_whoosh.stream = PORTAL_WHOOSH
	portal_whoosh.bus = &"Master"
	portal_whoosh.max_polyphony = 2
	portal_whoosh.volume_db = -80.0
	add_child(portal_whoosh)
	_reset_rail_bus()


func update(delta: float, camera_position: Vector3, network: RefCounted, speed_mps: float, running: bool, immediate := false, cab_view := false) -> void:
	var camera_mileage: float = network.metro_mileage(camera_position)
	var entry := smoothstep(network.PORTAL_IN - 10.0, network.PORTAL_IN + 14.0, camera_mileage)
	var exit := 1.0 - smoothstep(network.PORTAL_OUT - 14.0, network.PORTAL_OUT + 10.0, camera_mileage)
	var frame: Transform3D = network.edge_frame(network.METRO_EDGE, camera_mileage)
	var local_camera := frame.affine_inverse() * camera_position
	var in_hall: bool = network.inside_metro_hall(camera_mileage)
	var right_wall := 10.5 if in_hall else 4.3
	var lateral := smoothstep(-4.3, -3.9, local_camera.x) * (1.0 - smoothstep(right_wall - 0.4, right_wall, local_camera.x))
	var below_roof := 1.0 - smoothstep(4.8, 5.15, local_camera.y)
	var above_floor := smoothstep(-1.0, -0.2, local_camera.y)
	var along_corridor := 1.0 - smoothstep(2.0, 5.0, absf(local_camera.z))
	target_enclosure = entry * exit * lateral * below_roof * above_floor * along_corridor
	var response := 1.0 if immediate else 1.0 - exp(-4.0 * delta)
	enclosure = lerpf(enclosure, target_enclosure, response)
	var target_hall := target_enclosure if in_hall else 0.0
	hall_enclosure = lerpf(hall_enclosure, target_hall, response)
	var segments := ceili((network.rear_extent + network.front_extent) / 2.0)
	var coverage := 0.0
	for index in segments:
		var offset: float = lerpf(-network.rear_extent, network.front_extent, (float(index) + 0.5) / segments)
		var location: Vector2 = network.location_at(offset)
		if int(location.x) == network.METRO_EDGE:
			coverage += smoothstep(network.PORTAL_IN - 1.0, network.PORTAL_IN + 1.0, location.y) * (1.0 - smoothstep(network.PORTAL_OUT - 1.0, network.PORTAL_OUT + 1.0, location.y))
	consist_coverage = coverage / segments
	environment.ambient_light_color = _surface_ambient.lerp(Color("a5bac3"), enclosure)
	environment.ambient_light_energy = lerpf(_surface_energy, 0.19, enclosure)
	environment.fog_light_color = _surface_fog.lerp(Color("344a53"), enclosure)
	environment.fog_density = lerpf(_surface_density, 0.008, enclosure)
	environment.fog_sky_affect = 0.0
	environment.tonemap_exposure = lerpf(_surface_exposure, _surface_exposure * 1.04, enclosure)
	var speed := absf(speed_mps)
	var inside_corridor: bool = network.inside_tunnel(camera_mileage) and lateral * below_roof * above_floor * along_corridor > 0.5
	if running:
		_portal_cooldown = maxf(0.0, _portal_cooldown - delta)
	if immediate or not _portal_sampled:
		_previous_inside_tunnel = inside_corridor
		_portal_sampled = true
	elif inside_corridor != _previous_inside_tunnel:
		_previous_inside_tunnel = inside_corridor
		if running and speed >= 3.0 and _portal_cooldown <= 0.0:
			var intensity := clampf((speed - 3.0) / 24.0, 0.0, 1.0)
			portal_whoosh.volume_db = lerpf(-15.0, -5.0, intensity)
			portal_whoosh.pitch_scale = lerpf(0.86, 1.18, intensity) * (0.94 if inside_corridor else 1.08)
			portal_whoosh.play()
			_portal_cooldown = 1.0
	var outdoor_gain := -22.5 if cab_view else -18.5
	outdoor.volume_linear = db_to_linear(outdoor_gain) * sqrt(1.0 - enclosure)
	var ventilation_gain := lerpf(-17.5, -14.5, hall_enclosure)
	ventilation.volume_linear = db_to_linear(ventilation_gain) * sqrt(enclosure)
	var moving := smoothstep(0.25, 11.0, speed)
	var bore_factor := lerpf(1.0, 0.72, hall_enclosure)
	var echo_level := sqrt(consist_coverage) * lerpf(0.32, 1.0, enclosure) * bore_factor
	var roar_gain := -11.5 if cab_view else -10.0
	rail_echo.volume_linear = db_to_linear(roar_gain) * echo_level * moving
	rail_echo.pitch_scale = clampf(0.68 + speed / 24.0, 0.68, 1.72)
	_update_rail_bus(enclosure, hall_enclosure, cab_view, immediate)
	for player: AudioStreamPlayer in [outdoor, ventilation, rail_echo, portal_whoosh]:
		if player.stream_paused != not running:
			player.stream_paused = not running


func _update_rail_bus(enclosed: float, hall: float, cab_view: bool, force := false) -> void:
	if not force and absf(enclosed - _applied_enclosure) < 0.004 and absf(hall - _applied_hall) < 0.004 and cab_view == _applied_cab:
		return
	_applied_enclosure = enclosed
	_applied_hall = hall
	_applied_cab = cab_view
	_rail_eq.set_band_gain_db(0, lerpf(0.0, lerpf(3.0, 1.5, hall), enclosed))
	_rail_eq.set_band_gain_db(1, lerpf(0.0, lerpf(4.5, 2.5, hall), enclosed))
	_rail_eq.set_band_gain_db(2, lerpf(0.0, lerpf(3.2, 1.8, hall), enclosed))
	_rail_eq.set_band_gain_db(3, lerpf(0.0, lerpf(-0.5, 0.5, hall), enclosed))
	_rail_eq.set_band_gain_db(4, lerpf(0.0, lerpf(-2.4, -0.8, hall), enclosed) + (-1.0 if cab_view else 0.0))
	_rail_eq.set_band_gain_db(5, lerpf(0.0, lerpf(-6.5, -3.5, hall), enclosed) + (-2.5 if cab_view else 0.0))
	_rail_reverb.wet = lerpf(0.0, lerpf(0.42, 0.56, hall), enclosed)
	_rail_reverb.dry = lerpf(1.0, lerpf(0.88, 0.84, hall), enclosed)
	_rail_reverb.room_size = lerpf(0.18, lerpf(0.56, 0.84, hall), enclosed)
	_rail_reverb.damping = lerpf(0.72, lerpf(0.32, 0.24, hall), enclosed)
	_rail_reverb.spread = lerpf(0.45, lerpf(0.86, 1.0, hall), enclosed)
	_rail_reverb.predelay_msec = lerpf(20.0, lerpf(22.0, 38.0, hall), enclosed)
	_rail_reverb.predelay_feedback = lerpf(0.0, lerpf(0.28, 0.22, hall), enclosed)


func _reset_rail_bus() -> void:
	if _rail_eq != null and _rail_reverb != null:
		_update_rail_bus(0.0, 0.0, false, true)


func _player(node_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = &"Master"
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _exit_tree() -> void:
	if is_instance_valid(_camera) and _camera.environment == environment:
		_camera.environment = _previous_environment
	_reset_rail_bus()
	for player: AudioStreamPlayer in [outdoor, ventilation, rail_echo, portal_whoosh]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

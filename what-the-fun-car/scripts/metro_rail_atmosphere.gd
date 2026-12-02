extends Node

const CITY := preload("res://assets/audio/world/metro_city_ambience.ogg")
const SAMPLE_RATE := 22050

var enclosure := 0.0
var target_enclosure := 0.0
var consist_coverage := 0.0
var environment: Environment
var outdoor: AudioStreamPlayer
var ventilation: AudioStreamPlayer
var rail_echo: AudioStreamPlayer
var _camera: Camera3D
var _previous_environment: Environment
var _surface_ambient: Color
var _surface_energy := 0.0
var _surface_fog: Color
var _surface_density := 0.0
var _surface_exposure := 1.0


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
	outdoor = _player("SurfaceAmbience", CITY)
	ventilation = _player("TunnelVentilation", _render_loop(false))
	rail_echo = _player("TunnelRailResonance", _render_loop(true))


func update(delta: float, camera_position: Vector3, network: RefCounted, speed_mps: float, running: bool, immediate := false) -> void:
	var camera_mileage: float = network.metro_mileage(camera_position)
	var entry := smoothstep(network.PORTAL_IN - 10.0, network.PORTAL_IN + 14.0, camera_mileage)
	var exit := 1.0 - smoothstep(network.PORTAL_OUT - 14.0, network.PORTAL_OUT + 10.0, camera_mileage)
	var frame: Transform3D = network.edge_frame(network.METRO_EDGE, camera_mileage)
	var local_camera := frame.affine_inverse() * camera_position
	var right_wall := 10.5 if network.inside_metro_hall(camera_mileage) else 4.3
	var lateral := smoothstep(-4.3, -3.9, local_camera.x) * (1.0 - smoothstep(right_wall - 0.4, right_wall, local_camera.x))
	var below_roof := 1.0 - smoothstep(4.8, 5.15, local_camera.y)
	var above_floor := smoothstep(-1.0, -0.2, local_camera.y)
	var along_corridor := 1.0 - smoothstep(2.0, 5.0, absf(local_camera.z))
	target_enclosure = entry * exit * lateral * below_roof * above_floor * along_corridor
	var response := 1.0 if immediate else 1.0 - exp(-4.0 * delta)
	enclosure = lerpf(enclosure, target_enclosure, response)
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
	outdoor.volume_linear = db_to_linear(-34.0) * sqrt(1.0 - enclosure)
	ventilation.volume_linear = db_to_linear(-25.0) * sqrt(enclosure)
	var moving := smoothstep(0.0, 12.0, absf(speed_mps))
	var echo_level := sqrt(consist_coverage) * lerpf(0.35, 1.0, enclosure)
	rail_echo.volume_linear = db_to_linear(-23.0) * echo_level * moving
	rail_echo.pitch_scale = 0.65 + minf(absf(speed_mps) / 18.0, 1.15)
	for player: AudioStreamPlayer in [outdoor, ventilation, rail_echo]:
		player.stream_paused = not running


func _player(node_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = &"Master"
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _render_loop(rolling: bool) -> AudioStreamWAV:
	var duration := 2.0
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 308 if rolling else 307
	var filtered := 0.0
	for index in count:
		var time := float(index) / SAMPLE_RATE
		filtered = lerpf(filtered, random.randf_range(-1.0, 1.0), 0.035 if rolling else 0.012)
		var value := filtered * 0.65 + sin(TAU * 60.0 * time) * 0.055 + sin(TAU * 120.0 * time) * 0.025
		if rolling:
			value = filtered * 0.30 + sin(TAU * 92.0 * time) * 0.10 + sin(TAU * 184.0 * time) * 0.04
			for strike: float in [0.06, 0.14, 0.56, 0.64, 1.06, 1.14, 1.56, 1.64]:
				var age := time - strike
				if age >= 0.0 and age < 0.32:
					value += sin(TAU * age * 220.0) * exp(-age * 17.0) * 0.18
		var seam := minf(time / 0.025, 1.0) * minf((duration - time) / 0.025, 1.0)
		data.encode_s16(index * 2, roundi(clampf(value * seam, -0.95, 0.95) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream


func _exit_tree() -> void:
	if is_instance_valid(_camera) and _camera.environment == environment:
		_camera.environment = _previous_environment
	for player: AudioStreamPlayer in [outdoor, ventilation, rail_echo]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

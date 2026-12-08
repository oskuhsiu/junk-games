extends Node3D

enum TrainId { ALDER_27, PUYUMA, TAROKO, EMU3000, METRO_EMU3000 }

const CAB_EYE := Vector3(-0.62, 2.82, -3.92)
const OBSERVATION_EYE := Vector3(-0.62, 2.82, 4.86)
const COACH_OFFSET := -12.0
const SERVICE_DOOR_SILL := Vector3(1.38, 0.99, -5.03)
const WHEEL_RADIUS := 0.43
const FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const PETROL := Color("235a56")
const IVORY := Color("f4e8c9")
const CORAL := Color("c4543d")
const GOLD := Color("d7ae57")
const INK := Color("203638")
const STEEL := Color("91a29b")
const DARK := Color("303c3c")
const GLASS := Color(0.36, 0.61, 0.65, 0.16)
const RAIL_BUS := &"Rail"
const DIESEL_SURFACE := preload("res://assets/audio/rail/rail_diesel_surface.wav")
const EMU_SURFACE := preload("res://assets/audio/rail/rail_emu_surface.wav")
const METRO_TRACTION := preload("res://assets/audio/rail/rail_metro_traction.wav")
const SURFACE_ROLL := preload("res://assets/audio/rail/rail_surface_roll.ogg")
const BRAKE_LOOP := preload("res://assets/audio/rail/rail_brake_loop.wav")
const BRAKE_RELEASE := preload("res://assets/audio/rail/rail_brake_release.wav")
const DOOR_SURFACE := preload("res://assets/audio/rail/rail_door_surface.wav")
const DOOR_METRO_CHIME := preload("res://assets/audio/rail/rail_door_metro_chime.wav")
const HORN_DIESEL := preload("res://assets/audio/rail/rail_horn_diesel.wav")
const HORN_EMU := preload("res://assets/audio/rail/rail_horn_emu.wav")
const POINTS_CLACK := preload("res://assets/audio/rail/rail_points_clack.wav")

const TRAIN_SPECS: Array[Dictionary] = [
	{
		"id": TrainId.ALDER_27,
		"key": "alder_27",
		"name": "Alder Vale 27",
		"short_name": "ALDER 27",
		"subtitle": "2-CAR DIESEL  ·  126 KM/H",
		"accent": PETROL,
		"badge": CORAL,
		"cars": 2,
		"tilting": false,
		"rear_extent": 18.0,
		"front_extent": 6.0,
		"notch_kph": [-43.2, -18.0, -5.0, 0.0, 5.0, 10.0, 18.0, 28.0, 42.0, 60.0, 90.0, 126.0],
		"accel": 1.8,
		"decel": 2.8,
		"brake": 4.5
	},
	{
		"id": TrainId.PUYUMA,
		"key": "puyuma",
		"name": "Puyuma Express",
		"short_name": "PUYUMA",
		"subtitle": "4-CAR TILTING EMU  ·  140 KM/H",
		"accent": Color("c62c2b"),
		"badge": Color("f4f3ee"),
		"cars": 4,
		"tilting": true,
		"rear_extent": 42.5,
		"front_extent": 6.0,
		"notch_kph": [-48.0, -20.0, -5.0, 0.0, 5.0, 12.0, 22.0, 36.0, 54.0, 78.0, 110.0, 140.0],
		"accel": 2.3,
		"decel": 3.1,
		"brake": 5.0
	},
	{
		"id": TrainId.TAROKO,
		"key": "taroko",
		"name": "Taroko Express",
		"short_name": "TAROKO",
		"subtitle": "4-CAR TILTING EMU  ·  140 KM/H",
		"accent": Color("e48926"),
		"badge": Color("edf1f3"),
		"cars": 4,
		"tilting": true,
		"rear_extent": 42.5,
		"front_extent": 6.0,
		"notch_kph": [-48.0, -20.0, -5.0, 0.0, 5.0, 12.0, 22.0, 36.0, 54.0, 78.0, 110.0, 140.0],
		"accel": 2.2,
		"decel": 3.0,
		"brake": 4.9
	},
	{
		"id": TrainId.EMU3000,
		"key": "emu3000",
		"name": "Tengyun EMU3000",
		"short_name": "EMU3000",
		"subtitle": "4-CAR INTERCITY EMU  ·  150 KM/H",
		"accent": Color("1f252c"),
		"badge": Color("c8372d"),
		"cars": 4,
		"tilting": false,
		"rear_extent": 42.5,
		"front_extent": 6.0,
		"notch_kph": [-50.0, -20.0, -5.0, 0.0, 5.0, 12.0, 24.0, 40.0, 62.0, 88.0, 120.0, 150.0],
		"accel": 2.4,
		"decel": 3.2,
		"brake": 5.2
	}
]

var train_id: int = TrainId.ALDER_27
var metro_livery := false
var _body_train_id := TrainId.ALDER_27
var cars: Array[Node3D] = []
var tail_car: Node3D
var _spec: Dictionary
var _body_pivots: Array[Node3D] = []
var _service_doors: Array[Node3D] = []
var _bogie_offsets: Array[float] = []
var _couplers: Array[MeshInstance3D] = []

var locomotive: Node3D
var coach: Node3D
var door_sill: Marker3D
var _service_door: Node3D
var bogies: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var locomotive_paint: StandardMaterial3D
var _material: StandardMaterial3D
var _glass_material: StandardMaterial3D
var _glow_material: StandardMaterial3D
var _window_glow: StandardMaterial3D
var _source_meshes: Dictionary[int, Array] = {}
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _diesel: AudioStreamPlayer
var _metro_motor: AudioStreamPlayer
var _joints: AudioStreamPlayer
var _brake: AudioStreamPlayer
var _brake_release: AudioStreamPlayer
var _door: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _points: AudioStreamPlayer
var _last_position := Vector3.ZERO
var _posed := false
var _wheel_angle := 0.0
var _braking_peak_speed := 0.0
var _was_braking := false
var _brake_release_cooldown := 0.0


static func train_count() -> int:
	return TrainId.size()


static func train_spec(id: int) -> Dictionary:
	assert(id >= TrainId.ALDER_27 and id < train_count())
	if id != TrainId.METRO_EMU3000:
		return TRAIN_SPECS[id]
	return TRAIN_SPECS[TrainId.EMU3000].merged({
		"id": id,
		"key": "metro_emu3000",
		"name": "Metro EMU3000",
		"short_name": "METRO",
		"subtitle": "4-CAR METRO EMU  ·  65 KM/H",
		"accent": Color("25857c"),
		"notch_kph": [-22.0, -12.0, -5.0, 0.0, 5.0, 10.0, 18.0, 28.0, 38.0, 48.0, 57.0, 65.0]
	}, true)


func build() -> void:
	metro_livery = train_id == TrainId.METRO_EMU3000
	_body_train_id = TrainId.EMU3000 if metro_livery else train_id
	_spec = train_spec(train_id)
	if train_id == TrainId.ALDER_27:
		build_locomotive()
		coach = Node3D.new()
		coach.name = "ObservationCoach"
		add_child(coach)
		_build_coach()
		cars.assign([locomotive, coach])
		for offset: float in [COACH_OFFSET - 3.45, COACH_OFFSET + 3.45]:
			_add_bogie(offset)
	else:
		_prepare_materials()
		locomotive_paint = StandardMaterial3D.new()
		locomotive_paint.albedo_color = _spec.accent
		for index in 4:
			_build_emu_car(index)
		locomotive = cars[0]
		coach = cars[1]
	tail_car = cars.back()
	for index in cars.size() - 1:
		if train_id == TrainId.ALDER_27:
			_part(0, DARK, Vector3.ZERO, Vector3.ONE)
		else:
			var profiles: Array[Vector4] = []
			for rib in 15:
				profiles.append(Vector4(-0.5 + rib / 14.0, 1.06 if rib % 2 == 0 else 0.95, -1.03, 1.03))
			_hull(profiles, Color("30353c"))
		var coupler := _finish(self, "ArticulatedCoupler" if train_id == TrainId.ALDER_27 else "ArticulatedGangway%d" % index, _material)
		_couplers.append(coupler)
	_diesel = _audio("TractionPrimary", DIESEL_SURFACE if train_id == TrainId.ALDER_27 else EMU_SURFACE, -80.0)
	_metro_motor = _audio("TractionMetro", METRO_TRACTION, -80.0)
	_joints = _audio("SurfaceRolling", SURFACE_ROLL, -80.0)
	_brake = _audio("RailBrakeFriction", BRAKE_LOOP, -80.0)
	_brake_release = _audio("AirBrakeRelease", BRAKE_RELEASE, -12.0)
	_door = _audio("ServiceDoorAudio", DOOR_METRO_CHIME if train_id == TrainId.METRO_EMU3000 else DOOR_SURFACE, -11.0)
	_horn = _audio("TrainHorn", HORN_DIESEL if train_id == TrainId.ALDER_27 else HORN_EMU, -8.5)
	_points = _audio("PointsClack", POINTS_CLACK, -10.5)
	_brake_release.max_polyphony = 2
	_door.max_polyphony = 2
	_horn.max_polyphony = 2
	_points.max_polyphony = 2
	_diesel.play()
	_metro_motor.play()
	_joints.play()
	_brake.play()


func build_locomotive() -> void:
	assert(locomotive == null)
	_prepare_materials()
	locomotive = Node3D.new()
	locomotive.name = "AlderValeDiesel27"
	add_child(locomotive)
	locomotive_paint = StandardMaterial3D.new()
	locomotive_paint.albedo_color = PETROL
	locomotive_paint.roughness = 0.65
	_build_locomotive()
	_add_bogie(-3.5)
	_add_bogie(3.5)


func _prepare_materials() -> void:
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.65
	_glass_material = StandardMaterial3D.new()
	_glass_material.vertex_color_use_as_albedo = true
	_glass_material.vertex_color_is_srgb = true
	_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_material.roughness = 0.18
	_glass_material.metallic = 0.2
	_glow_material = StandardMaterial3D.new()
	_glow_material.albedo_color = Color("fff3c4")
	_glow_material.emission_enabled = true
	_glow_material.emission = Color("ffe6a0")
	_glow_material.emission_energy_multiplier = 0.55
	if metro_livery:
		_window_glow = StandardMaterial3D.new()
		_window_glow.albedo_color = Color("9b704e")
		_window_glow.emission_enabled = true
		_window_glow.emission = Color("ffd8a1")
		_window_glow.emission_energy_multiplier = 0.32


func _add_bogie(z: float) -> void:
	var bogie := Node3D.new()
	bogie.name = "Bogie%d" % bogies.size()
	bogie.position.z = z
	add_child(bogie)
	bogies.append(bogie)
	_bogie_offsets.append(z)
	_build_bogie(bogie)


func set_wheel_angle(angle: float) -> void:
	for wheel: Node3D in _wheels:
		wheel.rotation.x = angle


func reset_pose(network) -> void:
	_posed = false
	_wheel_angle = 0.0
	update_pose(network)


func update_pose(network, speed_mps := 0.0) -> void:
	for index in cars.size():
		var offset := COACH_OFFSET * index
		var span := 3.5 if train_id == TrainId.ALDER_27 and index == 0 else 3.45
		var front: Transform3D = network.pose_at(offset + span)
		var rear: Transform3D = network.pose_at(offset - span)
		var centre: Transform3D = network.pose_at(offset)
		cars[index].global_transform = Transform3D(Basis.looking_at(front.origin - rear.origin, Vector3.UP), centre.origin)
		if train_id != TrainId.ALDER_27:
			var roll := 0.0
			if _spec.tilting and speed_mps != 0.0:
				var front_direction := -front.basis.z
				var rear_direction := -rear.basis.z
				var curvature := atan2(rear_direction.cross(front_direction).y, rear_direction.dot(front_direction))
				roll = clampf(curvature * 3.0 * clampf(absf(speed_mps) / 28.0, 0.0, 1.0), -deg_to_rad(5.5), deg_to_rad(5.5))
			_body_pivots[index].rotation.z = 0.0 if speed_mps == 0.0 else lerpf(_body_pivots[index].rotation.z, roll, 0.18)
	for index in bogies.size():
		bogies[index].global_transform = network.pose_at(_bogie_offsets[index])
	var current_position := locomotive.global_position
	if _posed:
		var displacement := current_position - _last_position
		_wheel_angle = fposmod(_wheel_angle - displacement.dot(-locomotive.global_basis.z) / WHEEL_RADIUS, TAU)
	_last_position = current_position
	_posed = true
	set_wheel_angle(_wheel_angle)
	for index in _couplers.size():
		var height := 0.81 if train_id == TrainId.ALDER_27 else 2.16
		var end := 5.68 if train_id == TrainId.ALDER_27 else 5.4
		var from := cars[index].global_transform * Vector3(0, height, end)
		var to := cars[index + 1].global_transform * Vector3(0, height, -end)
		var connection := to - from
		var cross_section := 0.16 if train_id == TrainId.ALDER_27 else 1.0
		_couplers[index].global_transform = Transform3D(Basis.looking_at(connection, Vector3.UP) * Basis.from_scale(Vector3(cross_section, cross_section, connection.length())), (from + to) * 0.5)


func update_audio(speed_mps: float, running: bool, enclosure := 0.0, consist_coverage := 0.0, braking := false, cab_view := false, delta := -1.0) -> void:
	var speed := absf(speed_mps)
	var step := delta if delta >= 0.0 else get_process_delta_time()
	var amount := 1.0 - exp(-9.0 * step)
	var underground := clampf(maxf(enclosure, consist_coverage * 0.7), 0.0, 1.0)
	var cab_trim := -2.0 if cab_view else 0.0
	if train_id == TrainId.ALDER_27:
		var diesel_target := -19.0 + minf(speed * 0.36, 7.5) + underground * 1.5 + cab_trim
		_diesel.volume_db = lerpf(_diesel.volume_db, diesel_target if running else -80.0, amount)
		_diesel.pitch_scale = 0.84 + minf(speed / 62.0, 0.54)
		_metro_motor.volume_db = lerpf(_metro_motor.volume_db, -80.0, amount)
	elif train_id == TrainId.METRO_EMU3000:
		var surface_glide := -33.0 + minf(speed * 0.55, 11.0) + cab_trim
		_diesel.volume_db = lerpf(_diesel.volume_db, (surface_glide - underground * 7.0) if running and speed > 0.15 else -80.0, amount)
		_diesel.pitch_scale = 0.72 + minf(speed * 0.055, 1.15)
		var metro_target := -26.0 + minf(speed * 0.72, 12.5) + underground * 2.5 + cab_trim
		_metro_motor.volume_db = lerpf(_metro_motor.volume_db, metro_target if running and speed > 0.08 else -80.0, amount)
		_metro_motor.pitch_scale = 0.62 + minf(speed * 0.078, 1.55)
	else:
		var class_pitch := 1.08 if train_id == TrainId.PUYUMA else (0.96 if train_id == TrainId.TAROKO else 1.0)
		var surface_emu := -28.0 + minf(speed * 0.42, 13.0) - underground * 4.5 + cab_trim
		_diesel.volume_db = lerpf(_diesel.volume_db, surface_emu if running and speed > 0.08 else -80.0, amount)
		_diesel.pitch_scale = (0.68 + minf(speed * 0.036, 1.38)) * class_pitch
		var tunnel_emu := -32.0 + minf(speed * 0.46, 11.5) + cab_trim
		var metro_linear := db_to_linear(tunnel_emu) * sqrt(underground) if running and speed > 0.15 else 0.0
		_metro_motor.volume_db = lerpf(_metro_motor.volume_db, linear_to_db(metro_linear) if metro_linear > 0.0001 else -80.0, amount)
		_metro_motor.pitch_scale = (0.65 + minf(speed * 0.042, 1.5)) * class_pitch
	var surface_roll_gain := -22.5 + minf(speed * 0.48, 11.5) - underground * 9.5 + cab_trim
	_joints.volume_db = lerpf(_joints.volume_db, surface_roll_gain if running and speed > 0.12 else -80.0, amount)
	_joints.pitch_scale = clampf(0.54 + speed / 22.0, 0.54, 1.95)
	var brake_active := running and braking and speed > 0.35
	var brake_curve := clampf(speed / 12.0, 0.25, 1.0)
	var brake_gain := -21.0 + brake_curve * 8.5 + underground * 2.0 + cab_trim
	_brake.volume_db = lerpf(_brake.volume_db, brake_gain if brake_active else -80.0, amount)
	_brake.pitch_scale = clampf(0.76 + speed / 34.0, 0.76, 1.32)
	if running:
		_brake_release_cooldown = maxf(0.0, _brake_release_cooldown - step)
		if braking and speed > 0.15:
			_braking_peak_speed = maxf(_braking_peak_speed, speed)
			_was_braking = true
		elif _was_braking:
			var reached_stop := speed <= 0.15 and _braking_peak_speed >= 1.5
			var released_firm := not braking and _braking_peak_speed - speed >= 2.2
			if (reached_stop or released_firm) and _brake_release_cooldown <= 0.0:
				_brake_release.volume_db = lerpf(-16.0, -9.5, clampf(_braking_peak_speed / 22.0, 0.0, 1.0)) + cab_trim
				_brake_release.pitch_scale = 0.94 if train_id == TrainId.ALDER_27 else 1.04
				_brake_release.play()
				_brake_release_cooldown = 0.9
			_was_braking = false
			_braking_peak_speed = 0.0
	else:
		_was_braking = false
		_braking_peak_speed = 0.0
	for player: AudioStreamPlayer in [_diesel, _metro_motor, _joints, _brake, _brake_release, _door, _horn, _points]:
		if player.stream_paused != not running:
			player.stream_paused = not running
	if not running:
		_horn.stop()
		_points.stop()


func ring_horn() -> void:
	match train_id:
		TrainId.ALDER_27: _horn.pitch_scale = 1.0
		TrainId.PUYUMA: _horn.pitch_scale = 1.06
		TrainId.TAROKO: _horn.pitch_scale = 0.95
		TrainId.EMU3000: _horn.pitch_scale = 1.0
		TrainId.METRO_EMU3000: _horn.pitch_scale = 1.12
	_horn.play()


func clack_points() -> void:
	_points.play()


func play_door_sound(underground: bool, opening := true) -> void:
	if _door == null:
		return
	var use_metro := underground or train_id == TrainId.METRO_EMU3000
	_door.stream = DOOR_METRO_CHIME if use_metro else DOOR_SURFACE
	_door.pitch_scale = (1.0 if opening else 0.94) if use_metro else (1.0 if opening else 0.92)
	_door.volume_db = -10.0 if use_metro else -11.5
	_door.play()


func _build_locomotive() -> void:
	_hull([
		Vector4(-5.75, 0.84, 0.99, 1.65), Vector4(-5.35, 1.18, 0.99, 1.97),
		Vector4(-4.68, 1.31, 0.99, 2.12), Vector4(4.85, 1.31, 0.99, 2.12),
		Vector4(5.67, 1.17, 0.99, 1.97)
	], Color.WHITE)
	_hull([Vector4(-1.76, 1.23, 2.1, 3.28), Vector4(4.83, 1.23, 2.1, 3.28), Vector4(5.44, 1.07, 2.1, 3.04)], Color.WHITE)
	_finish(locomotive, "DieselPaint", locomotive_paint)
	_part(0, INK, Vector3(0, 0.96, 0), Vector3(2.22, 0.22, 10.85))
	_part(0, DARK, Vector3(0, 0.73, 0.1), Vector3(1.55, 0.36, 6.2))
	_hull([Vector4(-4.63, 1.33, 3.23, 3.55), Vector4(-4.38, 1.38, 3.23, 3.67), Vector4(-1.72, 1.38, 3.23, 3.67)], IVORY)
	_part(0, IVORY, Vector3(0, 2.19, -3.2), Vector3(2.62, 0.27, 2.99))
	for side: float in [-1.0, 1.0]:
		_part(0, CORAL, Vector3(side * 1.316, 1.72, 0.14), Vector3(0.022, 0.15, 9.95))
		_part(0, GOLD, Vector3(side * 1.33, 1.83, 0.14), Vector3(0.024, 0.036, 9.95))
		_part(0, GOLD, Vector3(side * 1.33, 1.6, 0.14), Vector3(0.024, 0.035, 9.95))
		for z: float in [-4.56, -1.82]:
			_part(0, IVORY, Vector3(side * 1.22, 2.79, z), Vector3(0.14, 1.02, 0.15))
		_part(0, IVORY, Vector3(side * 1.24, 3.23, -3.2), Vector3(0.12, 0.11, 2.7))
		_part(0, IVORY, Vector3(side * 1.245, 2.76, -2.32), Vector3(0.12, 0.93, 0.09))
		_part(0, STEEL, Vector3(side * 1.34, 2.16, -2.08), Vector3(0.06, 0.055, 0.23))
		_part(0, INK, Vector3(side * 1.244, 2.68, 2.9), Vector3(0.035, 0.84, 2.65))
		for slat in 13:
			_part(0, STEEL, Vector3(side * 1.268, 2.33 + slat * 0.055, 2.9), Vector3(0.022, 0.018, 2.53))
		for z: float in [-1.2, -0.38, 0.44]:
			_part(0, DARK, Vector3(side * 1.246, 2.68, z), Vector3(0.037, 0.45, 0.42))
			for slat in 4:
				_part(0, STEEL, Vector3(side * 1.27, 2.51 + slat * 0.1, z), Vector3(0.025, 0.023, 0.35))
		_part(0, STEEL, Vector3(side * 1.38, 1.04, -2.44), Vector3(0.36, 0.09, 1.05))
		_part(0, DARK, Vector3(side * 1.38, 0.75, -2.44), Vector3(0.36, 0.09, 1.05))
		_part(0, GOLD, Vector3(side * 1.332, 1.39, -0.75), Vector3(0.018, 0.025, 1.38))
		_part(0, GOLD, Vector3(side * 1.332, 1.33, -0.75), Vector3(0.018, 0.025, 1.03))
		_part(0, GOLD, Vector3(side * 1.332, 1.27, -0.75), Vector3(0.018, 0.025, 0.66))
		_part(1, STEEL, Vector3(side * 0.75, 1.46, -5.65), Vector3(0.39, 0.15, 0.39), Basis(Vector3.RIGHT, PI * 0.5))
		_part(0, INK, Vector3(side * 0.79, 2.75, -2.06), Vector3(0.54, 0.85, 0.26))
		_part(0, CORAL, Vector3(side * 0.79, 2.25, -2.15), Vector3(0.56, 0.12, 0.55))
	_part(0, IVORY, Vector3(0, 2.76, -4.56), Vector3(0.085, 1.0, 0.09))
	_part(0, INK, Vector3(0, 2.285, -4.39), Vector3(2.18, 0.16, 0.58))
	_part(0, DARK, Vector3(-0.62, 2.4, -4.17), Vector3(0.76, 0.13, 0.4), Basis(Vector3.RIGHT, -0.12))
	for x: float in [-0.82, -0.48]:
		_part(1, STEEL, Vector3(x, 2.46, -4.07), Vector3(0.21, 0.025, 0.21), Basis(Vector3.RIGHT, PI * 0.5))
		_part(1, IVORY, Vector3(x, 2.46, -4.051), Vector3(0.16, 0.03, 0.16), Basis(Vector3.RIGHT, PI * 0.5))
		_part(0, CORAL, Vector3(x, 2.48, -4.028), Vector3(0.015, 0.065, 0.012), Basis(Vector3.FORWARD, -0.6))
	_part(1, INK, Vector3(0.2, 2.47, -4.2), Vector3(0.08, 0.3, 0.08), Basis(Vector3.RIGHT, 0.45))
	_part(1, CORAL, Vector3(0.2, 2.61, -4.26), Vector3(0.13, 0.09, 0.13))
	_part(0, DARK, Vector3(0, 0.62, -5.67), Vector3(2.27, 0.45, 0.36), Basis(Vector3.RIGHT, -0.16))
	_part(0, CORAL, Vector3(0, 0.93, -5.81), Vector3(1.95, 0.12, 0.16))
	_part(0, DARK, Vector3(0, 0.93, 5.68), Vector3(2.22, 0.18, 0.19))
	_part(0, INK, Vector3(0, 1.32, 5.65), Vector3(0.73, 0.58, 0.08))
	for x: float in [-0.62, 0.62]:
		_part(1, DARK, Vector3(x, 3.45, 1.2), Vector3(0.53, 0.1, 0.53))
	_part(1, INK, Vector3(0.36, 3.51, 3.55), Vector3(0.25, 0.46, 0.25))
	for x: float in [-0.35, 0.35]:
		_part(1, GOLD, Vector3(x, 3.72, -2.5), Vector3(0.19, 0.6, 0.19), Basis(Vector3.RIGHT, PI * 0.5))
	_finish(locomotive, "DieselBody", _material)
	for side: float in [-1.0, 1.0]:
		_part(0, GLASS, Vector3(side * 1.235, 2.77, -3.18), Vector3(0.018, 0.82, 2.52))
	_part(0, GLASS, Vector3(0, 2.78, -4.555), Vector3(2.3, 0.84, 0.018))
	_finish(locomotive, "CabGlass", _glass_material)
	for side: float in [-1.0, 1.0]:
		_part(1, IVORY, Vector3(side * 0.75, 1.46, -5.743), Vector3(0.29, 0.025, 0.29), Basis(Vector3.RIGHT, PI * 0.5))
	_finish(locomotive, "Headlamps", _glow_material)
	for side: float in [-1.0, 1.0]:
		_letter(locomotive, "27", Vector3(side * 1.334, 1.35, -0.75), side * PI * 0.5, 0.0065, IVORY)
		_letter(locomotive, "ALDER VALE", Vector3(side * 1.277, 2.67, 0.43), side * PI * 0.5, 0.00275, IVORY)
	_letter(locomotive, "27", Vector3(0, 1.77, -5.606), PI, 0.0034, IVORY)


func set_doors_open(opened: bool) -> void:
	for door in _service_doors:
		door.position.z = float(door.get_meta("closed_z")) + (0.88 if opened else 0.0)


func _build_coach() -> void:
	_part(0, DARK, Vector3(0, 0.93, 0), Vector3(2.25, 0.28, 10.9))
	_part(0, INK, Vector3(0, 0.73, 0), Vector3(1.42, 0.36, 6.05))
	_hull([Vector4(-5.67, 1.17, 1.08, 2.3), Vector4(-5.18, 1.31, 1.08, 2.3), Vector4(4.75, 1.31, 1.08, 2.3), Vector4(5.5, 1.10, 1.08, 2.3)], IVORY)
	_hull([Vector4(-5.67, 1.18, 3.13, 3.39), Vector4(-5.1, 1.36, 3.13, 3.58), Vector4(4.75, 1.36, 3.13, 3.58), Vector4(5.5, 1.1, 3.13, 3.39)], PETROL)
	for side: float in [-1.0, 1.0]:
		var trim_start := -4.62 if side > 0.0 else -5.0
		var trim_length := 4.7 - trim_start
		var trim_center := (4.7 + trim_start) * 0.5
		_part(0, PETROL, Vector3(side * 1.316, 1.49, trim_center), Vector3(0.024, 0.42, trim_length))
		_part(0, CORAL, Vector3(side * 1.331, 1.75, trim_center), Vector3(0.024, 0.13, trim_length))
		_part(0, GOLD, Vector3(side * 1.34, 1.85, trim_center), Vector3(0.024, 0.035, trim_length))
		_part(0, IVORY, Vector3(side * 1.27, 3.13, -0.15), Vector3(0.1, 0.1, 10.0))
		for index in 8:
			var z := -4.7 + index * 1.33
			if side > 0.0 and index == 0:
				z = -4.57
			_part(0, IVORY, Vector3(side * 1.27, 2.71, z), Vector3(0.095, 0.91, 0.11))
		for index in 7:
			var z := -4.04 + index * 1.33
			_part(0, PETROL, Vector3(side * 0.67, 1.84, z + 0.46), Vector3(0.68, 0.16, 0.6))
			_part(0, CORAL, Vector3(side * 0.67, 2.13, z + 0.69), Vector3(0.68, 0.54, 0.13))
			_part(1, GOLD, Vector3(side * 0.97, 2.02, z + 0.39), Vector3(0.035, 0.3, 0.035))
		for end_z: float in [-5.24, 5.1]:
			var z := -5.52 if side > 0.0 and end_z < 0.0 else end_z
			_part(0, IVORY, Vector3(side * 1.16, 2.72, z), Vector3(0.15, 0.9, 0.15))
		_part(0, STEEL, Vector3(side * 1.38, 0.99, -5.03), Vector3(0.35, 0.09, 0.7))
	_part(0, IVORY, Vector3(0, 2.7, -5.48), Vector3(0.14, 0.89, 0.12))
	_part(0, IVORY, Vector3(0, 2.7, 5.47), Vector3(0.14, 0.89, 0.12))
	_part(0, PETROL, Vector3(0, 2.22, 5.51), Vector3(2.14, 0.1, 0.08))
	_part(0, INK, Vector3(0, 1.28, -5.66), Vector3(0.74, 0.57, 0.07))
	_part(0, GOLD, Vector3(0, 1.4, 5.55), Vector3(0.58, 0.13, 0.03))
	for side: float in [-1.0, 1.0]:
		_part(0, CORAL, Vector3(side * 0.91, 1.93, 5.48), Vector3(0.13, 0.16, 0.09))
	_finish(coach, "CoachBody", _material)
	for side: float in [-1.0, 1.0]:
		var glass_start := -4.62 if side > 0.0 else -5.055
		_part(0, GLASS, Vector3(side * 1.274, 2.72, (4.775 + glass_start) * 0.5), Vector3(0.015, 0.79, 4.775 - glass_start))
	_part(0, GLASS, Vector3(0, 2.72, 5.475), Vector3(2.13, 0.79, 0.015))
	_part(0, GLASS, Vector3(0, 2.72, -5.48), Vector3(2.13, 0.79, 0.015))
	_finish(coach, "PanoramicGlazing", _glass_material)
	door_sill = Marker3D.new()
	door_sill.name = "DoorSill"
	door_sill.position = SERVICE_DOOR_SILL
	coach.add_child(door_sill)
	_part(0, INK, SERVICE_DOOR_SILL + Vector3(-0.025, 0.975, 0), Vector3(0.035, 1.95, 0.82))
	_part(0, GOLD, SERVICE_DOOR_SILL + Vector3(0.025, 1.98, 0), Vector3(0.06, 0.06, 0.94))
	_finish(coach, "ServiceDoorOpening", _material)
	_service_door = Node3D.new()
	_service_door.name = "ServiceDoorPanel"
	_service_door.position = SERVICE_DOOR_SILL
	coach.add_child(_service_door)
	_service_door.set_meta("closed_z", SERVICE_DOOR_SILL.z)
	_service_doors.append(_service_door)
	_part(0, PETROL, Vector3(0.04, 0.975, 0), Vector3(0.055, 1.95, 0.82))
	_part(0, IVORY, Vector3(0.071, 1.45, 0), Vector3(0.012, 0.79, 0.62))
	_part(0, GLASS.darkened(0.3), Vector3(0.08, 1.45, 0), Vector3(0.014, 0.67, 0.5))
	_part(0, CORAL, Vector3(0.075, 0.76, 0), Vector3(0.018, 0.13, 0.82))
	_part(0, GOLD, Vector3(0.08, 0.86, 0), Vector3(0.018, 0.035, 0.82))
	_part(0, STEEL, Vector3(0.10, 1.01, -0.28), Vector3(0.05, 0.18, 0.035))
	_finish(_service_door, "SlidingDoor", _material)
	for side: float in [-1.0, 1.0]:
		_letter(coach, "ALDER VALE RAILWAY", Vector3(side * 1.335, 1.49, 0), side * PI * 0.5, 0.0031, IVORY)
	_letter(coach, "OBSERVATION", Vector3(0, 1.94, 5.56), 0.0, 0.0028, PETROL)


func _build_emu_car(index: int) -> void:
	var car := Node3D.new()
	car.name = "%sCar%d" % [_spec.short_name.replace(" ", ""), index + 1]
	add_child(car)
	cars.append(car)
	var pivot := Node3D.new()
	pivot.name = "CarBodyPivot"
	car.add_child(pivot)
	_body_pivots.append(pivot)
	var shell := Node3D.new()
	shell.name = "DrivingCab" if index in [0, 3] else "PassengerBody"
	pivot.add_child(shell)
	if index == 3:
		shell.rotation.y = PI
	var white := Color("f5f4f0")
	var ribbon := Color("20272e")
	var stripe := Color("d1242a")
	var roof := Color("dfe2df")
	var skirt := Color("c4c8cb")
	if _body_train_id == TrainId.TAROKO:
		white = Color("eef2f5")
		ribbon = Color("242c34")
		stripe = Color("ee8618")
		roof = Color("46515c")
		skirt = Color("6b7783")
	elif _body_train_id == TrainId.EMU3000:
		white = Color("f6f7f8")
		ribbon = Color("161a20")
		stripe = Color("c9322c")
		roof = Color("181c22")
		skirt = Color("d8dde1")
	if metro_livery:
		white = Color("e4e9e9")
		ribbon = Color("263d41")
		stripe = _spec.accent
		roof = Color("6b8388")
	var cab := index == 0 or index == 3
	var stations := _emu_stations(cab)
	_sculpted_hull(stations, white, true, true)
	_part(0, Color("485158"), Vector3(0, 0.80, 0.15), Vector3(2.22, 0.28, 9.6))
	_part(0, Color("293036"), Vector3(0, 0.65, 0.2), Vector3(1.66, 0.34, 6.4))
	if cab:
		var skirt_tip := -5.82 if _body_train_id == TrainId.EMU3000 else -5.78
		var skirt_width := 0.48 if _body_train_id == TrainId.EMU3000 else 0.72
		_hull([
			Vector4(skirt_tip, skirt_width, 0.56, 0.99),
			Vector4(-5.32, 1.06, 0.56, 0.99),
			Vector4(-4.62, 1.14, 0.62, 0.99)
		], Color("272f36"))
		_part(0, Color("3c444c"), Vector3(0, 0.88, skirt_tip - 0.04), Vector3(0.56, 0.24, 0.12))
	var bay_start := -3.05 if cab else -4.18
	var bay_end := 3.72
	var body_start := -3.88 if cab else -5.28
	if cab and _body_train_id == TrainId.EMU3000:
		body_start = stations[4].z
	elif cab and _body_train_id == TrainId.TAROKO:
		body_start = -3.65
	var body_end := 5.28
	var body_len := body_end - body_start
	var body_mid := (body_start + body_end) * 0.5
	var bay_len := bay_end - bay_start
	var bay_mid := (bay_start + bay_end) * 0.5
	var is_tengyun_car := _body_train_id == TrainId.EMU3000 and index == 1 and not metro_livery
	var window_count := 4 if cab else 5
	var pane_span := bay_len / float(window_count)
	for side: float in [-1.0, 1.0]:
		_part(0, skirt, Vector3(side * 1.295, 1.13, body_mid), Vector3(0.028, 0.28, body_len))
		if _body_train_id == TrainId.PUYUMA:
			_part(0, stripe, Vector3(side * 1.314, 1.97, body_mid), Vector3(0.024, 0.26, body_len))
			_part(0, Color("961a1f"), Vector3(side * 1.318, 1.825, body_mid), Vector3(0.018, 0.035, body_len))
		elif _body_train_id == TrainId.TAROKO:
			_part(0, stripe, Vector3(side * 1.314, 1.98, body_mid), Vector3(0.024, 0.17, body_len))
			_part(0, Color("5c6a77"), Vector3(side * 1.312, 1.845, body_mid), Vector3(0.020, 0.085, body_len))
			_part(0, Color("5c6a77"), Vector3(side * 1.306, 1.29, body_mid), Vector3(0.020, 0.07, body_len))
		elif metro_livery:
			_part(0, stripe, Vector3(side * 1.30, 1.94, body_mid), Vector3(0.025, 0.33, body_len))
		else:
			_part(0, stripe, Vector3(side * 1.242, 3.24, body_mid), Vector3(0.032, 0.095, body_len))
			if is_tengyun_car:
				_part(0, ribbon, Vector3(side * 1.310, 2.52, body_mid), Vector3(0.020, 1.08, body_len))
				_part(0, Color("d8ab54"), Vector3(side * 1.320, 1.97, body_mid), Vector3(0.022, 0.065, body_len))
				_part(0, Color("d8ab54"), Vector3(side * 1.255, 3.16, body_mid), Vector3(0.024, 0.055, body_len))
			else:
				_part(0, Color("b9c1c8"), Vector3(side * 1.310, 1.96, body_mid), Vector3(0.016, 0.024, body_len))
		_part(0, ribbon, Vector3(side * 1.278, 2.63, bay_mid), Vector3(0.024, 0.84, bay_len))
		for w in window_count:
			var wz := bay_start + (w + 0.5) * pane_span
			_part(0, Color("121e28"), Vector3(side * 1.286, 2.63, wz), Vector3(0.018, 0.72, pane_span - 0.18))
			_part(0, Color("668599"), Vector3(side * 1.296, 2.91, wz), Vector3(0.010, 0.06, pane_span - 0.22))
			_part(0, Color("3c505e"), Vector3(side * 1.294, 2.34, wz), Vector3(0.010, 0.04, pane_span - 0.22))
			if w < window_count - 1:
				var pillar_z := bay_start + (w + 1) * pane_span
				_part(0, ribbon if _body_train_id == TrainId.EMU3000 else white, Vector3(side * 1.295, 2.63, pillar_z), Vector3(0.020, 0.85, 0.11))
		if cab:
			if _body_train_id == TrainId.EMU3000:
				_part(0, Color("121d26"), Vector3(side * 1.250, 2.63, -3.55), Vector3(0.024, 0.74, 0.78))
				_part(0, Color("668599"), Vector3(side * 1.260, 2.91, -3.55), Vector3(0.012, 0.055, 0.70))
			elif _body_train_id == TrainId.PUYUMA:
				_part(0, Color("121d26"), Vector3(side * 1.252, 2.62, -3.60), Vector3(0.024, 0.68, 0.72))
				_part(0, Color("668599"), Vector3(side * 1.262, 2.88, -3.60), Vector3(0.012, 0.05, 0.64))
			else:
				_part(0, Color("121d26"), Vector3(side * 1.246, 2.62, -3.65), Vector3(0.024, 0.68, 0.72))
				_part(0, Color("668599"), Vector3(side * 1.256, 2.88, -3.65), Vector3(0.012, 0.05, 0.64))
	var roof_start := -3.55 if cab else -5.22
	if cab and _body_train_id == TrainId.EMU3000:
		roof_start = body_start
	_hull([
		Vector4(roof_start, 1.04, 3.46, 3.63),
		Vector4(roof_start + 0.35, 1.10, 3.46, 3.69),
		Vector4(4.95, 1.10, 3.46, 3.69),
		Vector4(5.26, 1.00, 3.46, 3.60)
	], roof)
	_finish(shell, "%sBody" % _spec.short_name, _material)
	if metro_livery:
		for side: float in [-1.0, 1.0]:
			for window in window_count:
				var z := bay_start + (window + 0.5) * pane_span
				_part(0, Color.WHITE, Vector3(side * 1.304, 2.60, z), Vector3(0.014, 0.52, pane_span - 0.30))
		_finish(shell, "PassengerWindowLight", _window_glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if cab:
		_build_emu_nose(shell, index == 3, stations, ribbon, stripe)
	_roof_equipment(shell, index, roof)
	for side: float in [-1.0, 1.0]:
		var side_label: String
		var label_color: Color
		if _body_train_id == TrainId.PUYUMA:
			side_label = "PYM" if cab else "PUYUMA"
			label_color = stripe
		elif _body_train_id == TrainId.TAROKO:
			side_label = "TRK 1000" if cab else "TAROKO"
			label_color = Color("3a4550")
		else:
			side_label = "METRO" if metro_livery else ("TENGYUN" if is_tengyun_car else "EMU3000")
			label_color = Color("d8ab54") if is_tengyun_car else ribbon
		_letter(shell, side_label, Vector3(side * 1.326, 1.56, 0.25), side * PI * 0.5, 0.0029, label_color)
		_letter(shell, str(index + 1), Vector3(side * 1.326, 3.12, 4.15), side * PI * 0.5, 0.0024, Color("f6f7f8") if is_tengyun_car else ribbon)
	var door_positions: Array = [4.55] if index == 0 else ([-4.55] if index == 3 else [SERVICE_DOOR_SILL.z, 4.65])
	for z in door_positions:
		var door := _build_emu_door(pivot, z, white, stripe, ribbon, is_tengyun_car)
		if index == 1 and is_equal_approx(z, SERVICE_DOOR_SILL.z):
			_service_door = door
	if index == 1:
		door_sill = Marker3D.new()
		door_sill.name = "DoorSill"
		door_sill.position = SERVICE_DOOR_SILL
		car.add_child(door_sill)
	for span: float in [-3.45, 3.45]:
		_add_bogie(COACH_OFFSET * index + span)


func _emu_stations(cab: bool) -> Array[Dictionary]:
	var stations: Array[Dictionary] = []
	if cab:
		match _body_train_id:
			TrainId.PUYUMA:
				stations.assign([
					{"z": -5.82, "bow": 0.28, "w": 0.66, "yb": 1.04, "yw": 1.56, "ys": 1.74, "yc": 1.88, "yr": 1.94, "tt": 0.05},
					{"z": -5.48, "bow": 0.26, "w": 0.98, "yb": 0.99, "yw": 1.84, "ys": 2.04, "yc": 2.30, "yr": 2.42, "tt": 0.07},
					{"z": -4.68, "bow": 0.16, "w": 1.24, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 2.94, "yr": 3.16, "tt": 0.09},
					{"z": -3.88, "bow": 0.04, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08},
					{"z": -3.25, "bow": 0.00, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08}
				])
			TrainId.TAROKO:
				stations.assign([
					{"z": -5.66, "bow": 0.48, "w": 0.50, "yb": 1.16, "yw": 1.50, "ys": 1.64, "yc": 1.74, "yr": 1.80, "tt": 0.05},
					{"z": -5.36, "bow": 0.42, "w": 0.86, "yb": 1.02, "yw": 1.76, "ys": 1.98, "yc": 2.22, "yr": 2.34, "tt": 0.08},
					{"z": -4.82, "bow": 0.30, "w": 1.14, "yb": 0.98, "yw": 1.94, "ys": 2.18, "yc": 2.82, "yr": 3.04, "tt": 0.10},
					{"z": -4.12, "bow": 0.14, "w": 1.28, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.18, "yr": 3.46, "tt": 0.09},
					{"z": -3.45, "bow": 0.00, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08}
				])
			TrainId.EMU3000:
				stations.assign([
					{"z": -5.78, "bow": 0.26, "w": 0.53, "yb": 1.07, "yw": 1.48, "ys": 1.57, "yc": 1.70, "yr": 1.79, "tt": 0.05},
					{"z": -5.44, "bow": 0.27, "w": 0.92, "yb": 1.01, "yw": 1.69, "ys": 1.86, "yc": 2.14, "yr": 2.33, "tt": 0.07},
					{"z": -4.86, "bow": 0.20, "w": 1.17, "yb": 0.98, "yw": 1.88, "ys": 2.07, "yc": 2.77, "yr": 2.99, "tt": 0.08},
					{"z": -4.22, "bow": 0.10, "w": 1.29, "yb": 0.98, "yw": 1.97, "ys": 2.19, "yc": 3.18, "yr": 3.45, "tt": 0.08},
					{"z": -3.58, "bow": 0.00, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08}
				])
	else:
		stations.assign([
			{"z": -5.42, "bow": 0.00, "w": 1.22, "yb": 1.00, "yw": 1.98, "ys": 2.20, "yc": 3.20, "yr": 3.44, "tt": 0.08},
			{"z": -5.18, "bow": 0.00, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08}
		])
	stations.append({"z": 5.18, "bow": 0.00, "w": 1.31, "yb": 0.98, "yw": 1.98, "ys": 2.20, "yc": 3.24, "yr": 3.52, "tt": 0.08})
	stations.append({"z": 5.42, "bow": 0.00, "w": 1.22, "yb": 1.00, "yw": 1.98, "ys": 2.20, "yc": 3.20, "yr": 3.44, "tt": 0.08})
	return stations


func _station_ring(s: Dictionary, expand := 0.0) -> PackedVector3Array:
	var w: float = s.w + expand
	var wb: float = maxf(0.14, w - 0.10)
	var wt: float = maxf(0.14, w - s.tt)
	var wr: float = maxf(0.10, wt - 0.24)
	var z: float = s.z
	var bow: float = s.bow + expand * 0.65
	var yb: float = s.yb - expand * 0.3
	var yw: float = s.yw
	var ys: float = s.ys
	var yc: float = s.yc + expand * 0.4
	var yr: float = s.yr + expand
	var pts := [
		Vector2(-wb, yb), Vector2(-w, yb + 0.14), Vector2(-w, yw), Vector2(-wt, ys),
		Vector2(-wt, yc), Vector2(-wr, yr - 0.07), Vector2(0.0, yr),
		Vector2(wr, yr - 0.07), Vector2(wt, yc), Vector2(wt, ys),
		Vector2(w, yw), Vector2(w, yb + 0.14), Vector2(wb, yb)
	]
	var ring := PackedVector3Array()
	for pt: Vector2 in pts:
		var ratio := clampf(absf(pt.x) / maxf(w, 0.01), 0.0, 1.0)
		var pz := z - bow * (1.0 - ratio * ratio)
		ring.append(Vector3(pt.x, pt.y, pz))
	return ring


func _sculpted_hull(stations: Array[Dictionary], tint: Color, front_cap := true, back_cap := true, expand := 0.0, face_indices: Array = []) -> void:
	var rings: Array[PackedVector3Array] = []
	for s in stations:
		rings.append(_station_ring(s, expand))
	var n := rings[0].size()
	var faces: Array = face_indices if not face_indices.is_empty() else range(n)
	for i in range(1, rings.size()):
		for face: int in faces:
			var next := (face + 1) % n
			_quad(rings[i - 1][face], rings[i - 1][next], rings[i][next], rings[i][face], tint)
	if front_cap:
		var r0 := rings[0]
		var center := Vector3.ZERO
		for p in r0:
			center += p
		center /= float(n)
		center.z -= stations[0].bow * 0.25
		for f in n:
			_triangle(center, r0[(f + 1) % n], r0[f], tint)
	if back_cap:
		var rl := rings[rings.size() - 1]
		var center := Vector3.ZERO
		for p in rl:
			center += p
		center /= float(n)
		for f in n:
			_triangle(center, rl[f], rl[(f + 1) % n], tint)


func _loft_overlay_strip(s0: Dictionary, s1: Dictionary, u0: float, u1: float, face_indices: Array, expand: float, tint: Color) -> void:
	var r0 := _station_ring(s0, expand)
	var r1 := _station_ring(s1, expand)
	var n := r0.size()
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for i in n:
		a.append(r0[i].lerp(r1[i], u0))
		b.append(r0[i].lerp(r1[i], u1))
	for face: int in face_indices:
		var next := (face + 1) % n
		_quad(a[face], a[next], b[next], b[face], tint)


func _build_emu_nose(parent: Node3D, rear_cab: bool, stations: Array[Dictionary], ribbon: Color, stripe: Color) -> void:
	var glass_dark := Color("101b24")
	var glass_sheen := Color("4f6c7e")
	var led_color := Color("ff3b2f") if rear_cab else Color("fff8e3")
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = led_color
	lamp_material.emission_enabled = true
	lamp_material.emission = Color("ff2418") if rear_cab else Color("fff0c2")
	lamp_material.emission_energy_multiplier = 1.35 if rear_cab else 0.95
	match _body_train_id:
		TrainId.PUYUMA:
			_sculpted_hull([stations[1], stations[2], stations[3]], stripe, false, false, 0.015, [2, 3, 4, 5, 6, 7, 8, 9])
			_sculpted_hull([stations[0], stations[1]], stripe, false, false, 0.015, [3, 4, 5, 6, 7, 8])
			_loft_overlay_strip(stations[1], stations[2], 0.25, 1.0, [4, 5, 6, 7], 0.028, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.0, 0.42, [4, 5, 6, 7], 0.028, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.22, 0.34, [5, 6], 0.035, glass_sheen)
			_loft_overlay_strip(stations[1], stations[2], 0.16, 0.26, [4, 5, 6, 7], 0.032, Color("20272e"))
			_loft_overlay_strip(stations[2], stations[3], 0.42, 0.56, [4, 5, 6, 7], 0.032, stripe)
			_loft_overlay_strip(stations[2], stations[3], 0.0, 1.0, [2, 9], 0.022, stripe)
			for side: float in [-1.0, 1.0]:
				_part(0, Color("1a2026"), Vector3(side * 0.53, 1.66, -5.81), Vector3(0.42, 0.19, 0.14), Basis(Vector3.UP, side * -0.34) * Basis(Vector3.RIGHT, 0.26))
			_part(0, Color("1a2026"), Vector3(0, 3.22, -4.40), Vector3(0.36, 0.15, 0.12), Basis(Vector3.RIGHT, 0.54))
			_finish(parent, "CabMaskAndVisor", _material)
			_loft_overlay_strip(stations[1], stations[2], 0.32, 0.96, [4, 5, 6, 7], 0.036, Color(0.14, 0.24, 0.32, 0.32))
			_loft_overlay_strip(stations[2], stations[3], 0.02, 0.38, [4, 5, 6, 7], 0.036, Color(0.14, 0.24, 0.32, 0.32))
			_finish(parent, "CabWindscreen", _glass_material)
			for side: float in [-1.0, 1.0]:
				_part(0, Color.WHITE, Vector3(side * 0.54, 1.66, -5.87), Vector3(0.30, 0.09, 0.05), Basis(Vector3.UP, side * -0.34) * Basis(Vector3.RIGHT, 0.26))
			if not rear_cab:
				_part(0, Color.WHITE, Vector3(0, 3.24, -4.45), Vector3(0.24, 0.075, 0.05), Basis(Vector3.RIGHT, 0.54))
			_finish(parent, "TailLEDs" if rear_cab else "HeadLEDs", lamp_material)
			_letter(parent, "PYM 2000", Vector3(0, 1.36, -6.11), PI, 0.0017, ribbon)
		TrainId.TAROKO:
			_sculpted_hull([stations[0], stations[1], stations[2], stations[3], stations[4]], stripe, false, false, 0.016, [2, 9])
			_loft_overlay_strip(stations[1], stations[2], 0.28, 1.0, [4, 5, 6, 7], 0.026, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.0, 0.65, [4, 5, 6, 7], 0.026, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.35, 0.48, [5, 6], 0.033, glass_sheen)
			_loft_overlay_strip(stations[1], stations[2], 0.14, 0.28, [4, 5, 6, 7], 0.030, ribbon)
			_loft_overlay_strip(stations[0], stations[1], 0.30, 0.72, [4, 5, 6, 7], 0.024, ribbon)
			for side: float in [-1.0, 1.0]:
				_part(1, Color("1d252c"), Vector3(side * 0.49, 1.72, -5.78), Vector3(0.32, 0.12, 0.26), Basis(Vector3.UP, side * -0.38) * Basis(Vector3.RIGHT, PI * 0.5 + 0.22))
			_finish(parent, "CabMaskAndVisor", _material)
			_loft_overlay_strip(stations[1], stations[2], 0.34, 0.96, [4, 5, 6, 7], 0.034, Color(0.14, 0.24, 0.32, 0.32))
			_loft_overlay_strip(stations[2], stations[3], 0.02, 0.60, [4, 5, 6, 7], 0.034, Color(0.14, 0.24, 0.32, 0.32))
			_finish(parent, "CabWindscreen", _glass_material)
			for side: float in [-1.0, 1.0]:
				_part(1, Color.WHITE, Vector3(side * 0.51, 1.73, -5.83), Vector3(0.22, 0.05, 0.18), Basis(Vector3.UP, side * -0.38) * Basis(Vector3.RIGHT, PI * 0.5 + 0.22))
			if not rear_cab:
				_part(0, Color.WHITE, Vector3(0, 3.16, -4.55), Vector3(0.24, 0.075, 0.05), Basis(Vector3.RIGHT, 0.52))
			_finish(parent, "TailLEDs" if rear_cab else "HeadLEDs", lamp_material)
			_letter(parent, "TRK 1000", Vector3(0, 1.38, -6.15), PI, 0.0017, ribbon)
		TrainId.EMU3000:
			_sculpted_hull([stations[1], stations[2], stations[3]], ribbon, false, false, 0.018, [3, 4, 5, 6, 7, 8])
			_loft_overlay_strip(stations[3], stations[4], 0.0, 0.64, [4, 5, 6, 7], 0.018, ribbon)
			_loft_overlay_strip(stations[1], stations[2], 0.28, 1.0, [4, 5, 6, 7], 0.026, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.0, 0.72, [4, 5, 6, 7], 0.026, glass_dark)
			_loft_overlay_strip(stations[2], stations[3], 0.50, 0.63, [5, 6], 0.034, glass_sheen)
			_loft_overlay_strip(stations[2], stations[3], 0.62, 1.0, [4, 7], 0.024, stripe)
			_loft_overlay_strip(stations[3], stations[4], 0.0, 1.0, [4, 7], 0.024, stripe)
			var lamp_pitch := Basis(Vector3.RIGHT, 0.12)
			for side: float in [-1.0, 1.0]:
				var orientation := Basis(Vector3.UP, side * -0.58) * lamp_pitch
				_part(0, ribbon, Vector3(side * 0.55, 1.55, -5.825), Vector3(0.36, 0.205, 0.065), orientation)
			_finish(parent, "CabMaskAndVisor", _material)
			_loft_overlay_strip(stations[1], stations[2], 0.33, 0.96, [4, 5, 6, 7], 0.038, Color(0.12, 0.20, 0.28, 0.28))
			_loft_overlay_strip(stations[2], stations[3], 0.02, 0.68, [4, 5, 6, 7], 0.038, Color(0.12, 0.20, 0.28, 0.28))
			_finish(parent, "CabWindscreen", _glass_material)
			for side: float in [-1.0, 1.0]:
				var orientation := Basis(Vector3.UP, side * -0.58) * lamp_pitch
				_part(0, Color.WHITE, Vector3(side * 0.55, 1.51, -5.86), Vector3(0.25, 0.052, 0.026), orientation)
				_part(0, Color.WHITE, Vector3(side * 0.65, 1.56, -5.794), Vector3(0.052, 0.15, 0.026), orientation)
			if not rear_cab:
				_part(0, Color.WHITE, Vector3(0, 2.87, -5.23), Vector3(0.58, 0.055, 0.028), Basis(Vector3.RIGHT, 0.78))
			_finish(parent, "TailLEDs" if rear_cab else "HeadLEDs", lamp_material)
			_letter(parent, "EMU3000", Vector3(0, 1.32, -6.07), PI, 0.0017, ribbon)


func _build_emu_door(parent: Node3D, z: float, white: Color, stripe: Color, ribbon: Color, tengyun: bool) -> Node3D:
	_part(0, Color("222a32"), Vector3(1.318, 1.98, z), Vector3(0.034, 1.96, 0.86))
	_part(0, STEEL, Vector3(1.36, 0.99, z), Vector3(0.26, 0.07, 0.84))
	_part(0, ribbon if tengyun else white, Vector3(-1.315, 1.99, z), Vector3(0.032, 1.94, 0.82))
	_part(0, Color("142029"), Vector3(-1.334, 2.52, z), Vector3(0.016, 0.72, 0.46))
	_part(0, Color("d8ab54") if tengyun else stripe, Vector3(-1.336, 1.98, z), Vector3(0.020, 0.14 if _body_train_id == TrainId.PUYUMA else 0.08, 0.82))
	_finish(parent, "FlushDoorFrames", _material)
	var door := Node3D.new()
	door.name = "ServiceDoorPanel" if is_equal_approx(z, SERVICE_DOOR_SILL.z) else "PassengerDoorPanel"
	door.position = Vector3(1.38, SERVICE_DOOR_SILL.y, z)
	door.set_meta("closed_z", z)
	parent.add_child(door)
	_service_doors.append(door)
	var panel_color := ribbon if tengyun else white
	var band_color := Color("d8ab54") if tengyun else stripe
	_part(0, panel_color, Vector3(-0.045, 0.975, 0), Vector3(0.042, 1.94, 0.82))
	_part(0, Color("142029"), Vector3(-0.020, 1.53, 0), Vector3(0.014, 0.72, 0.46))
	if _body_train_id == TrainId.EMU3000 and not metro_livery:
		_part(0, band_color, Vector3(-0.018, 0.975, -0.38), Vector3(0.016, 1.92, 0.055))
		_part(0, band_color, Vector3(-0.018, 0.975, 0.38), Vector3(0.016, 1.92, 0.055))
	else:
		_part(0, band_color, Vector3(-0.018, 0.99, 0), Vector3(0.018, 0.24 if _body_train_id == TrainId.PUYUMA else 0.16, 0.82))
	_part(0, STEEL, Vector3(-0.012, 1.02, -0.29), Vector3(0.020, 0.15, 0.04))
	_finish(door, "SlidingDoor", _material)
	return door


func _roof_equipment(parent: Node3D, index: int, roof: Color) -> void:
	for z: float in [-2.35, 2.5]:
		_hull([Vector4(z - 0.92, 0.70, 3.61, 3.65), Vector4(z - 0.62, 0.82, 3.61, 3.96), Vector4(z + 0.62, 0.82, 3.61, 3.96), Vector4(z + 0.92, 0.70, 3.61, 3.65)], roof.lightened(0.12))
		for slat in 6:
			_part(0, Color("414d55"), Vector3(0, 3.97, z - 0.4 + slat * 0.16), Vector3(1.23, 0.025, 0.045))
	if index in [1, 2]:
		for x: float in [-0.55, 0.55]:
			_part(1, Color("b8b9af"), Vector3(x, 3.83, 0.0), Vector3(0.18, 0.3, 0.18))
		_part(0, Color("303940"), Vector3(0, 3.96, 0), Vector3(1.45, 0.10, 1.05))
		var arm_pairs: Array[PackedVector3Array] = []
		if _body_train_id == TrainId.TAROKO:
			arm_pairs.assign([
				PackedVector3Array([Vector3(0, 4.0, -0.65), Vector3(0, 4.55, 0), Vector3(0, 5.06, -0.65)]),
				PackedVector3Array([Vector3(0, 4.0, -0.65), Vector3(0, 4.55, -1.3), Vector3(0, 5.06, -0.65)])
			])
		elif metro_livery:
			arm_pairs.append(PackedVector3Array([Vector3(0, 4.0, -0.55), Vector3(0, 4.16, 0.42), Vector3(0, 4.36, -0.45)]))
		else:
			arm_pairs.append(PackedVector3Array([Vector3(0, 4.0, -0.55), Vector3(0, 4.5, 0.42), Vector3(0, 5.06, -0.45)]))
		for arm in arm_pairs:
			for joint in 2:
				var direction := arm[joint + 1] - arm[joint]
				_part(0, Color("313b43"), (arm[joint] + arm[joint + 1]) * 0.5, Vector3(0.095, 0.095, direction.length()), Basis(Quaternion(Vector3.BACK, direction.normalized())))
		var contact_height := 4.39 if metro_livery else 5.09
		_part(0, Color("20272b"), Vector3(0, contact_height, -0.65 if _body_train_id == TrainId.TAROKO else -0.45), Vector3(1.72, 0.065, 0.22))
	_finish(parent, "PantographAndHVAC" if index in [1, 2] else "RoofHVAC", _material)


func _build_bogie(bogie: Node3D) -> void:
	_part(0, DARK, Vector3(0, 0.57, 0), Vector3(1.57, 0.26, 2.12))
	for side: float in [-1.0, 1.0]:
		_part(0, INK, Vector3(side * 0.86, 0.58, 0), Vector3(0.12, 0.2, 2.08))
		for z: float in [-0.7, 0.7]:
			_part(0, STEEL, Vector3(side * 0.91, 0.46, z), Vector3(0.2, 0.22, 0.28))
		for z: float in [-0.4, 0, 0.4]:
			_part(1, DARK, Vector3(side * 0.84, 0.77, z), Vector3(0.2, 0.3, 0.2))
	_finish(bogie, "BogieFrame", _material)
	for z: float in [-0.7, 0.7]:
		var axle := Node3D.new()
		axle.name = "Wheelset"
		axle.position = Vector3(0, WHEEL_RADIUS, z)
		bogie.add_child(axle)
		_wheels.append(axle)
		_part(1, STEEL, Vector3.ZERO, Vector3(0.18, 1.62, 0.18), Basis(Vector3.FORWARD, PI * 0.5))
		for side: float in [-1.0, 1.0]:
			_part(1, STEEL, Vector3(side * 0.7175, 0, 0), Vector3(WHEEL_RADIUS * 2.0, 0.135, WHEEL_RADIUS * 2.0), Basis(Vector3.FORWARD, PI * 0.5))
			_part(1, INK, Vector3(side * 0.801, 0, 0), Vector3(0.62, 0.04, 0.62), Basis(Vector3.FORWARD, PI * 0.5))
			_part(0, STEEL, Vector3(side * 0.827, 0.12, 0), Vector3(0.02, 0.24, 0.08))
		_finish(axle, "SteelWheels", _material)


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	if not _source_meshes.has(kind):
		var primitive: PrimitiveMesh
		if kind == 0:
			primitive = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 16
			cylinder.rings = 0
			cylinder.height = 1.0
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			primitive = cylinder
		_source_meshes[kind] = primitive.get_mesh_arrays()
	var source: Array = _source_meshes[kind]
	var transform := Transform3D(orientation * Basis.from_scale(size), center)
	var normal_basis := transform.basis.inverse().transposed()
	var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var start := _vertices.size()
	for index in source_vertices.size():
		_vertices.append(transform * source_vertices[index])
		_normals.append((normal_basis * source_normals[index]).normalized())
		_colors.append(tint)
	var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for index in source_indices:
		_indices.append(start + index)


func _hull(profiles: Array[Vector4], tint: Color, end_caps := true) -> void:
	var rings: Array[PackedVector3Array] = []
	for p: Vector4 in profiles:
		var bevel := minf(0.18, (p.w - p.z) * 0.35)
		rings.append(PackedVector3Array([
			Vector3(-p.y + 0.1, p.z, p.x), Vector3(-p.y, p.z + 0.1, p.x),
			Vector3(-p.y, p.w - bevel, p.x), Vector3(-p.y + bevel, p.w, p.x),
			Vector3(p.y - bevel, p.w, p.x), Vector3(p.y, p.w - bevel, p.x),
			Vector3(p.y, p.z + 0.1, p.x), Vector3(p.y - 0.1, p.z, p.x)
		]))
	for index in range(1, rings.size()):
		for face in 8:
			var next := (face + 1) % 8
			_quad(rings[index - 1][face], rings[index - 1][next], rings[index][next], rings[index][face], tint)
	if not end_caps:
		return
	for index in [0, rings.size() - 1]:
		var ring := rings[index]
		for point in range(1, 7):
			if index == 0:
				_triangle(ring[0], ring[point + 1], ring[point], tint)
			else:
				_triangle(ring[0], ring[point], ring[point + 1], tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(a, b, c, tint)
	_triangle(a, c, d, tint)


func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var offset := _vertices.size()
	_vertices.append_array(PackedVector3Array([a, b, c]))
	_normals.append_array(PackedVector3Array([normal, normal, normal]))
	_colors.append_array(PackedColorArray([tint, tint, tint]))
	_indices.append_array(PackedInt32Array([offset, offset + 1, offset + 2]))


func _finish(parent: Node3D, title: String, material: Material) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh
	instance.material_override = material
	if material == _glass_material:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return instance


func _letter(parent: Node3D, text: String, center: Vector3, yaw: float, pixel_size: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = FONT
	label.font_size = 64
	label.pixel_size = pixel_size
	label.modulate = tint
	label.outline_size = 0
	label.position = center
	label.rotation.y = yaw
	parent.add_child(label)


func _audio(node_name: String, stream: AudioStream, gain: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = RAIL_BUS
	player.volume_db = gain
	add_child(player)
	return player


static func render_horn() -> AudioStreamWAV:
	return HORN_DIESEL


func _exit_tree() -> void:
	if _diesel == null:
		return
	for player: AudioStreamPlayer in [_diesel, _metro_motor, _joints, _brake, _brake_release, _door, _horn, _points]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

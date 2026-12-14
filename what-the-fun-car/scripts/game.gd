class_name RacingGame
extends Node3D

const Tailwind = preload("res://scripts/tailwind_race.gd")
const CircuitOpponent = preload("res://scripts/circuit_opponent.gd")
const PracticeYard = preload("res://scripts/practice_yard.gd")
const SignalPractice = preload("res://scripts/signal_practice.gd")
const FlagArena = preload("res://scripts/flag_arena.gd")
const DestinationTrial = preload("res://scripts/destination_trial.gd")
const RoadTrial = preload("res://scripts/road_trial.gd")
const LapTrace = preload("res://scripts/lap_trace.gd")
const DrivingLesson = preload("res://scripts/driving_lesson.gd")
const PostcardEditor := preload("res://scripts/postcard_editor.gd")
const POSTCARD_EDITOR := 20
const SEEDED_POSTCARD := 21
const Gates = preload("res://scripts/stamp_gates.gd")
const Duty = preload("res://scripts/dispatch_duty.gd")
const FleetDuty = preload("res://scripts/fleet_duty.gd")
const HaulDuty = preload("res://scripts/haul_duty.gd")
const CivicDuty = preload("res://scripts/civic_duty.gd")
const WorksDuty = preload("res://scripts/works_duty.gd")
const PortAlder = preload("res://scripts/port_alder.gd")
const PortLayout = preload("res://scripts/port_alder_layout.gd")
const REPAIR_SECONDS := 3.0
const REPAIR_NAVIGATION_DAMAGE := 0.30
const CRANE_RECOVERY_DAMAGE := 0.70
const MARKET_RADIO_RADIUS := 25.0
const MARKET_CAPTION_SECONDS := 8.0
const Backcountry = preload("res://scripts/backcountry_drive.gd")
const SunlitRoom = preload("res://scripts/sunlit_room.gd")
const MetroCity = preload("res://scripts/metro_city.gd")
const MetroCraneRecovery = preload("res://scripts/metro_crane_recovery.gd")
const MetroTowDuty = preload("res://scripts/metro_tow_duty.gd")
const MetroExcavatorDuty = preload("res://scripts/metro_excavator_duty.gd")
const MetroTankDuty = preload("res://scripts/metro_tank_duty.gd")
const MetroFireDuty = preload("res://scripts/metro_fire_duty.gd")
const MetroAmbulanceDuty = preload("res://scripts/metro_ambulance_duty.gd")
const MetroSweeperDuty = preload("res://scripts/metro_sweeper_duty.gd")
const MetroRefuseDuty = preload("res://scripts/metro_refuse_duty.gd")
const MetroBucketDuty = preload("res://scripts/metro_bucket_duty.gd")
const MetroForkliftDuty = preload("res://scripts/metro_forklift_duty.gd")
const MetroMobileCraneDuty = preload("res://scripts/metro_mobile_crane_duty.gd")
const MetroBoxTruckDuty = preload("res://scripts/metro_box_truck_duty.gd")
const MetroPatrolDuty = preload("res://scripts/metro_patrol_duty.gd")
const MetroCityRail = preload("res://scripts/metro_city_rail.gd")
const CoastalTrial := preload("res://scripts/coastal_trial.gd")
const RailCrossing := preload("res://scripts/rail_crossing.gd")
const Formula = preload("res://f1/session.gd")
const Railway = preload("res://scripts/alder_railway.gd")
const AlderRailDrive = preload("res://scripts/alder_rail_drive.gd")
const LocalRoom = preload("res://scripts/local_race_room.gd")
const LOCAL_RACE := 19
const Flight = preload("res://scripts/airplane_flight.gd")
const VrFlight = preload("res://scripts/vr_flight.gd")
const VrStereo = preload("res://scripts/vr_stereo.gd")
const VrHeadTracking = preload("res://scripts/vr_head_tracking.gd")
const VrBleHost = preload("res://scripts/vr_ble_host.gd")
const VrBleProtocol = preload("res://scripts/vr_ble_protocol.gd")
const VR_CENTER_SECONDS := 3.0
const BirdVisual = preload("res://assets/birds/bird_visual.gd")
const TOUR_SKY := preload("res://assets/tour_sky.gdshader")
const ALDER_AMBIENT_COLOR := Color("c9e4f4")
const ALDER_FOG_COLOR := Color("bfdcda")
const ALDER_SUN_ROTATION := Vector3(-39.0, -85.0, 0.0)
const ALDER_SUN_COLOR := Color("fff2d9")
const ALDER_SUN_ENERGY := 0.75
const WRECK_PULLBACK_SECONDS := 2.4
const COURSE_NAMES := ["Breakwater Bay", "Red Mesa"]
const COURSE_IDS := ["breakwater_bay_v1", "red_mesa_v1"]
const DESTINATION_SOUNDS: Array[StringName] = [&"port_alder", &"copper_basin", &"pine_pass", &"sunlit_room", &"metro_city", &""]
const VEHICLE_NAMES := [
	"Rally Pickup", "Comet GT", "Patrol Car", "Fire Engine", "Ambulance",
	"Box Truck", "Road Roller", "City Bus", "Parade Tank", "Alder Vale Locomotive", "Airplane",
	"Biplane", "Twin Turboprop", "Jet Airliner",
	"Passenger Van", "Family SUV", "City Hatch", "Family Sedan",
	"Flatbed Tow", "Mail Van", "Baggage Tug", "Refuse Truck",
	"Street Sweeper", "Snowplow", "Bucket Truck", "Mobile Crane",
	"Concrete Mixer", "Excavator", "Forklift", "Farm Tractor",
	"Broadcast Truck", "Offroad Pickup",
	"Metro Taxi", "Metro Bus",
]
const VEHICLE_IDS := [
	"rally_pickup_v1", "comet_gt_v1", "patrol_car", "fire_engine", "ambulance",
	"box_truck", "road_roller", "city_bus", "parade_tank", "alder_locomotive", "airfield_plane",
	"biplane", "twin_turboprop", "jet_airliner",
	"passenger_van", "family_suv", "city_hatch", "family_sedan",
	"flatbed_tow", "mail_van", "baggage_tug", "refuse_truck",
	"street_sweeper", "snowplow", "bucket_truck", "mobile_crane",
	"concrete_mixer", "excavator", "forklift", "farm_tractor",
	"broadcast_truck", "offroad_pickup",
	"metro_taxi", "metro_bus",
]
const EVENT_NAMES := ["Time Trial", "Stamp Run", "Dispatch Duty"]
const EVENT_IDS := ["time_trial_1lap_v1", "stamp_run_1lap_v1"]
const DISPATCH := 2
const ROAD_TRIAL := 3
const REVERSE_TRIAL := 4
const THREE_LAP := 5
const SIGNAL_PRACTICE := 13
const DRIFT_CHALLENGE := 12
const DRIFT_DURATION := 45.0
const DRIFT_RECORD := "breakwater_bay_v1/rally_pickup_v1/drift_45s_v1"
const RAIL_CROSSING := 14
const FOG_TRIAL := 15
const EXTRA_DUTY := 24
const METRO_DUTY := 25
const DUTY_SHIFT := 26
const SHIFT_CALL := ["dispatch_shift", "Dispatch Shift", "Stay on duty as new work orders come in."]
const METRO_JOBS := {
	"patrol_car": MetroPatrolDuty, "flatbed_tow": MetroTowDuty, "excavator": MetroExcavatorDuty,
	"parade_tank": MetroTankDuty, "fire_engine": MetroFireDuty, "ambulance": MetroAmbulanceDuty,
	"street_sweeper": MetroSweeperDuty, "refuse_truck": MetroRefuseDuty, "bucket_truck": MetroBucketDuty,
	"forklift": MetroForkliftDuty, "mobile_crane": MetroMobileCraneDuty, "box_truck": MetroBoxTruckDuty,
}
const EXTRA_CALLS := {
	"baggage_tug": ["apron_reverse_v1", "Apron Reverse", "Couple the empty cart. Pull straight over the line, then reverse into the bay and unhitch below 1 km/h."],
	"excavator": ["soil_relay_v1", "Drain & Deliver", "Dig the blockage, tip into the hopper and stow the bucket. Switch to the truck to deliver the soil."],
}
const CUP := 16
const HOT_SEAT := 17
const DRIVE_ACTIONS: Array[StringName] = [&"accelerate", &"accelerate_fast", &"accelerate_max", &"reverse", &"brake", &"steer_left", &"steer_right"]
const CUP_PROGRESS := "cup/bay_mesa_v1/progress"
const CUP_RECORD := "cup/bay_mesa_v1/%s"
const DRIVING_LESSON := 18
const LESSON_NAME := "First Driving Lesson"
static var CALLS := {
	"patrol_car": ["parade_escort_v1", "Parade Escort", "Lead the float through three junctions. Keep it close to avoid convoy delay."],
	"fire_engine": ["dock_fire_v1", "Dock Fire", "Park facing each wharf fire and start the pump. Water off target counts against you."],
	"ambulance": ["smooth_transfer_v1", "Smooth Transfer", "Pick up the patient and follow two guides to the clinic. Avoid hard braking and impacts."]
}
const PAINTS := [Color("f8bb39"), Color("25b5ac"), Color("e45035"), Color("fff0cd"), Color("4f6050")]
static var _fleet_jobs: Dictionary[String, GDScript] = {}
const PAINT_NAMES := ["GOLD", "LAGOON", "VERMILION", "IVORY", "OLIVE"]
const MISS_PENALTY := 5.0

enum GhostTarget { OFF, PREVIOUS, BEST }

var grip_tune := false
var ghost_target := GhostTarget.OFF
var best_trace: LapTrace
var _playback_lap: LapTrace
var _replay_subject: Node3D
var _replay_time := 0.0
var _replay_playing := false
var previous_lap: LapTrace
var _recording_lap: LapTrace
var _ghost_visual: Node3D
var items_enabled := false
var tailwind: Tailwind
var opponent_count := 0
var expert_opponents := false
var opponents: Array[CircuitOpponent] = []
var _field_elapsed := 0.0
var _field_hud_in := 0.0
var _remaining_opponents := 0

var track: RacingTrack
var coastal_trial: CoastalTrial
var coastal_fog := true
var rail_crossing: RailCrossing
var local_room: LocalRoom
var formula: Formula
var railway: Railway
var city_rail: MetroCityRail
var flight: Flight
var vr_flight: VrFlight
var vr_ble_host := VrBleHost.new()
var _vr_state := VrBleProtocol.HostState.new()
var _vr_stereo: VrStereo
var _vr_tracking: VrHeadTracking
var _vr_center_remaining := 0.0
var car: ArcadeCar
var camera: Camera3D
var controls := MotionControls.new()
var hud: DrivingHud
var audio: RaceAudio
var postcard := PostcardEditor.new()
var gates: Gates
var destination_trial: DestinationTrial
var _destination_trial_selected := false
var trial: RoadTrial
var lesson: DrivingLesson
var duty: Duty
var course_index := 0
var vehicle_index := 0
var event_index := 0
var free_drive := false
var distance_driven := 0.0
var _repair_remaining := 0.0
var _metro_crane: MetroCraneRecovery
var _metro_crane_delivered := false
var _market_radio_played := false
var _market_caption_remaining := 0.0
var running := false
var finished := false
var laps_required: int:
	get:
		return 3 if event_index == THREE_LAP else 1
var lap: int:
	get:
		return mini(completed_laps + 1, laps_required)
var lap_time := 0.0
var best_lap := 0.0
var completed_laps := 0
var score_time := 0.0
var drift_points := 0.0
var drift_seconds := 0.0
var stamps := 0
var splits: Array[float] = []
var _stamp_marks: Array[bool] = [false, false, false]
var camera_mode := 0
var siren_on := false
var siren_muted := false
var siren_volume := 0.75
var record_path := "user://circuit_record.cfg"

var _started := false
var _next_checkpoint := 0
var _next_stamp := 0
var _last_progress := 0.0
var _last_position := Vector3.ZERO
var _sector_start := 0.0
var _last_speed := 0.0
var _acceleration := 0.0
var _impact_offset := Vector3.ZERO
var _impact_strength := 0.0
var _camera_base := Vector3.ZERO
var _phase := 0.0
var _camera_initialized := false
var _wreck_elapsed := -1.0
var _wreck_entry_pose := Transform3D.IDENTITY
var _wreck_entry_fov := 0.0
var _wreck_normal := Vector3.ZERO
var _wreck_offset := Vector3.ZERO
var _paint_indices := [0, 1, 1, 0, 2, 3, 0, 1, 1, 1, 0, 2, 1, 3,
	3, 1, 0, 2, 0, 3, 0, 1, 1, 2, 3, 0, 2, 0, 0, 1, 3, 4, 0, 1]
var _preview_paint_pack: LocalPaintPack
var _active_paint_pack: LocalPaintPack
var _paint_pack_files: Dictionary[String, String]
var _race_course := 0
var _race_event := 0
var _shift_random := RandomNumberGenerator.new()
var _shift_wait := 0.0
var _shift_jobs_completed := 0
var _cup_first_seconds := 0.0
var _hot_seat_player_b := false
var _hot_seat_first_seconds := 0.0
var _hot_seat_echo_blocked: Array[StringName] = []
var _view_chosen := false
var _motion_scale := 1.0
var _fov_offset := 0.0
var _effect_intensity := 1.0
var _driving_preferences := DrivingPreferences.new()
var _record := ConfigFile.new()
var _paused_velocity := Vector3.ZERO
var _paused_angular_velocity := Vector3.ZERO
var _sky_material: ShaderMaterial
var _environment: Environment
var _tour_sky: Sky
var _sun: DirectionalLight3D


static func _static_init() -> void:
	for job: GDScript in [HaulDuty, CivicDuty, WorksDuty]:
		for id: String in job.CALLS:
			CALLS[id] = job.CALLS[id]
			_fleet_jobs[id] = job


func _ready() -> void:
	_register_actions()
	_shift_random.randomize()
	Input.joy_connection_changed.connect(controls.gamepad_connection_changed)
	_build_environment()
	camera = Camera3D.new()
	camera.name = "RaceCamera"
	camera.near = 0.08
	camera.far = 1450.0
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = DrivingHud.new()
	layer.add_child(hud)
	hud.start_requested.connect(start_run)
	hud.replay_requested.connect(_open_replay)
	hud.replay_closed.connect(_close_replay)
	hud.replay_toggled.connect(func() -> void:
		_replay_playing = not _replay_playing
		_set_replay_time(0.0 if _replay_playing and _replay_time == best_trace.times[-1] else _replay_time))
	hud.replay_scrubbed.connect(func(fraction: float) -> void:
		_replay_playing = false
		_set_replay_time(fraction * best_trace.times[-1]))
	hud.pause_requested.connect(toggle_pause)
	hud.restart_requested.connect(restart_run)
	hud.session_continue_requested.connect(_continue_session)
	hud.cup_restart_requested.connect(_restart_cup)
	hud.view_requested.connect(switch_view)
	hud.calibrate_requested.connect(_calibrate)
	hud.paint_requested.connect(_cycle_paint)
	if OS.is_debug_build():
		hud.paint_pack_requested.connect(_import_paint_pack)
		hud.paint_pack_enabled.connect(_enable_paint_pack)
		hud.paint_pack_disabled.connect(_disable_paint_pack)
		hud.paint_pack_preview_closed.connect(_close_paint_preview)
	hud.orbit_requested.connect(func(photo: bool) -> void:
		hud.orbit.frame_vehicle(car, photo)
		_camera_initialized = false
		hud.show_overlay("photo" if photo else "inspect"))
	hud.exterior_requested.connect(_cycle_exterior)
	hud.preferences_requested.connect(func() -> void: hud.open_preferences(_driving_preferences))
	hud.preferences_applied.connect(_save_driving_preferences)
	hud.course_requested.connect(_cycle_course)
	hud.vehicle_requested.connect(_cycle_vehicle)
	hud.coastal_weather_requested.connect(func() -> void:
		coastal_fog = not coastal_fog
		_enter_grid())
	hud.items_requested.connect(_toggle_items)
	hud.tune_requested.connect(_toggle_tune)
	hud.ghost_requested.connect(func() -> void:
		if not _started and _ghost_eligible():
			ghost_target = (int(ghost_target) + 1) % GhostTarget.size() as GhostTarget
			_update_ghost_selection()
	)
	hud.opponents_requested.connect(_cycle_opponents)
	hud.pace_requested.connect(_cycle_pace)
	hud.event_requested.connect(_cycle_event)
	hud.course_previous_requested.connect(_cycle_course.bind(-1))
	hud.vehicle_previous_requested.connect(_cycle_vehicle.bind(-1))
	hud.event_previous_requested.connect(_cycle_event.bind(-1))
	hud.siren_requested.connect(_toggle_siren)
	hud.horn_requested.connect(_honk)
	hud.work_requested.connect(_operate)
	hud.metro_gps_toggled.connect(_change_metro_navigation.bind(false))
	hud.metro_route_cycle_requested.connect(_change_metro_navigation.bind(true))
	hud.metro_repair_navigation_requested.connect(_toggle_metro_repair_navigation)
	hud.metro_crane_requested.connect(_request_metro_crane)
	hud.flight_attack_changed.connect(func(held: bool) -> void:
		if flight != null:
			flight.set_attack_held(held)
	)
	hud.siren_volume_requested.connect(_cycle_siren_volume)
	hud.siren_mute_requested.connect(_toggle_siren_mute)
	hud.selection_requested.connect(_change_event)
	postcard.setup(hud, record_path.get_basename() + "_postcard.cfg")
	postcard.trial_requested.connect(_start_postcard_attempt)
	hud.destination_trial_requested.connect(enter_free_drive.bind(true))
	hud.free_drive_requested.connect(enter_free_drive)
	hud.railway_requested.connect(enter_railway)
	hud.f1_requested.connect(enter_f1)
	hud.flight_requested.connect(enter_flight.bind(-1))
	hud.bird_flight_requested.connect(enter_flight)
	hud.flight_garage_requested.connect(_leave_flight)
	hud.vr_flight_requested.connect(enter_vr_flight)
	hud.vr_garage_requested.connect(_leave_vr_flight)
	hud.vr_optics_changed.connect(_apply_vr_optics)
	hud.vr_scope_changed.connect(_set_vr_ble_active)
	vr_ble_host.state_changed.connect(_show_vr_ble_status)
	vr_ble_host.command_received.connect(_apply_vr_command)
	vr_ble_host.center_requested.connect(_center_vr_view)
	vr_ble_host.pause_requested.connect(func() -> void:
		if vr_flight != null:
			_toggle_vr_pause())
	hud.events_requested.connect(leave_free_drive)
	audio = RaceAudio.new()
	add_child(audio)
	var error := _record.load(record_path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("Could not read race records: %s" % error_string(error))
	_driving_preferences.load_from(_record)
	siren_volume = clampf(float(_record.get_value("audio", "siren_volume", siren_volume)), 0.0, 1.0)
	siren_muted = bool(_record.get_value("audio", "siren_muted", false))
	audio.set_siren_mix(siren_volume, siren_muted)
	for index in VEHICLE_IDS.size():
		var saved_paint := int(_record.get_value("paint", VEHICLE_IDS[index], _paint_indices[index]))
		var paint_count := PAINTS.size() if index == ArcadeCar.OFFROAD_PICKUP else 4
		if saved_paint >= 0 and saved_paint < paint_count:
			_paint_indices[index] = saved_paint
	if _restore_cup():
		event_index = CUP
	_build_course()
	_build_car()
	_apply_driving_preferences()
	_enter_grid()
	controls.sample(0.0)
	hud.set_opposite_bottom(controls.opposite_bottom)
	_update_camera(1.0)


func _register_actions() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP], "accelerate_fast": [KEY_2], "accelerate_max": [KEY_3],
		"reverse": [KEY_S, KEY_DOWN], "brake": [KEY_SPACE],
		"steer_left": [KEY_A, KEY_LEFT], "steer_right": [KEY_D, KEY_RIGHT],
		"roll_left": [KEY_Q], "roll_right": [KEY_E], "flight_attack": [KEY_G]
	}
	for action: String in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _build_environment() -> void:
	_environment = _make_tour_environment()
	_tour_sky = _environment.sky
	_sky_material = _tour_sky.sky_material
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 100.0
	add_child(_sun)


func _make_tour_environment() -> Environment:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = TOUR_SKY
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.40
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	return environment


func _build_course() -> void:
	_clear_metro_crane()
	if track != null:
		remove_child(track)
		track.queue_free()
		gates = null
		destination_trial = null
		rail_crossing = null
		coastal_trial = null
		duty = null
		trial = null
		lesson = null
	var open_road := free_drive or _is_metro_duty()
	var map := DrivingHud.Destination.METRO_CITY if _is_metro_duty() else hud.selected_free_drive_map
	if open_road and map == DrivingHud.Destination.SUNLIT_ROOM:
		var room := SunlitRoom.new()
		room.zone_entered.connect(_on_room_zone_entered)
		room.relic_collected.connect(_on_room_relic_collected)
		track = room
	elif open_road and map == DrivingHud.Destination.METRO_CITY:
		var city := MetroCity.new()
		city.bucket_lamp_work = VEHICLE_IDS[vehicle_index] == "bucket_truck"
		track = city
	elif open_road and map == DrivingHud.Destination.ALDER_VALE_RAILWAY:
		track = AlderRailDrive.new()
	elif open_road and map != DrivingHud.Destination.PORT_ALDER:
		var backcountry := Backcountry.new()
		backcountry.pine = map == DrivingHud.Destination.PINE_PASS
		track = backcountry
	elif free_drive:
		var town := PortAlder.new()
		town.repair_bay_open = _port_exploration()
		track = town
	else:
		track = RacingTrack.new()
	track.course_index = course_index
	track.name = DrivingHud.FREE_DRIVE_MAP_NAMES[map].replace(" ", "") if open_road else "Circuit"
	add_child(track)
	if open_road:
		var area := track as PortAlder
		area.crash_effect_intensity = _effect_intensity
		hud.setup_open_area(area.destination_lines(), area.destination_shore(), area.destination_bounds(), map)
	else:
		hud.setup_course(track.curve)
	_set_course_light(_is_desert())


func _is_desert() -> bool:
	return hud.selected_free_drive_map == DrivingHud.Destination.COPPER_BASIN if free_drive else course_index == 1


func _set_course_light(mesa: bool, open_landscape: bool = false) -> void:
	var area: RacingTrack = flight.world if flight != null else track
	var show_map_lighting := flight != null or not open_landscape
	if show_map_lighting and area is SunlitRoom:
		_sky_material.set_shader_parameter("mesa", 0.35)
		_environment.ambient_light_color = Color("f2d8b4")
		_environment.ambient_light_energy = 0.50
		_environment.ambient_light_sky_contribution = 0.32
		_environment.tonemap_exposure = 0.94
		_environment.fog_light_color = Color("f0d4a8")
		_environment.fog_sky_affect = 0.0
		_environment.fog_density = 0.0013
		_sun.rotation_degrees = Vector3(-28.0, 198.0, 0.0)
		_sun.light_color = Color("ffe0ad")
		_sun.light_energy = 0.80
		_sun.directional_shadow_max_distance = 220.0
		return
	if show_map_lighting and area is MetroCity:
		var evening := (area as MetroCity).bucket_lamp_work
		_sky_material.set_shader_parameter("mesa", 0.14)
		_environment.ambient_light_color = Color("d8e8f2")
		_environment.ambient_light_energy = 0.46
		_environment.ambient_light_sky_contribution = 0.72
		_environment.tonemap_exposure = 0.96
		_environment.fog_light_color = Color("cde0e6")
		_environment.fog_sky_affect = 0.0
		_environment.fog_density = 0.00085
		_sun.rotation_degrees = Vector3(-11.0, -72.0, 0.0) if evening else Vector3(-36.0, -52.0, 0.0)
		_sun.light_color = Color("f3b1a0") if evening else Color("fff0d4")
		_sun.light_energy = 0.28 if evening else 0.84
		_sun.directional_shadow_max_distance = 230.0
		return
	_sky_material.set_shader_parameter("mesa", 1.0 if mesa else 0.0)
	_environment.ambient_light_color = Color("ebc9c3") if mesa else ALDER_AMBIENT_COLOR
	_environment.ambient_light_energy = 0.40
	_environment.ambient_light_sky_contribution = 0.12 if open_landscape else 1.0
	_environment.tonemap_exposure = 0.86 if open_landscape else 1.0
	_environment.fog_light_color = Color("f9bf9a") if mesa else ALDER_FOG_COLOR
	_environment.fog_sky_affect = 0.0
	_environment.fog_density = 0.00135 if mesa else 0.0011
	_sun.rotation_degrees = Vector3(-31.0, 82.0, 0.0) if mesa else ALDER_SUN_ROTATION
	_sun.light_color = Color("ffd8ad") if mesa else ALDER_SUN_COLOR
	_sun.light_energy = 0.77 if mesa else ALDER_SUN_ENERGY
	_sun.directional_shadow_max_distance = 100.0
	if open_landscape:
		_environment.fog_light_color = Color("93b5b5")
		_environment.fog_density = 0.0007
		_sun.rotation_degrees = Vector3(-30.0, -67.0, 0.0)
	elif not free_drive and event_index == FOG_TRIAL and coastal_fog:
		_environment.fog_density = 0.008
		_environment.fog_light_color = Color("c0d3d1")
		_environment.fog_sky_affect = 0.32


func _build_car() -> void:
	if car != null:
		remove_child(car)
		car.queue_free()
	_take_wheel(_make_car(vehicle_index, self))
	_apply_player_paint()
	if OS.is_debug_build():
		hud.set_paint_pack_available(vehicle_index == 0)


func _make_car(index: int, parent: Node3D) -> ArcadeCar:
	var road_car := ArcadeCar.new()
	road_car.vehicle_index = index
	road_car.set_paint(PAINTS[_paint_indices[index]])
	road_car.set_exterior(bool(_record.get_value("exterior", VEHICLE_IDS[index], false)))
	parent.add_child(road_car)
	road_car.set_effect_intensity(_effect_intensity)
	return road_car


func _take_wheel(road_car: ArcadeCar) -> void:
	car = road_car
	car.name = "PlayerCar"
	audio.set_road_vehicle(VEHICLE_IDS[car.vehicle_index])
	car.collision_event.connect(_on_collision)
	car.impact_sound.connect(func(impact: float, cue: StringName) -> void:
		if running or (flight != null and flight.vehicle == car and not flight.paused and not flight.crashed):
			audio.play_impact(impact, cue))
	car.free_drive_impact.connect(_on_free_drive_impact)


func _cycle_course(direction: int = 1) -> void:
	if _started:
		return
	if free_drive:
		hud.open_free_drive_maps()
		return
	if event_index in [RAIL_CROSSING, FOG_TRIAL]:
		event_index = _race_event
	if event_index >= DISPATCH and event_index not in [REVERSE_TRIAL, THREE_LAP, HOT_SEAT]:
		return
	course_index = posmod(course_index + direction, COURSE_NAMES.size())
	_race_course = course_index
	if event_index == REVERSE_TRIAL:
		event_index = 0
		_race_event = 0
	_build_course()
	_enter_grid()


func _cycle_vehicle(direction: int = 1) -> void:
	if _started or (not free_drive and event_index == CUP and course_index == 1):
		return
	var was_metro_duty := _is_metro_duty()
	vehicle_index = posmod(vehicle_index + direction, VEHICLE_IDS.size())
	if free_drive or event_index in [CUP, HOT_SEAT]:
		if free_drive and track is MetroCity and track.bucket_lamp_work != (VEHICLE_IDS[vehicle_index] == "bucket_truck"):
			_build_course()
		_build_car()
		_enter_grid()
		return
	event_index = DISPATCH if CALLS.has(VEHICLE_IDS[vehicle_index]) else _race_event
	var next_course := 0 if event_index == DISPATCH else _race_course
	if course_index != next_course or was_metro_duty:
		course_index = next_course
		_build_course()
	_build_car()
	_enter_grid()


func _cycle_event(direction: int = 1) -> void:
	if _started or free_drive:
		return
	var id: String = VEHICLE_IDS[vehicle_index]
	var available := [0, 1]
	var bay_selected := _race_course == 0
	if CALLS.has(id) and (bay_selected or event_index in [DISPATCH, EXTRA_DUTY]):
		available.append(DISPATCH)
		if EXTRA_CALLS.has(id):
			available.append(EXTRA_DUTY)
	if METRO_JOBS.has(id):
		available.append(METRO_DUTY)
	if vehicle_index == 0 and bay_selected:
		available.append_array([DRIFT_CHALLENGE, RAIL_CROSSING, FOG_TRIAL])
		if not OS.has_feature("mobile") and not OS.has_feature("web"):
			available.append(LOCAL_RACE)
	if id == "city_hatch":
		available.append(SIGNAL_PRACTICE)
	if bay_selected:
		available.append(REVERSE_TRIAL)
	available.append_array([THREE_LAP, CUP, HOT_SEAT])
	if vehicle_index == 0:
		available.append(DRIVING_LESSON)
	if vehicle_index == 0 and bay_selected:
		if OS.is_debug_build():
			available.append(POSTCARD_EDITOR)
		available.append(SEEDED_POSTCARD)
	if RoadTrial.ROUTES.has(id):
		available.append(ROAD_TRIAL)
	if CALLS.has(id):
		available.append(DUTY_SHIFT)
	var previous_course := course_index
	var was_metro_duty := _is_metro_duty()
	event_index = available[posmod(available.find(event_index) + direction, available.size())]
	if event_index == CUP:
		course_index = 0
		_cup_first_seconds = 0.0
		_restore_cup()
	elif event_index in [ROAD_TRIAL, SIGNAL_PRACTICE]:
		course_index = int(RoadTrial.ROUTES[id][1])
	elif event_index in [DISPATCH, EXTRA_DUTY, METRO_DUTY, DUTY_SHIFT, DRIFT_CHALLENGE, RAIL_CROSSING, FOG_TRIAL, LOCAL_RACE, DRIVING_LESSON, POSTCARD_EDITOR, SEEDED_POSTCARD]:
		course_index = 0
	else:
		if event_index == REVERSE_TRIAL:
			_race_course = 0
		if event_index != HOT_SEAT:
			_race_event = event_index
		course_index = _race_course
	if course_index != previous_course or was_metro_duty != _is_metro_duty():
		_build_course()
	_enter_grid()


func _is_metro_duty() -> bool:
	return not free_drive and (event_index == METRO_DUTY or (event_index == DUTY_SHIFT and METRO_JOBS.has(VEHICLE_IDS[vehicle_index])))


func _is_free_drive_shift() -> bool:
	return free_drive and track is MetroCity and METRO_JOBS.has(VEHICLE_IDS[vehicle_index])


func _is_duty_shift() -> bool:
	return _is_free_drive_shift() or (not free_drive and event_index == DUTY_SHIFT)


func _restore_cup() -> bool:
	var vehicle: String = _record.get_value(CUP_PROGRESS, "vehicle", "")
	var first_seconds: float = _record.get_value(CUP_PROGRESS, "first_seconds", 0.0)
	var saved_vehicle := VEHICLE_IDS.find(vehicle)
	if saved_vehicle < 0 or not is_finite(first_seconds) or first_seconds <= 0.0:
		return false
	vehicle_index = saved_vehicle
	course_index = 1
	_cup_first_seconds = first_seconds
	return true


func _store_cup_progress() -> void:
	_record.set_value(CUP_PROGRESS, "vehicle", VEHICLE_IDS[vehicle_index])
	_record.set_value(CUP_PROGRESS, "first_seconds", _cup_first_seconds)
	_save_record()


func _continue_session() -> void:
	if not finished or free_drive:
		return
	match event_index:
		CUP:
			_confirm_cup_stage()
		HOT_SEAT:
			if not _hot_seat_player_b:
				_hot_seat_player_b = true
				_release_hot_seat_input()
				_prepare_attempt()
				start_run()


func _confirm_cup_stage() -> void:
	if course_index != 0:
		return
	_cup_first_seconds = lap_time
	_store_cup_progress()
	course_index = 1
	_build_course()
	_enter_grid()


func _restart_cup() -> void:
	if event_index != CUP or running:
		return
	if _record.has_section(CUP_PROGRESS):
		_record.erase_section(CUP_PROGRESS)
		_save_record()
	_cup_first_seconds = 0.0
	if course_index != 0:
		course_index = 0
		_build_course()
	_enter_grid()


func _cup_best() -> float:
	var section := CUP_RECORD % VEHICLE_IDS[vehicle_index]
	return float(_record.get_value(section, "best_total_seconds", 0.0))


func _change_event() -> void:
	var return_to_editor := _is_postcard() and _started
	_destination_trial_selected = false
	if lesson != null:
		event_index = _race_event
		if course_index != _race_course:
			course_index = _race_course
			_build_course()
	_enter_grid()
	if return_to_editor:
		postcard.open(track, event_index == SEEDED_POSTCARD)


func _allows_rivals() -> bool:
	return not free_drive and event_index in [0, THREE_LAP]


func _cycle_opponents() -> void:
	if _started or not _allows_rivals():
		return
	opponent_count = (opponent_count + 1) % 4
	_enter_grid()


func _cycle_pace() -> void:
	if _started or not _allows_rivals():
		return
	expert_opponents = not expert_opponents
	_enter_grid()


func _grid_opponents() -> void:
	for rival in opponents:
		rival.get_parent().remove_child(rival)
		rival.queue_free()
	opponents.clear()
	_remaining_opponents = 0
	_field_elapsed = 0.0
	_field_hud_in = 0.0
	if not _allows_rivals():
		return
	for index in opponent_count:
		var rival := CircuitOpponent.new()
		rival.name = "CPU%d" % (index + 1)
		rival.freeze = true
		rival.vehicle_index = 1
		rival.set_paint(PAINTS[(index + 1) % PAINTS.size()])
		rival.lane = [-2.6, 2.6, 0.0][index]
		rival.pace = (1.04 if expert_opponents else 0.77) - index * 0.016
		track.add_child(rival)
		var spawn := track.sample_transform(-14.0 - 6.5 * index)
		spawn.origin += spawn.basis.x * rival.lane + Vector3.UP * 0.75
		rival.reset_to(spawn)
		rival.set_grid_progress(track.progress_at(spawn.origin))
		rival.set_physics_process(false)
		opponents.append(rival)
	_remaining_opponents = opponents.size()


func race_participants() -> Array[ArcadeCar]:
	var racers: Array[ArcadeCar] = [car]
	racers.append_array(opponents)
	return racers


func race_standings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for racer in race_participants():
		var rival := racer as CircuitOpponent
		var checkpoint := rival.checkpoint if rival else _next_checkpoint
		var offset := rival.progress if rival else track.progress_at(car.global_position)
		var laps := rival.completed_laps if rival else completed_laps
		var finish_time := rival.finish_time if rival else (lap_time if laps == laps_required else -1.0)
		var lower := track.checkpoint_offsets[checkpoint - 1] if checkpoint > 0 else 0.0
		var upper := track.checkpoint_offsets[checkpoint] if checkpoint < track.checkpoint_offsets.size() else track.track_length
		var distance := clampf(offset, lower, upper)
		if offset > upper:
			distance = offset - track.track_length if checkpoint == 0 else lower
		if finish_time >= 0.0:
			distance = track.track_length
		rows.append({"car": racer, "name": str(racer.name) if rival else "YOU", "completed_laps": laps, "checkpoint": checkpoint, "progress": distance, "finish_time": finish_time})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.finish_time >= 0.0 and b.finish_time >= 0.0:
			return a.finish_time < b.finish_time
		if a.finish_time >= 0.0 or b.finish_time >= 0.0:
			return a.finish_time >= 0.0
		if a.completed_laps != b.completed_laps:
			return a.completed_laps > b.completed_laps
		return a.progress > b.progress
	)
	return rows


func _can_tune_pickup() -> bool:
	return not free_drive and vehicle_index == 0 and event_index == 0 and opponent_count == 0 and not items_enabled


func _toggle_tune() -> void:
	if not _started and _can_tune_pickup():
		grip_tune = not grip_tune
		_enter_grid()


func _toggle_items() -> void:
	if _started or free_drive or event_index != 0:
		return
	items_enabled = not items_enabled
	_enter_grid()


func _clear_tailwind() -> void:
	if tailwind == null:
		return
	for racer: ArcadeCar in tailwind.slots.keys():
		tailwind.remove_racer(racer)
	tailwind.get_parent().remove_child(tailwind)
	tailwind.queue_free()
	tailwind = null
	hud.set_tailwind_status(false, false, false)


func _tailwind_changed(racer: ArcadeCar) -> void:
	if racer == car:
		var slot := tailwind.slots[car]
		hud.set_tailwind_status(true, slot.held, slot.seconds > 0.0)


func _ghost_eligible() -> bool:
	return not free_drive and event_index == 0 and opponent_count == 0 and not items_enabled and not grip_tune


func _best_trace_path() -> String:
	return "%s.%s.json" % [record_path.get_basename(), _record_section().replace("/", ".")]


func _load_best_trace() -> LapTrace:
	return LapTrace.load_best(_best_trace_path(), COURSE_IDS[course_index], VEHICLE_IDS[vehicle_index], EVENT_IDS[0], best_lap) if _ghost_eligible() else null


func _update_ghost_selection() -> void:
	var labels := ["GHOST   OFF", "GHOST   PREVIOUS", "GHOST   BEST"]
	if ghost_target == GhostTarget.BEST and best_trace == null:
		labels[GhostTarget.BEST] = "BEST UNAVAILABLE"
	hud.set_ghost_selection(_ghost_eligible(), labels[ghost_target])


func _prepare_attempt() -> void:
	_clear_metro_crane()
	_shift_wait = 0.0
	_shift_jobs_completed = 0
	if car.vehicle_index != vehicle_index:
		_build_car()
	grip_tune = grip_tune and _can_tune_pickup()
	car.lateral_grip_multiplier = 1.9 if grip_tune else 1.0
	_recording_lap = null
	_playback_lap = null
	if _ghost_visual != null:
		_ghost_visual.free()
		_ghost_visual = null
	if previous_lap != null and (free_drive or previous_lap.route_id != COURSE_IDS[course_index] or previous_lap.vehicle_id != VEHICLE_IDS[vehicle_index]):
		previous_lap = null
	hud.set_driving_enabled(false)
	hud.set_wreck_reset_visible(false)
	hud.clear_metro_navigation()
	controls.clear_gamepad()
	controls.sample(0.0)
	audio.reset_vehicle_effects()
	_clear_tailwind()
	running = false
	finished = false
	_started = false
	car.freeze = true
	car.free_drive_impacts = track is PortAlder
	siren_on = false
	car.set_physics_process(false)
	track.reversed = not free_drive and event_index == REVERSE_TRIAL
	if not free_drive and event_index == DRIVING_LESSON:
		if lesson == null or lesson.step == DrivingLesson.Step.COMPLETE:
			if lesson != null:
				track.remove_child(lesson)
				lesson.queue_free()
			lesson = DrivingLesson.new()
			lesson.name = "DrivingLesson"
			track.add_child(lesson)
			lesson.setup(track)
		lesson.reset_step()
	elif lesson != null:
		track.remove_child(lesson)
		lesson.queue_free()
		lesson = null
	var spawn := lesson.spawn if lesson != null else track.get_spawn_transform()
	if _is_metro_duty():
		var job: GDScript = METRO_JOBS[VEHICLE_IDS[vehicle_index]]
		spawn = job.spawn_transform()
	elif free_drive and car.is_aircraft:
		spawn = (track as PortAlder).get_airfield_spawn_transform()
	if destination_trial != null:
		track.remove_child(destination_trial)
		destination_trial.queue_free()
		destination_trial = null
	if _destination_trial_selected:
		destination_trial = DestinationTrial.new()
		track.add_child(destination_trial)
		destination_trial.setup(track, car)
	else:
		car.reset_to(spawn)
	track.reset_road_props()
	_grid_opponents()
	if track is PortAlder:
		track.process_mode = Node.PROCESS_MODE_DISABLED
		hud.set_free_drive_damage(0.0)
	distance_driven = 0.0
	_repair_remaining = 0.0
	hud.set_work_action("")
	_market_radio_played = false
	_market_caption_remaining = 0.0
	audio.market_radio.stop()
	audio.market_radio.stream_paused = false
	hud.set_market_caption(false)
	_paused_velocity = Vector3.ZERO
	_paused_angular_velocity = Vector3.ZERO
	lap_time = 0.0
	score_time = 0.0
	completed_laps = 0
	stamps = 0
	drift_points = 0.0
	drift_seconds = 0.0
	_stamp_marks.fill(false)
	splits.clear()
	_sector_start = 0.0
	_next_checkpoint = 0
	_next_stamp = 0
	_last_position = car.global_position
	_last_progress = 0.0 if track is PortAlder else track.progress_at(_last_position)
	_last_speed = 0.0
	_acceleration = 0.0
	_stop_driving_feedback()
	_camera_initialized = false
	_wreck_elapsed = -1.0
	if gates != null:
		gates.get_parent().remove_child(gates)
		gates.queue_free()
		gates = null
	if duty != null:
		if track is MetroCity:
			(track as MetroCity).clear_activity_destination(false)
		duty.get_parent().remove_child(duty)
		duty.queue_free()
		duty = null
	if trial != null:
		if trial is PracticeYard:
			hud.setup_course(track.curve)
		trial.get_parent().remove_child(trial)
		trial.queue_free()
		trial = null
	_set_course_light(_is_desert())
	if coastal_trial != null:
		track.remove_child(coastal_trial)
		coastal_trial.queue_free()
		coastal_trial = null
	if not free_drive and event_index == FOG_TRIAL:
		coastal_trial = CoastalTrial.new()
		track.add_child(coastal_trial)
		coastal_trial.setup(track)
	if rail_crossing != null:
		track.remove_child(rail_crossing)
		rail_crossing.queue_free()
		rail_crossing = null
	if not track is PortAlder and course_index == 0:
		track.set_crossing_opening(event_index == RAIL_CROSSING)
		if event_index == RAIL_CROSSING:
			rail_crossing = RailCrossing.new()
			track.add_child(rail_crossing)
			rail_crossing.setup(track)
			rail_crossing.bell.connect(audio.play_cue.bind("crossing_bell"))
	if not free_drive and event_index == 1:
		gates = Gates.new()
		track.add_child(gates)
		gates.setup(track)
	if _is_free_drive_shift():
		(track as MetroCity).configure_vehicle(VEHICLE_IDS[vehicle_index])
	if _is_duty_shift() or (not free_drive and event_index in [DISPATCH, EXTRA_DUTY, METRO_DUTY]):
		_build_duty()
		if not free_drive and event_index == EXTRA_DUTY and duty is WorksDuty:
			var truck := _make_car(VEHICLE_IDS.find("box_truck"), duty)
			truck.freeze = true
			truck.reset_to(duty.bays[1].global_transform.translated(Vector3.UP * 0.75))
			truck.set_physics_process(false)
			duty.handoff_requested.connect(_change_relay_vehicle.bind(truck), CONNECT_ONE_SHOT)
		duty.process_mode = Node.PROCESS_MODE_DISABLED
		_update_duty_hud()
	elif not free_drive and event_index in [ROAD_TRIAL, SIGNAL_PRACTICE]:
		if event_index == SIGNAL_PRACTICE:
			trial = SignalPractice.new()
		elif VEHICLE_IDS[vehicle_index] == "comet_gt_v1":
			trial = FlagArena.new()
		else:
			trial = RoadTrial.new()
		track.add_child(trial)
		trial.setup(VEHICLE_IDS[vehicle_index], track, car)
		if trial is PracticeYard:
			hud.setup_course(trial.perimeter)
		car.reset_to(trial.spawn)
		_last_position = car.position
		_last_progress = track.progress_at(car.position)
	elif not free_drive and event_index == DRIFT_CHALLENGE:
		hud.set_drift_progress(DRIFT_DURATION, 0, 0.0)
	elif not free_drive and lesson == null:
		_update_race_hud()
	_sync_responder()


func _build_duty(previous_seed := -1) -> void:
	var id: String = VEHICLE_IDS[vehicle_index]
	var job: GDScript = METRO_JOBS[id] if track is MetroCity else _fleet_jobs.get(id, Duty)
	duty = job.new()
	if _is_duty_shift():
		var seed_value := _shift_random.randi()
		if previous_seed >= 0 and (seed_value & 3) == (previous_seed & 3):
			seed_value ^= _shift_random.randi_range(1, 3)
		duty.shift_seed = seed_value
	track.add_child(duty)
	duty.setup(_selected_call()[0] if not free_drive and event_index == EXTRA_DUTY else id, track)
	if duty is MetroTankDuty:
		duty.connect_audio(audio)
	elif duty is MetroBoxTruckDuty:
		car.free_drive_impacts = false


func _enter_grid() -> void:
	_hot_seat_player_b = false
	_hot_seat_first_seconds = 0.0
	_hot_seat_echo_blocked.clear()
	_prepare_attempt()
	if free_drive:
		best_lap = 0.0
		hud.set_selection(DrivingHud.FREE_DRIVE_MAP_NAMES[hud.selected_free_drive_map], VEHICLE_NAMES[vehicle_index], "Free Drive", 0.0, 0.0)
		hud.set_free_drive_selection(car.is_aircraft and hud.selected_free_drive_map == DrivingHud.Destination.PORT_ALDER)
		if _is_free_drive_shift():
			hud.set_duty_hud(true)
			_update_duty_hud()
		elif destination_trial != null:
			best_lap = float(_record.get_value(_destination_section(), "best_seconds", 0.0))
			hud.set_destination_trial(destination_trial.title)
		_update_free_drive_hud()
	elif event_index == LOCAL_RACE:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[0], VEHICLE_NAMES[0], "Local Private Race", track.track_length, 0.0)
		hud.set_local_race_selection()
	elif event_index == DRIFT_CHALLENGE:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[course_index], VEHICLE_NAMES[vehicle_index], "Drift Challenge", track.track_length, 0.0)
		hud.set_drift_selection(int(_record.get_value(DRIFT_RECORD, "best_points", -1)))
	elif _is_postcard():
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[0], VEHICLE_NAMES[0], "Seeded Postcard" if event_index == SEEDED_POSTCARD else "Postcard Editor", track.track_length, 0.0)
		hud.set_postcard_selection(event_index == SEEDED_POSTCARD)
	elif trial != null:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[course_index], VEHICLE_NAMES[vehicle_index], trial.title, 0.0, 0.0)
		var last: String = _record.get_value(trial.record_section, "summary", "—")
		hud.set_duty_selection("", trial.title, trial.brief, "LAST   " + last, true)
		_update_trial_hud()
	elif event_index == CUP:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[course_index], VEHICLE_NAMES[vehicle_index], "Coast & Canyon Cup", track.track_length, 0.0)
		hud.set_cup_selection(course_index + 1, _cup_best())
		_update_race_hud()
	elif event_index == HOT_SEAT:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[course_index], VEHICLE_NAMES[vehicle_index], "Hot Seat", track.track_length, 0.0)
		hud.set_hot_seat_selection()
		_update_race_hud()
	elif lesson != null:
		best_lap = 0.0
		hud.set_selection(COURSE_NAMES[course_index], VEHICLE_NAMES[vehicle_index], LESSON_NAME, 0.0, 0.0)
		hud.set_lesson_selection()
	else:
		best_lap = 0.0 if duty != null else float(_record.get_value(_record_section(), "best_lap_seconds", 0.0))
		var event_title: String
		if duty != null:
			event_title = _selected_call()[1]
		elif coastal_trial != null:
			event_title = "Coastal Time Trial"
		elif rail_crossing != null:
			event_title = "Rail Crossing"
		elif event_index == THREE_LAP:
			event_title = "3-Lap Time Trial"
		elif event_index == REVERSE_TRIAL:
			event_title = "Reverse Time Trial"
		else:
			event_title = EVENT_NAMES[event_index]
		var course: String = DrivingHud.FREE_DRIVE_MAP_NAMES[DrivingHud.Destination.METRO_CITY] if _is_metro_duty() else COURSE_NAMES[course_index]
		hud.set_selection(course, VEHICLE_NAMES[vehicle_index], event_title, track.track_length * laps_required, best_lap)
		if duty != null:
			var call := _selected_call()
			hud.set_duty_selection(VEHICLE_IDS[vehicle_index], call[1], call[2], _duty_best_summary(), false, _is_metro_duty(), _is_duty_shift())
			_update_duty_hud()
		else:
			_update_race_hud()
	var id: String = VEHICLE_IDS[vehicle_index]
	var duty_area := ""
	if METRO_JOBS.has(id):
		duty_area = "METRO DUTY"
	elif CALLS.has(id):
		duty_area = "COAST DUTY"
	hud.set_vehicle_duty(duty_area)
	best_trace = _load_best_trace()
	_update_ghost_selection()
	hud.set_items_selection(not free_drive and event_index == 0, items_enabled)
	hud.set_tune_selection(_can_tune_pickup(), grip_tune)
	hud.set_opponent_selection(_allows_rivals(), opponent_count, expert_opponents, event_index == THREE_LAP)
	hud.set_coastal_selection(coastal_trial != null, coastal_fog)
	if not _view_chosen:
		camera_mode = 1 if free_drive or duty != null or trial != null or lesson != null else 0
	_sync_responder()
	hud.set_driving_enabled(false)
	hud.show_overlay("start")
	hud.set_view_label("FIRST PERSON" if camera_mode == 0 else "CHASE CAM")


func enter_free_drive(challenge := false) -> void:
	if running:
		return
	_destination_trial_selected = challenge
	if challenge and vehicle_index != 0 and vehicle_index != ArcadeCar.OFFROAD_PICKUP:
		vehicle_index = 0
		_build_car()
	free_drive = true
	_build_course()
	_enter_grid()
	start_run()


func _destination_section() -> String:
	return "destination_trial/%s/%s" % [VEHICLE_IDS[vehicle_index], destination_trial.route_id]


func _update_free_drive_hud() -> void:
	if destination_trial != null:
		var run := destination_trial
		var objective := "Gate %d" % (run.stage + 1) if run.stage < run.gates.size() else "Park inside the lines"
		var target := run.target()
		var detail := "%d m" % roundi(car.position.distance_to(target)) if run.stage < run.gates.size() else "Under 2 km/h for 1 second"
		if run.countdown > 0.0:
			objective = "Start in %d" % ceili(run.countdown)
		hud.set_destination_progress(objective, detail, "%d / %d gates" % [run.stage, run.gates.size()], best_lap, target, -car.global_basis.z)
		return
	var area := track as PortAlder
	hud.set_free_drive_progress(area.district_at(Vector2(car.position.x, car.position.z)), distance_driven, -car.global_basis.z)


func _update_market_radio(delta: float) -> void:
	if _market_caption_remaining > 0.0:
		_market_caption_remaining = maxf(0.0, _market_caption_remaining - delta)
		if is_zero_approx(_market_caption_remaining):
			_market_caption_remaining = 0.0
			hud.set_market_caption(false)
	elif not _market_radio_played:
		var offset := car.global_position - PortLayout.MARKET_SIGN
		if Vector2(offset.x, offset.z).length_squared() <= MARKET_RADIO_RADIUS * MARKET_RADIO_RADIUS:
			_market_radio_played = true
			_market_caption_remaining = MARKET_CAPTION_SECONDS
			audio.market_radio.play()
			hud.set_market_caption(true)


func leave_free_drive() -> void:
	if not free_drive:
		return
	hud.clear_metro_navigation()
	free_drive = false
	_destination_trial_selected = false
	if event_index == CUP:
		course_index = 0
		_cup_first_seconds = 0.0
		_restore_cup()
	var selected_id: String = VEHICLE_IDS[vehicle_index]
	var missing_call := (event_index in [DISPATCH, DUTY_SHIFT] and not CALLS.has(selected_id)) or (event_index == EXTRA_DUTY and not EXTRA_CALLS.has(selected_id)) or (event_index == METRO_DUTY and not METRO_JOBS.has(selected_id))
	if missing_call or _is_postcard() or event_index in [ROAD_TRIAL, SIGNAL_PRACTICE, DRIFT_CHALLENGE, LOCAL_RACE, DRIVING_LESSON] or (event_index in [RAIL_CROSSING, FOG_TRIAL] and vehicle_index != 0):
		event_index = _race_event
		course_index = _race_course
	_build_course()
	_enter_grid()


func _enter_local_room() -> void:
	if local_room != null:
		return
	hud.hide()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	car.process_mode = Node.PROCESS_MODE_DISABLED
	car.hide()
	audio.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	local_room = LocalRoom.new()
	local_room.name = "LocalRaceRoom"
	local_room.track = track
	local_room.garage_requested.connect(_leave_local_room)
	add_child(local_room)


func _leave_local_room() -> void:
	remove_child(local_room)
	local_room.queue_free()
	local_room = null
	audio.process_mode = Node.PROCESS_MODE_INHERIT
	car.process_mode = Node.PROCESS_MODE_INHERIT
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	hud.show()
	set_process(true)
	set_physics_process(true)
	set_process_unhandled_key_input(true)
	camera.make_current()
	_enter_grid()
	_update_camera(1.0)


func enter_f1() -> void:
	if _started or formula != null or railway != null or flight != null:
		return
	_set_road_active(false, true)
	hud.hide()
	audio.score.update_score(&"silent", 0.0, 0.0)
	audio.soundscape.update_destination(&"", 0.0)
	process_mode = PROCESS_MODE_DISABLED
	formula = Formula.new()
	formula.track.light_circuit(_environment, _sun)
	formula.preferences = _driving_preferences
	formula.record = _record
	formula.save_record = _save_record
	formula.garage_requested.connect(_leave_f1)
	add_child(formula)
	formula.selection()


func _leave_f1() -> void:
	remove_child(formula)
	formula.queue_free()
	formula = null
	_environment.sky = _tour_sky
	process_mode = PROCESS_MODE_INHERIT
	hud.show()
	_return_to_garage()


func enter_railway() -> void:
	if _started or railway != null or flight != null:
		return
	_set_road_active(false)
	_environment.fog_density = 0.00045
	_sun.directional_shadow_max_distance = 220.0
	hud.hide()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	audio.score.update_score(&"silent", 0.0, 0.0)
	audio.soundscape.update_destination(&"", 0.0)
	audio.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	set_process_unhandled_key_input(false)
	railway = Railway.new()
	railway.name = "AlderValeRailway"
	railway.controls = controls
	railway.train_id = hud.selected_train_id
	railway.network = hud.rail_network
	railway.start_station_id = hud.rail_start_id
	railway.shuttle_id = hud.rail_shuttle_id
	railway.start_reverse = hud.rail_start_reverse
	railway.garage_requested.connect(_leave_railway)
	add_child(railway)


func _leave_railway() -> void:
	hud.selected_train_id = railway.train_id
	remove_child(railway)
	railway.queue_free()
	railway = null
	audio.process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	set_process_unhandled_key_input(true)
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	hud.show()
	_return_to_garage()


func _enter_city_rail(city: MetroCity) -> void:
	city_rail = city.elevated_rail
	var parked_pose := car.global_transform
	car.set_controls(0.0, 0.0, 0.0)
	car.freeze = true
	PhysicsServer3D.body_set_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, parked_pose)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.set_physics_process(false)
	set_physics_process(false)
	set_process_unhandled_key_input(false)
	_stop_driving_feedback()
	_sync_responder()
	hud.set_driving_enabled(false)
	hud.hide()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	controls.clear_gamepad()
	city_rail.garage_requested.connect(_leave_city_rail, CONNECT_ONE_SHOT)
	city_rail.take_over(controls)


func _leave_city_rail() -> void:
	city_rail.return_to_road()
	city_rail = null
	car.freeze = false
	car.set_physics_process(true)
	set_physics_process(true)
	set_process_unhandled_key_input(true)
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	hud.show()
	hud.set_driving_enabled(true)
	_sync_responder()
	controls.sample(0.0)
	hud.set_opposite_bottom(controls.opposite_bottom)
	camera.make_current()
	_update_camera(1.0)


func enter_flight(bird_species: int) -> void:
	if _started or railway != null or flight != null or vr_flight != null:
		return
	flight = Flight.new()
	flight.name = "AirplaneFlight"
	flight.controls = controls
	var map := hud.selected_flight_map
	match map:
		DrivingHud.Destination.PORT_ALDER: flight.world = PortAlder.new()
		DrivingHud.Destination.SUNLIT_ROOM: flight.world = SunlitRoom.new()
		DrivingHud.Destination.METRO_CITY: flight.world = MetroCity.new()
	_set_road_active(false)
	if bird_species == -1:
		flight.vehicle = car
		hud.set_flight_subject(VEHICLE_NAMES[vehicle_index])
	else:
		flight.bird = BirdVisual.new()
		flight.bird.species = bird_species as BirdVisual.Species
		flight.bird.name = BirdVisual.NAMES[bird_species]
		hud.set_flight_subject(BirdVisual.NAMES[bird_species])
	flight.ground_impact.connect(audio.play_impact.bind(18.0))
	flight.attack_impact.connect(audio.play_impact)
	flight.cannon_fired.connect(audio.play_cannon)
	flight.bomb_dropped.connect(audio.play_bomb_drop)
	flight.motion_scale = _motion_scale
	flight.effect_intensity = _effect_intensity
	flight.world.name = DrivingHud.FREE_DRIVE_MAP_NAMES[map].replace(" ", "")
	flight.world.for_flight = true
	flight.world.for_vehicle_flight = flight.vehicle != null
	flight.world.crash_effect_intensity = _effect_intensity
	flight.add_child(flight.world)
	add_child(flight)
	hud.show_overlay("flight")
	_update_flight_hud(flight.uses_road_controls())


func _leave_flight() -> void:
	hud.set_driving_enabled(false)
	audio.reset_vehicle_effects()
	flight.release_vehicle()
	remove_child(flight)
	flight.queue_free()
	flight = null
	_return_to_garage()


func enter_vr_flight(bird_species: int, mode: VrBleProtocol.FlightMode) -> void:
	if _started or railway != null or city_rail != null or flight != null or vr_flight != null:
		return
	_set_road_active(false)
	hud.set_driving_enabled(false)
	hud.set_opposite_bottom(false)
	get_viewport().disable_3d = true
	_vr_tracking = VrHeadTracking.new()
	_vr_stereo = VrStereo.new()
	_vr_stereo.name = "VRStereo"
	_vr_stereo.add_to_group(&"stereo_view")
	add_child(_vr_stereo)
	_apply_vr_optics()
	_add_vr_lighting()
	vr_flight = VrFlight.new()
	vr_flight.name = "VRFlight"
	vr_flight.bird_species = bird_species
	vr_flight.mode = mode
	vr_flight.ble_host = vr_ble_host
	vr_flight.paused = true
	_vr_stereo.flight_viewport.add_child(vr_flight)
	_vr_stereo.set_eye_pose(vr_flight.eye_pose())
	_begin_vr_countdown()


func _set_vr_ble_active(active: bool) -> void:
	_publish_vr_state()
	if not active:
		vr_ble_host.stop()
		return
	var stored: Variant = _record.get_value("vr_ble", "pairing_code", -1)
	if not (stored is int) or stored < 0 or stored > 0xffff:
		stored = randi_range(0, 0xffff)
		_record.set_value("vr_ble", "pairing_code", stored)
		_save_record()
	vr_ble_host.start("WTFC-%04X" % stored)
	_show_vr_ble_status()


func _show_vr_ble_status() -> void:
	hud.set_vr_ble_status(vr_ble_host.pairing_code, vr_ble_host.status_text())


func _apply_vr_optics() -> void:
	if _vr_stereo == null:
		return
	_vr_stereo.ipd_mm = hud.vr_ipd_mm()
	_vr_stereo.distortion = hud.vr_distortion


func _center_vr_view() -> void:
	if vr_flight == null:
		return
	_vr_tracking.recenter()
	vr_flight.head_angles = _vr_tracking.angles
	_vr_stereo.set_eye_pose(vr_flight.eye_pose())


func _apply_vr_command(command: VrBleProtocol.HostCommand) -> void:
	match command.opcode:
		VrBleProtocol.CommandCode.CENTER:
			_center_vr_view()
		VrBleProtocol.CommandCode.SET_PAUSE:
			if vr_flight != null and command.parameter <= 1 and (command.parameter == 1) != _vr_menu_open():
				_toggle_vr_pause()
		VrBleProtocol.CommandCode.SET_IPD:
			hud.set_vr_ipd_mm(command.parameter)
		VrBleProtocol.CommandCode.SET_DISTORTION:
			if command.parameter <= VrStereo.LensDistortion.STANDARD:
				hud.set_vr_distortion(command.parameter as VrStereo.LensDistortion)
		VrBleProtocol.CommandCode.SET_SUBJECT:
			if command.parameter <= BirdVisual.NAMES.size():
				var species := command.parameter - 1
				hud.set_vr_bird_species(species)
				if vr_flight != null:
					vr_flight.change_subject(species)
					_vr_stereo.set_eye_pose(vr_flight.eye_pose())
		VrBleProtocol.CommandCode.SET_MODE:
			if command.parameter <= VrBleProtocol.FlightMode.REMOTE:
				var mode := command.parameter as VrBleProtocol.FlightMode
				hud.set_vr_mode(mode)
				if vr_flight != null:
					vr_flight.mode = mode
		VrBleProtocol.CommandCode.START:
			if hud.is_vr_overlay() and vr_flight == null:
				enter_vr_flight(hud.vr_bird_species(), hud.vr_mode())
		VrBleProtocol.CommandCode.RETURN_TO_SELECTION:
			if vr_flight != null:
				_leave_vr_flight("vr_select")
	_publish_vr_state(command.opcode == VrBleProtocol.CommandCode.REQUEST_STATE)


func _publish_vr_state(force := false) -> void:
	_vr_state.phase = VrBleProtocol.Phase.SELECTION if hud.is_vr_overlay() else VrBleProtocol.Phase.GARAGE
	_vr_state.subject = hud.vr_bird_species() + 1
	_vr_state.mode = hud.vr_mode()
	_vr_state.ipd_mm = roundi(hud.vr_ipd_mm())
	_vr_state.distortion = hud.vr_distortion
	_vr_state.countdown = ceili(_vr_center_remaining)
	_vr_state.flags = 0
	if vr_flight != null:
		_vr_state.subject = vr_flight.bird_species + 1
		_vr_state.mode = vr_flight.mode
		if _vr_center_remaining > 0.0:
			_vr_state.phase = VrBleProtocol.Phase.COUNTDOWN
		elif vr_flight.paused:
			_vr_state.phase = VrBleProtocol.Phase.PAUSE
		else:
			_vr_state.phase = VrBleProtocol.Phase.FLIGHT
			if vr_flight.mode == VrBleProtocol.FlightMode.REMOTE and vr_ble_host.remote_input_active():
				_vr_state.flags |= VrBleProtocol.STATE_REMOTE_INPUT
			if vr_flight.airspace_protection_active:
				_vr_state.flags |= VrBleProtocol.STATE_AIRSPACE_PROTECTION
		if _vr_tracking.has_motion:
			_vr_state.flags |= VrBleProtocol.STATE_HEAD_MOTION
	vr_ble_host.publish_state(_vr_state, force)


func _add_vr_lighting() -> void:
	var environment := _make_tour_environment()
	environment.ambient_light_color = ALDER_AMBIENT_COLOR
	environment.ambient_light_energy = 0.55
	environment.ambient_light_sky_contribution = 0.0
	environment.fog_light_color = ALDER_FOG_COLOR
	environment.fog_density = 0.0009
	var lighting := WorldEnvironment.new()
	lighting.environment = environment
	_vr_stereo.flight_viewport.add_child(lighting)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = ALDER_SUN_ROTATION
	sun.light_color = ALDER_SUN_COLOR
	sun.light_energy = ALDER_SUN_ENERGY
	_vr_stereo.flight_viewport.add_child(sun)


func _update_vr_flight(delta: float) -> void:
	if not _vr_menu_open():
		_vr_tracking.update(delta)
		if _vr_center_remaining > 0.0:
			_vr_center_remaining = maxf(0.0, _vr_center_remaining - delta)
			if _vr_center_remaining == 0.0:
				_vr_tracking.recenter()
				vr_flight.paused = false
			_vr_stereo.set_countdown(ceili(_vr_center_remaining))
		vr_flight.head_angles = _vr_tracking.angles
		_vr_stereo.set_eye_pose(vr_flight.eye_pose())
	audio.score.update_score(&"paused" if vr_flight.paused else &"drive", 0.16, delta)


func _toggle_vr_pause() -> void:
	if _vr_menu_open():
		_begin_vr_countdown()
		return
	vr_flight.paused = true
	_vr_center_remaining = 0.0
	_vr_stereo.set_countdown(0)
	hud.show_overlay("vr_pause")


func _begin_vr_countdown() -> void:
	_vr_center_remaining = VR_CENTER_SECONDS
	_vr_stereo.set_countdown(ceili(_vr_center_remaining))
	hud.show_overlay("vr_flight")


func _vr_menu_open() -> bool:
	return vr_flight.paused and _vr_center_remaining == 0.0


func _leave_vr_flight(overlay := "start") -> void:
	remove_child(_vr_stereo)
	_vr_stereo.queue_free()
	_vr_stereo = null
	vr_flight = null
	_vr_tracking = null
	_vr_center_remaining = 0.0
	get_viewport().disable_3d = false
	_return_to_garage(overlay)


func _set_road_active(active: bool, preserve_tune := false) -> void:
	if not active and grip_tune and not preserve_tune:
		grip_tune = false
		_enter_grid()
	track.visible = active
	track.process_mode = Node.PROCESS_MODE_INHERIT if active and not free_drive else Node.PROCESS_MODE_DISABLED
	car.visible = active
	car.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	set_physics_process(active)
	_set_course_light(active and _is_desert(), not active)


func _return_to_garage(overlay := "start") -> void:
	_set_road_active(true)
	car.set_taxi_occupied(false)
	hud.clear_metro_navigation()
	controls.sample(0.0)
	hud.set_opposite_bottom(controls.opposite_bottom)
	hud.show_overlay(overlay)
	camera.make_current()
	_update_camera(1.0)


func _selected_call() -> Array:
	var id: String = VEHICLE_IDS[vehicle_index]
	if _is_duty_shift():
		return SHIFT_CALL
	if _is_metro_duty():
		return METRO_JOBS[id].CALL
	return EXTRA_CALLS[id] if event_index == EXTRA_DUTY else CALLS[id]


func _change_relay_vehicle(truck: ArcadeCar) -> void:
	hud.set_driving_enabled(false)
	for pedal: StringName in [&"accelerate", &"accelerate_fast", &"accelerate_max", &"reverse", &"brake"]:
		Input.action_release(pedal)
	controls.sample(0.0)
	car.freeze = true
	car.set_controls(0.0, 0.0, 0.0)
	car.set_physics_process(false)
	car.show()
	car.reparent(duty)
	truck.reparent(self)
	_take_wheel(truck)
	car.freeze = false
	car.set_physics_process(true)
	splits.append(lap_time)
	_last_position = car.global_position
	_last_speed = 0.0
	_camera_initialized = false
	hud.set_driving_enabled(true)


func _record_section() -> String:
	assert(not free_drive and lesson == null)
	if duty != null:
		var map: String = "metro_city" if _is_metro_duty() else COURSE_IDS[course_index]
		return "dispatch/%s/%s/%s" % [map, VEHICLE_IDS[vehicle_index], _selected_call()[0]]
	var rule: String
	if coastal_trial != null:
		rule = "coastal_%s_1lap_v1" % ("fog" if coastal_fog else "clear")
	elif rail_crossing != null:
		rule = "railway_crossing_1lap_v1"
	elif event_index == THREE_LAP:
		rule = "time_trial_3lap_v1"
	elif event_index == REVERSE_TRIAL:
		rule = "time_trial_reverse_1lap_v1"
	elif event_index == 0 and items_enabled:
		rule = "tailwind_1lap_v1"
	else:
		rule = EVENT_IDS[event_index]
	var section := "%s/%s/%s" % [COURSE_IDS[course_index], VEHICLE_IDS[vehicle_index], rule]
	if _allows_rivals() and opponent_count > 0:
		section += "/%d_rivals_%s" % [opponent_count, "expert" if expert_opponents else "club"]
	if grip_tune:
		section += "/grip_v1"
	return section


func _physics_process(delta: float) -> void:
	if (running and not opponents.is_empty()) or (finished and _remaining_opponents > 0):
		_field_elapsed += delta
		var finisher := ""
		for rival in opponents:
			if rival.finish_time >= 0.0:
				continue
			rival.advance(track, delta, _field_elapsed, laps_required)
			if rival.finish_time >= 0.0:
				if tailwind != null:
					tailwind.remove_racer(rival)
				for racer in race_participants():
					if racer != rival:
						rival.add_collision_exception_with(racer)
				finisher = str(rival.name)
				_remaining_opponents -= 1
		if not finisher.is_empty() and running:
			hud.show_message("%s FINISHED" % finisher)
		_field_hud_in -= delta
		if _field_hud_in <= 0.0 or not finisher.is_empty():
			_field_hud_in = 0.2
			hud.set_standings(race_standings(), finished)
	if not running:
		return
	if _metro_crane != null:
		if _metro_crane.advance(delta):
			var station := _metro_crane.station_name.to_upper()
			_clear_metro_crane()
			_metro_crane_delivered = true
			car.freeze = false
			car.set_physics_process(true)
			_last_position = car.global_position
			_last_speed = 0.0
			_camera_initialized = false
			if car.damage >= 1.0:
				_wreck_elapsed = WRECK_PULLBACK_SECONDS
				_wreck_offset = Vector3.ZERO
			hud.set_driving_enabled(car.damage < 1.0)
			_sync_responder()
			hud.show_message("REPAIR BAY  ·  " + station)
		else:
			hud.set_metro_crane(false, MetroCraneRecovery.CAPTIONS[_metro_crane.phase])
		return
	if destination_trial != null and destination_trial.countdown > 0.0:
		destination_trial.countdown = maxf(0.0, destination_trial.countdown - delta)
		if destination_trial.countdown == 0.0:
			car.freeze = false
		return
	if _shift_wait > 0.0 and _repair_remaining == 0.0:
		_shift_wait = maxf(0.0, _shift_wait - delta)
		if _shift_wait == 0.0:
			_assign_next_shift_order()
	var working := duty != null and _shift_wait == 0.0 and _repair_remaining == 0.0
	if working:
		duty.throttle_input = maxf(controls.throttle, 0.0)
	if _wreck_elapsed >= 0.0 or _repair_remaining > 0.0 or (working and duty.locked) or (lesson != null and lesson.holds_car):
		car.set_controls(0.0, 0.0, 1.0)
	else:
		car.set_controls(controls.steering, controls.throttle * (duty.drive_factor if working else 1.0), controls.brake, controls.drive_tier, controls.device_active)
	if track is PortAlder:
		var travelled := Vector2(car.global_position.x - _last_position.x, car.global_position.z - _last_position.z).length()
		distance_driven += travelled
		if _repair_remaining > 0.0:
			_repair_remaining = maxf(0.0, _repair_remaining - delta)
			if is_zero_approx(_repair_remaining):
				_repair_remaining = 0.0
				car.repair_damage()
				if _wreck_elapsed >= 0.0:
					_wreck_elapsed = -1.0
					_camera_initialized = false
					hud.set_wreck_reset_visible(false)
				_metro_crane_delivered = false
				if track is MetroCity and (track as MetroCity).repair_navigation_active:
					(track as MetroCity).dismiss_repair_navigation(not _is_free_drive_shift())
				hud.set_free_drive_damage(car.damage)
				car.freeze = false
				hud.set_driving_enabled(true)
				hud.show_message("REPAIRED")
	if (not free_drive or destination_trial != null or duty != null) and lesson == null and _shift_wait == 0.0:
		lap_time += delta
	if tailwind != null:
		tailwind.advance(track, delta)
	var progress := 0.0 if track is PortAlder else track.progress_at(car.global_position)
	if rail_crossing != null:
		var previous := rail_crossing.phase
		rail_crossing.advance(delta, progress, car)
		if previous != rail_crossing.phase:
			match rail_crossing.phase:
				RailCrossing.Phase.WARNING: hud.show_message("RAIL CROSSING  /  PREPARE TO STOP", RailCrossing.WARNING_SECONDS)
				RailCrossing.Phase.PASSING: hud.show_message("TRAIN CROSSING  /  WAIT", RailCrossing.PASS_SECONDS)
				RailCrossing.Phase.CLEAR: hud.show_message("CROSSING CLEAR")
	if destination_trial != null:
		var stage := destination_trial.stage
		if car.damage >= 1.0 or car.position.y < -8.0:
			_finish_destination_trial("Vehicle wrecked" if car.damage >= 1.0 else "Off the course")
		elif destination_trial.advance(delta, lap_time, car, _last_position):
			_finish_destination_trial("")
		elif stage != destination_trial.stage:
			audio.play_cue("stamp")
	elif duty != null:
		if working:
			var previous_siren := duty.wants_siren
			var previous_stage := duty.stage
			var was_locked := duty.locked
			duty.advance(delta, car, controls.brake)
			_after_duty_action(previous_siren, previous_stage, was_locked)
	elif trial != null:
		var previous_stage := trial.stage
		trial.advance(car, controls)
		if trial.completed or not trial.failure.is_empty():
			if trial.completed:
				_record.set_value(trial.record_section, "summary", trial.summary)
				_record.set_value(trial.record_section, "measurements", trial.measurements)
				_record.set_value(trial.record_section, "elapsed_seconds", lap_time)
				_save_record()
			hud.set_duty_result(trial.title, lap_time, trial.work_label, trial.summary, "", false)
			hud.set_trial_result(trial.failure)
			_show_result(false)
		else:
			if previous_stage != trial.stage:
				audio.play_cue("stamp")
			_update_trial_hud()
	elif not free_drive and event_index == DRIFT_CHALLENGE:
		_advance_drift(delta, progress)
	elif lesson != null:
		_advance_lesson()
	elif not free_drive and not car.reverse_gear:
		_advance_race(delta, progress)
	if not running:
		return
	if _recording_lap != null:
		_recording_lap.record_tick(lap_time, car.global_transform)
	if _ghost_visual != null:
		_ghost_visual.global_transform = _playback_lap.pose_at(lap_time)
	_last_progress = progress
	_last_position = car.global_position
	var speed := car.speed_kph / 3.6
	_acceleration = lerpf(_acceleration, (speed - _last_speed) / delta, 1.0 - exp(-8.0 * delta))
	_last_speed = speed
	if car.global_position.y < -8.0:
		restart_run()


func _advance_drift(delta: float, progress: float) -> void:
	var failed := car.position.y < -8.0
	var slip := absf(car.slip_angle)
	if not failed and car.grounded and not car.obstacle_contact and not car.reverse_gear and car.speed_kph >= 30.0 and slip >= 0.15 and slip <= 0.8:
		var road := track.sample_transform(progress)
		var offset := (car.global_position - road.origin).dot(road.basis.x)
		var travel := car.global_position - _last_position
		if absf(offset) <= track.road_width * 0.5 and travel.dot(-road.basis.z) > 0.0 and car.linear_velocity.dot(-car.global_basis.z) > 0.0:
			var valid_step := minf(delta, DRIFT_DURATION - (lap_time - delta))
			drift_points += 100.0 * car.drift_strength * valid_step
			drift_seconds += valid_step
	var points := roundi(drift_points)
	var remaining := maxf(DRIFT_DURATION - lap_time, 0.0)
	hud.set_drift_progress(remaining, points, drift_seconds)
	if remaining > 0.000001 and not failed:
		return
	var best := int(_record.get_value(DRIFT_RECORD, "best_points", -1))
	var new_best := not failed and points > best
	if new_best:
		best = points
		_record.set_value(DRIFT_RECORD, "best_points", best)
		_record.set_value(DRIFT_RECORD, "valid_seconds", drift_seconds)
		_save_record()
	hud.set_drift_result(points, drift_seconds, failed, best, new_best)
	_show_result(new_best)


func _advance_lesson() -> void:
	var previous_step := lesson.step
	if lesson.failure.is_empty():
		lesson.advance(car, controls, _last_position, track)
	if not lesson.failure.is_empty() or lesson.step == DrivingLesson.Step.COMPLETE:
		hud.set_lesson_outcome(lesson.failure)
		_show_result(false)
	elif previous_step != lesson.step:
		if lesson.step == DrivingLesson.Step.TURN:
			car.reset_to(lesson.spawn)
			_camera_initialized = false
		_update_lesson_hud()


func _update_lesson_hud() -> void:
	hud.set_lesson_step(lesson.instruction(), lesson.step == DrivingLesson.Step.CALIBRATE)


func _advance_race(delta: float, progress: float) -> void:
	var step := fposmod(progress - _last_progress, track.track_length)
	var nearest := track.sample_transform(progress).origin
	var lateral := Vector2(car.global_position.x - nearest.x, car.global_position.z - nearest.z).length()
	if step > 0.0 and step < 25.0 and lateral < track.road_width * 0.5 + 2.0:
		if gates != null and _next_stamp < gates.offsets.size():
			var gate_step := fposmod(gates.offsets[_next_stamp] - _last_progress, track.track_length)
			if gate_step <= step:
				var crossing := _last_position.lerp(car.global_position, gate_step / step)
				var frame := track.sample_transform(gates.offsets[_next_stamp])
				var lane := (crossing - frame.origin).dot(frame.basis.x)
				var hit := absf(lane - gates.lane_centres[_next_stamp]) <= Gates.HALF_WIDTH
				gates.mark(_next_stamp, hit)
				_stamp_marks[_next_stamp] = hit
				_next_stamp += 1
				if hit:
					stamps += 1
				hud.show_message("STAMP %d  /  COLLECTED" % _next_stamp if hit else "MISSED STAMP  /  +5 s", 2.0)
				audio.play_cue("stamp" if hit else "miss")
				_update_race_hud()
		if event_index != THREE_LAP and splits.size() < 2:
			var split_offset := track.track_length * (splits.size() + 1) / 3.0
			var split_step := fposmod(split_offset - _last_progress, track.track_length)
			if split_step <= step:
				var crossing_time := lap_time - delta + delta * split_step / step
				var sector_time := crossing_time - _sector_start
				splits.append(sector_time)
				_sector_start = crossing_time
				var split_message := "SECTOR %d  /  %.2f s" % [splits.size(), sector_time]
				if event_index not in [CUP, HOT_SEAT] and not _is_postcard():
					var reference: Array = _record.get_value(_record_section(), "sector_seconds", [])
					if reference.size() == 3:
						split_message += "   /   %+.2f s VS BEST" % (sector_time - float(reference[splits.size() - 1]))
				hud.show_message(split_message, 2.0, true)
				audio.play_cue("split")
				_update_race_hud()
		if _next_checkpoint < track.checkpoint_offsets.size():
			if fposmod(track.checkpoint_offsets[_next_checkpoint] - _last_progress, track.track_length) <= step:
				_next_checkpoint += 1
				if track.reversed or coastal_trial != null:
					_update_race_hud()
			elif event_index == THREE_LAP and progress < _last_progress:
				_next_checkpoint = 0
		elif progress < _last_progress and (event_index == THREE_LAP or splits.size() == 2):
			var finish_fraction := (track.track_length - _last_progress) / step
			var crossing_time := lap_time - delta * (1.0 - finish_fraction)
			if completed_laps + 1 < laps_required:
				completed_laps += 1
				splits.append(crossing_time - _sector_start)
				_sector_start = crossing_time
				_next_checkpoint = 0
				hud.show_message("LAP %d   /   %s" % [completed_laps, hud.format_time(splits.back())], 2.0)
				audio.play_cue("split")
				_update_race_hud()
			else:
				lap_time = crossing_time
				if _ghost_visual != null:
					_ghost_visual.global_transform = _playback_lap.pose_at(lap_time)
				if _recording_lap != null:
					_recording_lap.record_tick(lap_time, car.global_transform, finish_fraction, true)
					previous_lap = _recording_lap
					_recording_lap = null
				_complete_lap()


func _update_race_hud() -> void:
	var has_stamp := gates != null and _next_stamp < gates.centres.size()
	var next_stamp := Vector2.ZERO
	if has_stamp:
		var point := gates.centres[_next_stamp]
		next_stamp = Vector2(point.x, point.z)
	if track.reversed or coastal_trial != null:
		var offset := track.checkpoint_offsets[_next_checkpoint] if _next_checkpoint < track.checkpoint_offsets.size() else 0.0
		var point := track.sample_transform(offset).origin
		next_stamp = Vector2(point.x, point.z)
	hud.set_race_progress(mini(splits.size() + 1, 3), stamps, gates != null, next_stamp, has_stamp or track.reversed or coastal_trial != null, lap if event_index == THREE_LAP else 0)
	if coastal_trial != null:
		hud.set_coastal_progress(_next_checkpoint, track.checkpoint_offsets.size())
	if event_index == CUP:
		hud.set_session_progress("STAGE %d / 2" % (course_index + 1))
	elif event_index == HOT_SEAT:
		hud.set_session_progress("PLAYER B" if _hot_seat_player_b else "PLAYER A")


func _update_trial_hud() -> void:
	hud.set_duty_progress(trial.objective, trial.detail, trial.work_label, trial.summary, trial.action_label if trial is FlagArena else "", trial.target_position)


func _update_duty_hud() -> void:
	var action := _free_drive_action() if free_drive else duty.action_label
	hud.set_duty_progress(duty.objective, duty.describe_detail(), duty.work_label, duty.quality_label, action, duty.target_position)


func _on_room_zone_entered(zone_name: String, visited_count: int, total_zones: int) -> void:
	if not running or not track is SunlitRoom:
		return
	var room := track as SunlitRoom
	if zone_name == "Sunlit Windowsill":
		audio.play_cue("split")
		hud.show_message("SUNLIT WINDOWSILL  ·  %d/%d ZONES  ·  %d/10 RELICS" % [visited_count, total_zones, room.relics_collected], 3.4)
	else:
		hud.show_message("%s  ·  %d / %d ZONES" % [zone_name.to_upper(), visited_count, total_zones], 2.2)


func _on_room_relic_collected(count: int, total: int, relic_name: String) -> void:
	if not running:
		return
	audio.play_cue("record" if count == total else "stamp")
	var caption := "ALL %d RELICS  ·  %s" % [total, relic_name.to_upper()] if count == total else "RELIC %d / %d  ·  %s" % [count, total, relic_name.to_upper()]
	hud.show_message(caption, 2.8)


func _port_exploration() -> bool:
	return free_drive and not _destination_trial_selected and hud.selected_free_drive_map == DrivingHud.Destination.PORT_ALDER


func _change_metro_navigation(cycle_destination: bool) -> void:
	if not running or not track is MetroCity or hud._overlay_kind != "hidden" or _metro_crane != null:
		return
	var city := track as MetroCity
	if city.repair_navigation_active:
		return
	if cycle_destination:
		if _is_free_drive_shift():
			return
		var target := city.cycle_mode_action()
		if city.active_service_mode == "bus" and not target.is_empty():
			hud.show_message(String(target.name).to_upper())
	else:
		city.toggle_route_assist()
	if free_drive and not _is_free_drive_shift():
		_update_metro_service(city, 0.0)
	_update_metro_navigation(city, 0.0)


func _can_request_metro_repair_navigation() -> bool:
	return not car.is_aircraft and car.damage >= REPAIR_NAVIGATION_DAMAGE


func _toggle_metro_repair_navigation() -> void:
	if not running or not free_drive or not track is MetroCity or hud._overlay_kind != "hidden" or _metro_crane != null:
		return
	var city := track as MetroCity
	if city.repair_navigation_active:
		city.dismiss_repair_navigation(not _is_free_drive_shift())
	elif _can_request_metro_repair_navigation():
		city.request_repair_navigation(car.global_position)
	_update_metro_navigation(city, 0.0)


func _can_request_metro_crane() -> bool:
	return not car.is_aircraft and car.damage >= CRANE_RECOVERY_DAMAGE and _repair_remaining == 0.0 and not _metro_crane_delivered \
		and (duty == null or _shift_wait > 0.0 or not duty.locked)


func _request_metro_crane() -> void:
	if not running or not free_drive or not track is MetroCity or hud._overlay_kind != "hidden" or _metro_crane != null or not _can_request_metro_crane():
		return
	var city := track as MetroCity
	var dispatch := city.crane_recovery_route(car.global_position)
	if dispatch.is_empty():
		return
	_metro_crane = MetroCraneRecovery.new()
	_metro_crane.name = "RecoveryCrane"
	city.add_child(_metro_crane)
	_metro_crane.setup(car, dispatch)
	city.guidance.set_route_visual(PackedVector2Array(), Color.WHITE, false)
	city.guidance.set_destination_marker(Vector2.ZERO, Color.WHITE, false)
	controls.clear_gamepad()
	_stop_driving_feedback()
	_sync_responder()
	hud.set_work_action("")
	hud.set_wreck_reset_visible(false)
	hud.set_driving_enabled(false)
	hud.set_metro_crane(false, MetroCraneRecovery.CAPTIONS[_metro_crane.phase])


func _clear_metro_crane() -> void:
	if _metro_crane != null:
		_metro_crane.release_car()
		_metro_crane.free()
		_metro_crane = null
	_metro_crane_delivered = false
	hud.set_metro_crane(false, "")


func _update_metro_service(city: MetroCity, delta: float) -> void:
	var service := city.step_service(car, delta)
	hud.set_metro_service_status(service.hud_status)
	if service.hud_status.is_empty():
		return
	if city.active_service_mode == "taxi":
		if service.has("picked_up"):
			audio.play_cue("split")
			hud.show_message("PASSENGER ABOARD  ·  " + String(service.destination_name).to_upper())
		elif service.has("earned_delta"):
			_show_taxi_payout(service)
		return
	if service.earned_delta > 0:
		audio.play_cue("stamp")
	if service.just_completed_stop:
		audio.play_cue("split")
		hud.show_message("PERFECT STOP · ALL ABOARD" if service.perfect_stop else "ALL ABOARD")
	if not service.rush_stop_name.is_empty():
		hud.show_message("RUSH HOUR · " + String(service.rush_stop_name).to_upper(), 2.0, false, true)


func _show_taxi_payout(service: Dictionary) -> void:
	var earned: int = service.earned_delta
	audio.play_cue("record" if earned >= 8 else "stamp")
	var detail := "LATE FARE"
	if not service.overtime:
		var parts := PackedStringArray(["$%d" % service.base_fare])
		if service.speed_tip > 0:
			var speed_label := "FAST" if service.speed_tip == 2 else "TIMELY"
			parts.append("$%d %s" % [service.speed_tip, speed_label])
		if service.smooth_tip > 0:
			parts.append("$%d SMOOTH" % service.smooth_tip)
		if service.streak_bonus > 0:
			parts.append("$%d STREAK" % service.streak_bonus)
		detail = " + ".join(parts)
	hud.show_message("+$%d  ·  %s" % [earned, detail])


func _update_metro_navigation(city: MetroCity, delta: float) -> void:
	var state := city.step_navigation(car.global_position, -car.global_basis.z, delta)
	var free_drive_shift := _is_free_drive_shift()
	state["repair_available"] = free_drive and _can_request_metro_repair_navigation()
	if free_drive_shift:
		state["mode_button_label"] = ""
	if _is_metro_duty() or free_drive_shift:
		hud.set_map_heading(-car.global_basis.z)
	hud.set_metro_navigation(state)
	if state.just_arrived:
		audio.play_cue("stamp")
		hud.show_message("ARRIVED  ·  " + state.target_name.to_upper(), 2.0, false, state.stop_names)


func _can_repair() -> bool:
	if duty != null and _shift_wait == 0.0 and duty.locked:
		return false
	if duty is MetroTowDuty and _shift_wait == 0.0 and duty.is_in_unload_bay(car.global_position):
		return false
	if car.is_aircraft or car.damage <= 0.0 or not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return false
	if track is MetroCity:
		return (track as MetroCity).encloses_repair_footprint(car.road_footprint())
	return car.damage < 1.0 and _port_exploration() and VEHICLE_IDS[vehicle_index] == "family_sedan" and PortLayout.REPAIR_BAY.encloses(car.road_footprint())


func _free_drive_action() -> String:
	if _metro_crane != null:
		return ""
	if _repair_remaining > 0.0:
		return "CANCEL  %.1fs" % _repair_remaining
	if _can_repair():
		return "REPAIR"
	if duty != null and _shift_wait == 0.0:
		return duty.action_label
	if track is MetroCity:
		var city := track as MetroCity
		if city.near_rail_entry(car.global_position):
			return "DRIVE METRO"
		if city.near_plaza_lookout(car.global_position):
			return "PANORAMA"
	if track is SunlitRoom and (track as SunlitRoom).near_lookout(car.global_position):
		return "PANORAMA"
	return ""


func _operate() -> void:
	if city_rail != null or _metro_crane != null:
		return
	if flight != null:
		match flight.phase:
			Flight.Phase.AIRBORNE: flight.request_landing()
			Flight.Phase.DRIVING: flight.request_takeoff()
		return
	if running and trial is FlagArena:
		trial.deliver(car)
		return
	if running and free_drive:
		if _repair_remaining > 0.0:
			_repair_remaining = 0.0
			car.freeze = false
			hud.set_driving_enabled(car.damage < 1.0)
			return
		if _can_repair():
			_repair_remaining = REPAIR_SECONDS
			car.freeze = true
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.speed_kph = 0.0
			car.set_controls(0.0, 0.0, 1.0)
			car.stop_slip_feedback()
			hud.set_driving_enabled(false)
			return
	if running and free_drive and (duty == null or _shift_wait > 0.0) and track is MetroCity:
		var city := track as MetroCity
		if city.near_rail_entry(car.global_position):
			if car.grounded and car.damage < 1.0 and car.linear_velocity.length() * 3.6 < 1.0:
				_enter_city_rail(city)
			else:
				hud.show_message("PARK TO BOARD")
		elif city.near_plaza_lookout(car.global_position):
			toggle_pause()
			hud.orbit_requested.emit(true)
			hud.show_message("METRO PLAZA  ·  FINANCIAL CORE", 3.6)
		return
	if running and free_drive and track is SunlitRoom:
		var room := track as SunlitRoom
		if room.near_lookout(car.global_position):
			toggle_pause()
			hud.orbit_requested.emit(true)
			hud.show_message("SUNLIT WINDOWSILL  ·  %d/%d ZONES  ·  %d/10 RELICS" % [room.visited_zones.size(), SunlitRoom.TOTAL_ZONES, room.relics_collected], 4.0)
		return
	if running and tailwind != null:
		tailwind.use(car)
		return
	if not running or duty == null or _shift_wait > 0.0:
		return
	var previous_siren := duty.wants_siren
	var previous_stage := duty.stage
	var was_locked := duty.locked
	duty.operate(car)
	_after_duty_action(previous_siren, previous_stage, was_locked)


func _after_duty_action(previous_siren: bool, previous_stage: int, was_locked: bool) -> void:
	if duty is HaulDuty and not duty.failure.is_empty():
		hud.set_duty_result(_selected_call()[1], lap_time, duty.work_label, duty.quality_label, "", false)
		hud.set_trial_result(duty.failure)
		_show_result(false)
		return
	if duty.completed:
		_complete_duty()
		return
	if was_locked != duty.locked:
		car.freeze = duty.locked
		if duty.locked:
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.speed_kph = 0.0
	if previous_siren != duty.wants_siren:
		siren_on = duty.wants_siren
	if previous_siren != duty.wants_siren or was_locked != duty.locked:
		_sync_responder()
	if previous_stage != duty.stage:
		audio.play_cue("stamp")
	_update_duty_hud()


func _honk() -> void:
	if not hud.can_honk():
		return
	audio.play_horn()
	if running and free_drive and track is MetroCity:
		var response := (track as MetroCity).handle_horn(car.global_position)
		if response.excited_count > 0:
			hud.show_message("TAXI!  ·  " + String(response.nearest_name).to_upper())


func _toggle_siren() -> void:
	if running and _metro_crane == null and RaceAudio.SIRENS.has(VEHICLE_IDS[vehicle_index]):
		siren_on = not siren_on
		_sync_responder()


func _sync_responder() -> void:
	var driving := running and city_rail == null and _metro_crane == null
	var active := driving and siren_on
	car.set_beacons(active)
	audio.set_responder_audio(VEHICLE_IDS[vehicle_index], active, driving and duty != null and _shift_wait == 0.0 and duty.pump_on)
	hud.set_responder_controls(_metro_crane == null and RaceAudio.SIRENS.has(VEHICLE_IDS[vehicle_index]), siren_on, siren_volume, siren_muted)


func _cycle_siren_volume() -> void:
	siren_volume = (roundi(siren_volume * 4.0) % 4 + 1) * 0.25
	_save_siren_mix()


func _toggle_siren_mute() -> void:
	siren_muted = not siren_muted
	_save_siren_mix()


func _save_siren_mix() -> void:
	_record.set_value("audio", "siren_volume", siren_volume)
	_record.set_value("audio", "siren_muted", siren_muted)
	_save_record()
	audio.set_siren_mix(siren_volume, siren_muted)
	_sync_responder()


func _duty_best_summary() -> String:
	if _is_duty_shift():
		return ""
	var section := _record_section()
	if not _record.has_section_key(section, "quality"):
		return "BEST   —"
	var quality := int(_record.get_value(section, "quality"))
	var clock := hud.format_time(float(_record.get_value(section, "elapsed_seconds")))
	var metric := duty.describe_quality(quality / duty.quality_scale())
	return "BEST   %s   /   %s" % [metric, clock]


func _update_flight_hud(on_road: bool) -> void:
	var status := ""
	if not flight.crashed:
		match flight.phase:
			Flight.Phase.LANDING: status = "LANDING"
			Flight.Phase.TAKEOFF: status = "TAKEOFF"
	hud.set_opposite_bottom(flight.opposite_bottom)
	hud.set_flight_readout(
		car.speed_kph if on_road else flight.altitude(), on_road, status,
		car.damage if flight.vehicle != null else 0.0,
		flight.vehicle != null and not flight.paused and not flight.crashed
	)
	var landing_available := flight.can_land()
	var action := "LANDING" if landing_available else flight.takeoff_label()
	hud.set_flight_action(action, landing_available or flight.can_takeoff(), landing_available)
	hud.set_flight_attack(flight.attack_label())


func _process(delta: float) -> void:
	vr_ble_host.poll()
	if vr_flight != null:
		_update_vr_flight(delta)
		_publish_vr_state()
		return
	if hud.is_vr_overlay():
		_publish_vr_state()
	if _replay_subject != null:
		if _replay_playing:
			_set_replay_time(_replay_time + delta)
		return
	if city_rail != null:
		if not city_rail.paused:
			(track as MetroCity).update_city(city_rail.camera.global_position, delta)
		audio.soundscape.update_destination(&"" if city_rail.paused else &"metro_city", delta)
		return
	if flight != null:
		var active := not flight.paused and not flight.crashed
		var on_road := active and flight.uses_road_controls()
		if not flight.paused and flight.world is MetroCity:
			var player_pos := flight.vehicle.global_position if flight.uses_road_controls() else flight.plane.global_position
			(flight.world as MetroCity).update_city(player_pos, delta)
		_update_flight_hud(on_road)
		var speed_kph := car.speed_kph if on_road else flight.airspeed * 3.6
		var load := car.engine_load if on_road else 0.55
		var drift := car.drift_strength if on_road else 0.0
		audio.update_vehicle_effects(car, on_road, delta)
		audio.update_car(speed_kph, load, drift, active, delta, flight.vehicle != null)
		audio.score.update_score(&"paused" if flight.paused else &"drive", smoothstep(28.0, 100.0, speed_kph), delta)
		return
	controls.sample(delta, _uses_road_gamepad())
	hud.set_opposite_bottom(controls.opposite_bottom)
	hud.update_steering_preview(controls)
	_phase += delta
	var roughness := _road_roughness()
	_update_camera(delta, roughness)
	audio.update_vehicle_effects(car, running, delta)
	audio.update_car(car.speed_kph, car.engine_load, car.drift_strength, running, delta, car.damage < 1.0, roughness)
	var music_context := &"garage"
	var destination := &""
	if running:
		music_context = &"drive"
		hud.update_state(car.speed_kph, lap, lap_time, best_lap, car.drift_strength, car.global_position)
		if track is MetroCity:
			var city := track as MetroCity
			city.update_city(car.global_position, delta)
			if _is_metro_duty():
				destination = &"metro_city"
				_update_metro_navigation(city, delta)
		if free_drive:
			destination = DESTINATION_SOUNDS[hud.selected_free_drive_map]
			_update_free_drive_hud()
			if track is MetroCity:
				var city := track as MetroCity
				if _metro_crane == null:
					if not _is_free_drive_shift():
						_update_metro_service(city, delta)
					_update_metro_navigation(city, delta)
					if _metro_crane_delivered and not city.encloses_repair_footprint(car.road_footprint()):
						_metro_crane_delivered = false
					hud.set_metro_crane(_can_request_metro_crane(), "")
			elif track is SunlitRoom:
				(track as SunlitRoom).update_exploration(car.global_position)
			elif _port_exploration():
				_update_market_radio(delta)
			hud.set_work_action(_free_drive_action())
	elif _started and not finished:
		music_context = &"paused"
	audio.score.update_score(music_context, smoothstep(28.0, 100.0, car.speed_kph), delta)
	audio.soundscape.update_destination(destination, delta)


func _road_roughness() -> float:
	if not running or track is PortAlder or not car.grounded:
		return 0.0
	var center := track.sample_transform(_last_progress).origin
	var lateral := Vector2(car.global_position.x - center.x, car.global_position.z - center.z).length()
	var shoulder := track.road_width * 0.5
	var overlap := smoothstep(shoulder - 0.9, shoulder, lateral) * (1.0 - smoothstep(shoulder + 0.6, shoulder + 1.8, lateral))
	return overlap * smoothstep(15.0, 95.0, car.speed_kph)


func _update_camera(delta: float, roughness: float = 0.0) -> void:
	if hud.orbit.visible:
		hud.orbit.place_camera(camera, car, controls.visual_roll)
		return
	if _metro_crane != null:
		var length := car.global_position.distance_to(_metro_crane.global_position)
		var subject := car.global_position.lerp(_metro_crane.global_position, minf(0.46, 7.0 / maxf(1.0, length))) + Vector3.UP * 1.6
		var rear := -_metro_crane.global_basis.z * (5.0 + minf(length * 0.15, 2.0))
		var side := _metro_crane.global_basis.x * (7.5 + minf(length * 0.13, 2.6))
		var eye := _clear_camera_position(subject, subject + rear + side + Vector3.UP * 4.4)
		if eye.distance_squared_to(subject) < 45.0:
			var opposite := _clear_camera_position(subject, subject + rear - side + Vector3.UP * 4.4)
			if opposite.distance_squared_to(subject) > eye.distance_squared_to(subject):
				eye = opposite
		camera.global_position = camera.global_position.lerp(eye, 1.0 - exp(-7.0 * delta))
		camera.fov = lerpf(camera.fov, 62.0 + _fov_offset, 1.0 - exp(-7.0 * delta))
		camera.look_at(subject)
		if controls.opposite_bottom:
			camera.rotate_object_local(Vector3.BACK, PI)
		car.visible = true
		return
	if _wreck_elapsed >= 0.0:
		_update_wreck_camera(delta if running else 0.0)
		return
	var forward := -car.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var tall := vehicle_index == 3 or vehicle_index == 4
	if not running:
		var subject := car.global_position + Vector3.UP * ((0.68 if tall else 0.32) * car.chase_scale)
		var eye := subject + (right * 4.45 + forward * 5.65 + Vector3.UP * 0.97) * car.chase_scale
		if tall:
			eye = subject + right * 5.85 + forward * 6.05 + Vector3.UP * 1.46
		if duty != null and _started and not track is PortAlder:
			var road := track.sample_transform(track.progress_at(car.global_position)).basis
			eye = subject - road.x * 5.5 - road.z * 5.0 + Vector3.UP * 3.6
		var viewport := get_viewport().get_visible_rect().size
		eye = subject + (eye - subject) * maxf(1.0, 1.85 * viewport.y / viewport.x)
		var screen_right := (subject - eye).normalized().cross(Vector3.UP).normalized()
		camera.fov = 43.0
		var framing := 0.355 * viewport.x / viewport.y * eye.distance_to(subject) * tan(deg_to_rad(camera.fov * 0.5))
		camera.global_position = eye
		camera.look_at(subject - screen_right * framing, Vector3.UP)
		camera.rotate_object_local(Vector3.BACK, controls.visual_roll)
		car.visible = true
		_camera_initialized = false
		return
	var speed_ratio := clampf(car.speed_kph / 145.0, 0.0, 1.0)
	var road_forward := -car.global_basis.z if track is PortAlder else forward
	var target_position: Vector3
	var look_target: Vector3
	if camera_mode == 0:
		target_position = car.global_transform * car.cockpit_eye
		look_target = target_position + road_forward * 30.0 + Vector3.DOWN * 0.8
	else:
		var travel := car.linear_velocity.slide(Vector3.UP)
		var chase_forward := forward
		if travel.length_squared() > 16.0:
			chase_forward = forward.lerp(travel.normalized(), 0.28 * _motion_scale).normalized()
		chase_forward = chase_forward * road_forward.slide(Vector3.UP).length() + Vector3.UP * road_forward.y
		target_position = car.global_position - chase_forward * ((8.1 if tall else 6.55) * car.chase_scale + speed_ratio * 0.8) + Vector3.UP * ((4.0 if tall else 3.05) * car.chase_scale)
		look_target = car.global_position + road_forward * 6.3 + Vector3.UP * 0.64 * car.chase_scale
	var side_motion := right * (sin(_phase * 27.0) * 0.025 + clampf(car.slip_angle, -0.65, 0.65) * 0.30) * car.drift_strength
	var road_motion := Vector3.UP * sin(_phase * 65.0) * roughness * 0.040
	var acceleration_motion := -forward * clampf(_acceleration * 0.016, -0.20, 0.15)
	_impact_offset = _impact_offset.lerp(Vector3.ZERO, 1.0 - exp(-28.0 * delta))
	if _impact_offset.length_squared() < 0.000004:
		_impact_offset = Vector3.ZERO
	_impact_strength = move_toward(_impact_strength, 0.0, delta * 4.5)
	hud.set_impact_feedback(_impact_strength * _effect_intensity, clampf(-_impact_offset.dot(right) / 0.10, -1.0, 1.0))
	target_position += (side_motion + road_motion + acceleration_motion) * _motion_scale
	if not _camera_initialized or camera_mode == 0:
		_camera_base = target_position
	else:
		_camera_base = _camera_base.lerp(target_position, 1.0 - exp(-12.0 * delta))
	camera.global_position = _camera_base + _impact_offset * _motion_scale
	if track is PortAlder and camera_mode == 1:
		var camera_anchor := car.global_position + Vector3.UP * ((1.45 if tall else 0.9) * car.chase_scale)
		camera.global_position = _clear_camera_position(camera_anchor, camera.global_position)
	camera.look_at(look_target, Vector3.UP)
	camera.rotate_object_local(Vector3.BACK, controls.visual_roll)
	var target_fov := (72.0 if camera_mode == 0 else 63.0) + _fov_offset + speed_ratio * 10.0 * _motion_scale
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-5.0 * delta)) if _camera_initialized else target_fov
	_camera_initialized = true
	car.visible = camera_mode != 0


func _clear_camera_position(subject: Vector3, eye: Vector3) -> Vector3:
	var sight := PhysicsRayQueryParameters3D.create(subject, eye)
	sight.exclude = [car.get_rid()]
	var obstruction := get_world_3d().direct_space_state.intersect_ray(sight)
	if obstruction.is_empty():
		return eye
	return obstruction.position + obstruction.normal * 0.3


func _choose_wreck_offset(subject: Vector3) -> Vector3:
	var outward := _wreck_normal.slide(Vector3.UP).normalized()
	if outward.is_zero_approx():
		outward = car.global_basis.z.slide(Vector3.UP).normalized()
	var side := Vector3.UP.cross(outward)
	var struck_flank := side.dot(car.wreck_corner_direction)
	if struck_flank < -0.001 or (absf(struck_flank) <= 0.001 and side.dot(_wreck_entry_pose.origin - subject) < 0.0):
		side = -side
	var sides := [side - outward * 0.48, side + outward * 0.55, -side - outward * 0.48, -side + outward * 0.55, outward]
	var best_offset := Vector3.ZERO
	var best_clearance := -1.0
	for heading: Vector3 in sides:
		var offset := (heading.normalized() * 10.0 + Vector3.UP * 3.7) * car.chase_scale
		var eye := _clear_camera_position(subject, subject + offset)
		if eye.is_equal_approx(subject + offset):
			return offset
		var clearance := subject.distance_squared_to(eye)
		if clearance > best_clearance:
			best_offset = offset
			best_clearance = clearance
	return best_offset


func _update_wreck_camera(delta: float) -> void:
	var subject := car.global_position + Vector3.UP * 0.65 * car.chase_scale
	if _wreck_offset.is_zero_approx():
		_wreck_offset = _choose_wreck_offset(subject)
	_wreck_elapsed = minf(_wreck_elapsed + delta, WRECK_PULLBACK_SECONDS)
	hud.set_wreck_reset_visible(_wreck_elapsed >= WRECK_PULLBACK_SECONDS and _repair_remaining == 0.0)
	var blend := smoothstep(0.0, WRECK_PULLBACK_SECONDS, _wreck_elapsed)
	var eye := _wreck_entry_pose.origin.lerp(subject + _wreck_offset, blend)
	eye = _clear_camera_position(subject, eye)
	var look := subject - eye
	if look.slide(Vector3.UP).is_zero_approx():
		look = -_wreck_offset
	var facing := Basis.looking_at(look, Vector3.UP)
	if controls.opposite_bottom:
		facing = facing * Basis(Vector3.BACK, PI)
	camera.global_transform = Transform3D(_wreck_entry_pose.basis.slerp(facing, smoothstep(0.0, 0.8, blend)), eye)
	camera.fov = lerpf(_wreck_entry_fov, 52.0 + _fov_offset, blend)
	car.visible = camera_mode != 0 or blend >= 0.5 or eye.distance_to(subject) > 1.8 * car.chase_scale


func _is_postcard() -> bool:
	return not free_drive and event_index in [POSTCARD_EDITOR, SEEDED_POSTCARD]


func _start_postcard_attempt() -> void:
	_prepare_attempt()
	gates = Gates.new()
	track.add_child(gates)
	gates.setup(track, postcard.seed_map.placements if event_index == SEEDED_POSTCARD else postcard.placements)
	_update_race_hud()
	start_run()


func start_run() -> void:
	if event_index == LOCAL_RACE and not free_drive:
		_enter_local_room()
		return
	if running or finished:
		return
	if not free_drive and event_index == CUP and course_index == 1 and not _record.has_section(CUP_PROGRESS):
		_store_cup_progress()
	if _is_postcard() and gates == null:
		postcard.open(track, event_index == SEEDED_POSTCARD)
		return
	car.freeze = _metro_crane != null or _repair_remaining > 0.0 or (duty != null and _shift_wait == 0.0 and duty.locked) or (destination_trial != null and destination_trial.countdown > 0.0)
	if track is PortAlder:
		track.process_mode = Node.PROCESS_MODE_INHERIT
	if _started:
		car.linear_velocity = _paused_velocity
		car.angular_velocity = _paused_angular_velocity
		_last_speed = _paused_velocity.length()
		_acceleration = 0.0
	elif duty != null:
		siren_on = duty.wants_siren
	if duty != null and _shift_wait == 0.0:
		duty.process_mode = Node.PROCESS_MODE_INHERIT
		if duty is FleetDuty:
			duty.pause_tool(false)
	if not _started and _ghost_eligible():
		_recording_lap = LapTrace.new(COURSE_IDS[course_index], VEHICLE_IDS[vehicle_index], EVENT_IDS[event_index], car.global_transform)
		match ghost_target:
			GhostTarget.PREVIOUS: _playback_lap = previous_lap
			GhostTarget.BEST: _playback_lap = best_trace
			GhostTarget.OFF: _playback_lap = null
		if _playback_lap != null:
			_ghost_visual = car.create_ghost_visual()
			add_child(_ghost_visual)
			_ghost_visual.global_transform = _playback_lap.pose_at(0.0)
	if not _started and items_enabled and not free_drive and event_index == 0:
		tailwind = Tailwind.new()
		track.add_child(tailwind)
		tailwind.setup(track, race_participants())
		tailwind.slot_changed.connect(_tailwind_changed)
		_tailwind_changed(car)
	if not _started and free_drive and track is MetroCity and not _is_free_drive_shift():
		(track as MetroCity).configure_vehicle(VEHICLE_IDS[vehicle_index])
	_started = true
	running = true
	audio.market_radio.stream_paused = false
	car.set_physics_process(_metro_crane == null)
	for rival in opponents:
		rival.set_racing(true)
	hud.show_overlay("hidden")
	hud.set_driving_enabled(_metro_crane == null and _wreck_elapsed < 0.0 and _repair_remaining == 0.0)
	if lesson != null:
		_update_lesson_hud()
	_sync_responder()
	hud.update_state(car.speed_kph, lap, lap_time, best_lap, car.drift_strength, car.global_position)
	if track is MetroCity and _metro_crane == null:
		var city := track as MetroCity
		if free_drive and not _is_free_drive_shift():
			_update_metro_service(city, 0.0)
		_update_metro_navigation(city, 0.0)


func toggle_pause() -> void:
	if vr_flight != null:
		_toggle_vr_pause()
		return
	if city_rail != null:
		city_rail.set_paused(not city_rail.paused)
		return
	if flight != null:
		flight.set_paused(not flight.paused)
		if flight.paused:
			audio.reset_vehicle_effects()
		hud.show_overlay("flight_pause" if flight.paused else "flight")
		_update_flight_hud(not flight.paused and not flight.crashed and flight.uses_road_controls())
		return
	if not _started or finished:
		return
	if not running:
		start_run()
		return
	for rival in opponents:
		rival.set_racing(false)
	var parked_pose := car.global_transform
	_paused_velocity = car.linear_velocity
	_paused_angular_velocity = car.angular_velocity
	running = false
	audio.market_radio.stream_paused = true
	if track is PortAlder:
		track.process_mode = Node.PROCESS_MODE_DISABLED
	if duty != null:
		if duty is FleetDuty:
			duty.pause_tool(true)
		duty.process_mode = Node.PROCESS_MODE_DISABLED
	_sync_responder()
	car.freeze = true
	PhysicsServer3D.body_set_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, parked_pose)
	car.set_physics_process(false)
	_stop_driving_feedback()
	audio.score.update_score(&"paused", 0.0, 0.0)
	audio.soundscape.update_destination(&"", 0.0)
	hud.set_driving_enabled(false)
	hud.show_overlay("pause")
	controls.clear_gamepad()
	car.set_controls(0.0, 0.0, 0.0)


func restart_run() -> void:
	if city_rail != null:
		city_rail._restart()
		return
	if _is_postcard() and flight == null:
		_start_postcard_attempt()
		return
	if flight != null:
		hud.set_driving_enabled(false)
		flight.restart(true)
		audio.reset_vehicle_effects()
		hud.show_overlay("flight")
		_update_flight_hud(flight.uses_road_controls())
		return
	if not free_drive and event_index == HOT_SEAT and finished:
		_hot_seat_player_b = false
		_hot_seat_first_seconds = 0.0
		_release_hot_seat_input()
	_prepare_attempt()
	start_run()


func switch_view() -> void:
	if _wreck_elapsed >= 0.0 or _metro_crane != null:
		return
	_view_chosen = true
	camera_mode = 1 - camera_mode
	_camera_initialized = false
	hud.set_view_label("FIRST PERSON" if camera_mode == 0 else "CHASE CAM")


func _calibrate() -> void:
	if flight != null:
		flight.calibrate()
		return
	controls.calibrate()
	if lesson != null:
		if running:
			lesson.calibrate()
			_update_lesson_hud()
	else:
		hud.show_message("WHEEL CENTRED")


func _toggle_motion() -> void:
	_driving_preferences.adjust(&"camera_motion", 1 if is_zero_approx(_motion_scale) else -1)
	_commit_driving_preferences()


func _apply_driving_preferences() -> void:
	var values := _driving_preferences.values
	var previous_zh := AppLocale.is_zh()
	AppLocale.set_mode(values[&"language"])
	controls.steering_sensitivity = values[&"steering_sensitivity"] / 100.0
	controls.steering_deadzone = deg_to_rad(values[&"steering_deadzone"])
	_motion_scale = values[&"camera_motion"] / 100.0
	_fov_offset = float(values[&"field_of_view"])
	_effect_intensity = values[&"effect_intensity"] / 100.0
	car.set_effect_intensity(_effect_intensity)
	if track is PortAlder:
		track.crash_effect_intensity = _effect_intensity
	if flight != null:
		flight.motion_scale = _motion_scale
		flight.effect_intensity = _effect_intensity
		flight.world.crash_effect_intensity = _effect_intensity
	RaceAudio.set_volume(values[&"audio_volume"] / 100.0)
	audio.score.configure(values[&"music_volume"] / 100.0, values[&"dynamic_music"] > 0)
	hud.set_preferences(_driving_preferences)
	hud.refresh_language()
	if previous_zh != AppLocale.is_zh() and not _started and railway == null and flight == null and track != null:
		_enter_grid()


func _save_driving_preferences(preferences: DrivingPreferences) -> void:
	_driving_preferences.values.assign(preferences.values)
	_commit_driving_preferences()


func _commit_driving_preferences() -> void:
	_apply_driving_preferences()
	_driving_preferences.store_in(_record)
	_save_record()


func _cycle_paint() -> void:
	var paint_count := PAINTS.size() if vehicle_index == ArcadeCar.OFFROAD_PICKUP else 4
	_paint_indices[vehicle_index] = (_paint_indices[vehicle_index] + 1) % paint_count
	if vehicle_index == 0 and _active_paint_pack != null:
		_disable_paint_pack()
	else:
		_apply_player_paint()
	_record.set_value("paint", VEHICLE_IDS[vehicle_index], _paint_indices[vehicle_index])
	_save_record()
	hud.show_message("PAINT  /  " + PAINT_NAMES[_paint_indices[vehicle_index]])


func _apply_player_paint() -> void:
	var id: String = VEHICLE_IDS[vehicle_index]
	var pack := _preview_paint_pack if _preview_paint_pack != null else _active_paint_pack
	var custom := pack != null and pack.vehicle == id
	var paint: int = _paint_indices[vehicle_index]
	car.set_paint(pack.color if custom else PAINTS[paint])
	hud.set_finish("LOCAL PACK" if custom else PAINT_NAMES[paint], bool(_record.get_value("exterior", id, false)))


func _import_paint_pack(path: String) -> void:
	var file := path.simplify_path()
	var result: Variant = LocalPaintPack.read(file, VEHICLE_IDS[0])
	if result is String:
		hud.set_paint_pack_error(result)
		return
	var pack: LocalPaintPack = result
	if _paint_pack_files.has(pack.id) and _paint_pack_files[pack.id] != file:
		hud.set_paint_pack_error("Duplicate pack ID: %s." % pack.id)
		return
	_paint_pack_files[pack.id] = file
	_preview_paint_pack = pack
	_apply_player_paint()
	hud.set_paint_pack(_preview_paint_pack, _active_paint_pack)


func _enable_paint_pack() -> void:
	_active_paint_pack = _preview_paint_pack
	_close_paint_preview()


func _disable_paint_pack() -> void:
	_active_paint_pack = null
	_close_paint_preview()


func _close_paint_preview() -> void:
	_preview_paint_pack = null
	_apply_player_paint()
	hud.set_paint_pack(_active_paint_pack, _active_paint_pack)


func _cycle_exterior() -> void:
	var id: String = VEHICLE_IDS[vehicle_index]
	var fitted := not bool(_record.get_value("exterior", id, false))
	car.set_exterior(fitted)
	_record.set_value("exterior", id, fitted)
	_save_record()
	_apply_player_paint()


func _on_free_drive_impact(target: PhysicsBody3D, strength: float, normal: Vector3) -> void:
	if not running or city_rail != null:
		return
	var effective_strength := strength
	if track is SunlitRoom and target.is_in_group(&"driving_terrain") and normal.y > 0.7:
		effective_strength *= 0.25
	if free_drive and track is MetroCity:
		var service := (track as MetroCity).register_player_impact(effective_strength)
		if service.get("rough_bump", false):
			hud.show_message("HOLD ON!  ·  ROUGH BUMP")
		elif service.get("rough_ride", false):
			hud.show_message("CAREFUL!  ·  ROUGH RIDE")
	var previous_damage := car.damage
	var contact := car._impact_contact
	car.resolve_free_drive_impact(effective_strength, target, normal)
	if track is PortAlder and not target.has_method(&"apply_crash_impact") and effective_strength / car.mass >= 2.6 and contact.is_finite():
		(track as PortAlder).spawn_impact_feedback(contact, normal, car.damage >= 1.0)
	var cue_name := String(car._impact_cue)
	if cue_name.ends_with("_break") or car._impact_cue == &"wall_collapse":
		_apply_impact_kick(normal, 0.24)
		_impact_strength = maxf(_impact_strength, 0.85)
	if car.damage > previous_damage:
		hud.set_free_drive_damage(car.damage)
		if car.damage >= 1.0:
			_wreck_elapsed = 0.0
			_wreck_entry_pose = camera.global_transform
			_wreck_entry_fov = camera.fov
			_wreck_normal = normal
			_wreck_offset = Vector3.ZERO
			_stop_driving_feedback()
			hud.set_driving_enabled(false)
			hud.set_wreck_reset_visible(false)


func _on_collision(impact: float, direction: Vector3) -> void:
	if not running or impact < 0.7:
		return
	_apply_impact_kick(direction, clampf(impact * 0.020, 0.03, 0.24))
	_impact_strength = maxf(_impact_strength, clampf(impact / 12.0, 0.0, 1.0))
	if absf(direction.y) < 0.6:
		if duty != null and _shift_wait == 0.0:
			duty.register_impact(impact)
		elif lesson != null:
			lesson.failure = "COLLISION"


func _apply_impact_kick(direction: Vector3, amount: float) -> void:
	var axis := direction.normalized() if direction.length_squared() > 0.0001 else car.global_basis.z
	if _impact_offset.length() < amount:
		_impact_offset = axis * amount
	else:
		_impact_offset = (_impact_offset + axis * amount * 0.35).limit_length(0.32)


func _stop_driving_feedback() -> void:
	_impact_offset = Vector3.ZERO
	_impact_strength = 0.0
	hud.set_impact_feedback(0.0, 0.0)
	car.stop_slip_feedback()
	audio.stop_driving_feedback()


func _finish_destination_trial(failure: String) -> void:
	var new_record := failure.is_empty() and (best_lap <= 0.0 or lap_time < best_lap)
	var sectors := destination_trial.sector_times
	if not failure.is_empty():
		destination_trial.stage = 0
		destination_trial.hold = 0.0
		sectors.clear()
	elif not sectors.is_empty():
		sectors.append(lap_time - sectors[0] - sectors[1])
	if new_record:
		best_lap = lap_time
		_record.set_value(_destination_section(), "best_seconds", lap_time)
		if not sectors.is_empty():
			_record.set_value(_destination_section(), "sector_seconds", sectors)
		_save_record()
	hud.set_destination_result(lap_time, best_lap, sectors, failure, new_record, destination_trial.stage, destination_trial.gates.size())
	_show_result(new_record)


func _complete_lap() -> void:
	completed_laps += 1
	splits.append(lap_time - _sector_start)
	score_time = lap_time + ((gates.offsets.size() - stamps) * MISS_PENALTY if gates != null else 0.0)
	if event_index == CUP:
		_complete_cup_stage()
		return
	if event_index == HOT_SEAT:
		_complete_hot_seat_turn()
		return
	var new_record := not _is_postcard() and (best_lap <= 0.0 or score_time < best_lap)
	if new_record:
		best_lap = score_time
		var section := _record_section()
		_record.set_value(section, "best_lap_seconds", score_time)
		_record.set_value(section, "raw_seconds", lap_time)
		_record.set_value(section, "lap_seconds" if event_index == THREE_LAP else "sector_seconds", splits.duplicate())
		_record.set_value(section, "stamps", stamps)
		_save_record()
		if _ghost_eligible() and previous_lap != null:
			var error := previous_lap.save_best(_best_trace_path())
			if error == OK:
				best_trace = previous_lap
			else:
				best_trace = null
				push_warning("Could not save best lap ghost: %s" % error_string(error))
	hud.set_stamp_marks(_stamp_marks)
	hud.set_result(lap_time, best_lap, splits, stamps, gates != null, new_record, score_time)
	if _can_tune_pickup():
		hud.set_tune_result(grip_tune)
	if event_index == THREE_LAP or not opponents.is_empty():
		for rival in opponents:
			rival.add_collision_exception_with(car)
		hud.set_standings(race_standings(), true)
	_show_result(new_record)


func _complete_cup_stage() -> void:
	var new_best := false
	if course_index == 1:
		var previous_best := _cup_best()
		var total := _cup_first_seconds + lap_time
		new_best = previous_best <= 0.0 or total < previous_best
		if new_best:
			var section := CUP_RECORD % VEHICLE_IDS[vehicle_index]
			_record.set_value(section, "best_total_seconds", total)
			_record.set_value(section, "stage_seconds", [_cup_first_seconds, lap_time])
		_record.erase_section(CUP_PROGRESS)
		_save_record()
	hud.set_cup_result(COURSE_NAMES, _cup_first_seconds, lap_time, _cup_best(), new_best)
	_show_result(new_best)


func _complete_hot_seat_turn() -> void:
	if _hot_seat_player_b:
		hud.set_hot_seat_result(_hot_seat_first_seconds, lap_time)
	else:
		_hot_seat_first_seconds = lap_time
		hud.set_hot_seat_handoff()
	_show_result(false)
	_release_hot_seat_input()


func _release_hot_seat_input() -> void:
	_hot_seat_echo_blocked.assign(DRIVE_ACTIONS)
	for action in DRIVE_ACTIONS:
		Input.action_release(action)
	controls.sample(0.0)


func _complete_duty() -> void:
	if _is_duty_shift():
		_shift_jobs_completed += 1
		_shift_wait = _shift_random.randf_range(3.0, 6.0)
		duty.process_mode = Node.PROCESS_MODE_DISABLED
		if duty is FleetDuty:
			duty.stop_tool()
		car.set_work_pose(0.0)
		car.freeze = false
		siren_on = false
		if track is MetroCity:
			(track as MetroCity).clear_activity_destination(false)
		hud.set_duty_progress("Waiting for dispatch", "%s  ·  %d" % [AppLocale.t("Completed jobs"), _shift_jobs_completed],
			duty.work_label, duty.quality_label, "", Vector3.ZERO, false)
		_sync_responder()
		audio.play_cue("finish")
		return
	var relay := duty is WorksDuty and event_index == EXTRA_DUTY
	if relay:
		splits.append(lap_time - splits[0])
	var section := _record_section()
	var quality := roundi(duty.quality * duty.quality_scale())
	var best_quality := int(_record.get_value(section, "quality", -1))
	var new_record := best_quality < 0 or quality < best_quality or (quality == best_quality and lap_time < float(_record.get_value(section, "elapsed_seconds")))
	if new_record:
		_record.set_value(section, "quality", quality)
		_record.set_value(section, "elapsed_seconds", lap_time)
		if relay:
			_record.set_value(section, "leg_seconds", splits.duplicate())
		_save_record()
	duty.process_mode = Node.PROCESS_MODE_DISABLED
	if duty is FleetDuty:
		duty.stop_tool()
	var best := _duty_best_summary()
	hud.set_duty_result(_selected_call()[1], lap_time, duty.work_label, duty.quality_label, best.trim_prefix("BEST   ") if new_record else best, new_record)
	if relay:
		hud.set_relay_splits(splits, duty.quality_label)
	_show_result(new_record)


func _assign_next_shift_order() -> void:
	var previous_seed := duty.shift_seed
	track.remove_child(duty)
	duty.queue_free()
	_build_duty(previous_seed)
	lap_time = 0.0
	siren_on = duty.wants_siren
	car.freeze = duty.locked
	_update_duty_hud()
	_sync_responder()
	hud.show_message("NEW WORK ORDER")
	audio.play_cue("split")


func _show_result(new_record: bool) -> void:
	_clear_tailwind()
	finished = true
	running = false
	siren_on = false
	car.freeze = true
	car.set_controls(0.0, 0.0, 0.0)
	car.set_physics_process(false)
	_stop_driving_feedback()
	hud.set_driving_enabled(false)
	_sync_responder()
	best_trace = _load_best_trace()
	hud.set_replay_available(_ghost_eligible(), best_trace != null)
	if lesson != null:
		hud.show_overlay("lesson_outcome")
		audio.play_cue("finish" if lesson.failure.is_empty() else "miss")
	else:
		hud.show_overlay("result")
		audio.play_cue("record" if new_record else "finish")


func _open_replay() -> void:
	best_trace = _load_best_trace()
	if best_trace == null:
		hud.set_replay_available(_ghost_eligible(), false)
		return
	_replay_subject = Node3D.new()
	_replay_subject.name = "BestLapReplay"
	add_child(_replay_subject)
	_replay_subject.add_child(car.model.duplicate(0))
	car.hide()
	if _ghost_visual != null:
		_ghost_visual.hide()
	_replay_playing = true
	hud.show_overlay("replay")
	_set_replay_time(0.0)


func _set_replay_time(time: float) -> void:
	var duration := best_trace.times[-1]
	_replay_time = clampf(time, 0.0, duration)
	if _replay_time == duration:
		_replay_playing = false
	var pose := best_trace.pose_at(_replay_time)
	_replay_subject.global_transform = pose
	var forward := -pose.basis.z
	camera.fov = 60.0
	camera.global_position = pose.origin + (Vector3.UP * 3.05 - forward * 6.55) * car.chase_scale
	camera.look_at(pose.origin + (Vector3.UP * 0.6 + forward * 2.0) * car.chase_scale)
	hud.set_replay_time(_replay_time, duration, _replay_playing)


func _close_replay() -> void:
	_replay_subject.free()
	_replay_subject = null
	car.show()
	if _ghost_visual != null:
		_ghost_visual.show()
	hud.show_overlay("result")
	_update_camera(1.0)


func _save_record() -> void:
	var error := _record.save(record_path)
	if error != OK:
		push_error("Could not save race records: %s" % error_string(error))


func _uses_road_gamepad() -> bool:
	return running and city_rail == null and _metro_crane == null and track is PortAlder and not OS.has_feature("mobile")


func _input(event: InputEvent) -> void:
	if vr_flight != null and not _vr_menu_open() and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_vr_tracking.look_delta(event.relative)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion and _uses_road_gamepad():
		controls.set_gamepad_axis(event)
	if _hot_seat_echo_blocked.is_empty() or not event is InputEventKey or not event.pressed:
		return
	for action in DRIVE_ACTIONS:
		if not _hot_seat_echo_blocked.has(action) or not event.is_action(action):
			continue
		if event.echo:
			Input.action_release(action)
		else:
			_hot_seat_echo_blocked.erase(action)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		controls.clear_gamepad()
		return
	if what == NOTIFICATION_APPLICATION_RESUMED:
		if is_instance_valid(hud) and hud.is_vr_overlay():
			_set_vr_ble_active(true)
		return
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_APPLICATION_PAUSED:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		vr_ble_host.suspend()
	controls.clear_gamepad()
	if vr_flight != null:
		if not _vr_menu_open():
			_toggle_vr_pause()
		return
	if city_rail == null and running and (track is PortAlder or event_index in [0, REVERSE_TRIAL, THREE_LAP, RAIL_CROSSING, FOG_TRIAL]):
		toggle_pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if vr_flight != null:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P: _toggle_vr_pause()
			KEY_T: _center_vr_view()
			_: return
		get_viewport().set_input_as_handled()
		return
	if _replay_subject != null:
		if event.physical_keycode == KEY_ESCAPE:
			_close_replay()
		get_viewport().set_input_as_handled()
		return
	if hud.orbit.visible:
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_orbit()
		get_viewport().set_input_as_handled()
		return
	if hud._overlay_kind in ["postcard", "postcard_seed"]:
		if event.physical_keycode == KEY_ESCAPE:
			hud.show_overlay("start")
		get_viewport().set_input_as_handled()
		return
	if hud.is_editing_preferences():
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_preferences()
		get_viewport().set_input_as_handled()
		return
	if hud.is_choosing_free_drive_map():
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_free_drive_maps()
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode == KEY_F1 and hud._overlay_kind == "start":
		enter_f1()
		get_viewport().set_input_as_handled()
		return
	if hud.is_choosing_railway():
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_railway_selection()
		get_viewport().set_input_as_handled()
		return
	if hud.is_choosing_flight():
		if event.physical_keycode == KEY_ESCAPE:
			hud.show_overlay("start")
		get_viewport().set_input_as_handled()
		return
	if flight != null:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P: toggle_pause()
			KEY_R: restart_run()
			KEY_T: _calibrate()
			KEY_F: _operate()
			KEY_B: _honk()
			_: return
		get_viewport().set_input_as_handled()
		return
	match event.physical_keycode:
		KEY_ENTER:
			if finished and not free_drive and ((event_index == CUP and course_index == 0) or (event_index == HOT_SEAT and not _hot_seat_player_b)):
				_continue_session()
			elif finished:
				restart_run()
			elif not running:
				start_run()
		KEY_ESCAPE, KEY_P:
			toggle_pause()
		KEY_C:
			if _started and not finished:
				switch_view()
		KEY_R:
			if _started:
				restart_run()
		KEY_T:
			_calibrate()
		KEY_M:
			_toggle_motion()
		KEY_H:
			_toggle_siren()
		KEY_B:
			_honk()
		KEY_F:
			_operate()
		KEY_N:
			_change_metro_navigation(false)
		KEY_L:
			_change_metro_navigation(true)
		KEY_J:
			_toggle_metro_repair_navigation()
		KEY_K:
			_request_metro_crane()

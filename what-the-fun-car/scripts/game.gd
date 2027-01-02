class_name RacingGame
extends Node3D

enum MetroOrder { AUTOMATIC, PRIMARY, CRANE_TOW, CRASH_RESCUE }

const DestinationTrial = preload("res://scripts/destination_trial.gd")
const FleetDuty = preload("res://scripts/fleet_duty.gd")
const PortAlder = preload("res://scripts/port_alder.gd")
const Zhushan = preload("res://scripts/zhushan.gd")
const PortLayout = preload("res://scripts/port_alder_layout.gd")
const REPAIR_SECONDS := 3.0
const REPAIR_NAVIGATION_DAMAGE := 0.30
const CRANE_RECOVERY_DAMAGE := 0.70
const SIREN_HOLD_SECONDS := 5.0
const MARKET_RADIO_RADIUS := 25.0
const MARKET_CAPTION_SECONDS := 8.0
const Backcountry = preload("res://scripts/backcountry_drive.gd")
const SunlitRoom = preload("res://scripts/sunlit_room.gd")
const MetroCity = preload("res://scripts/metro_city.gd")
const MetroWallet = preload("res://scripts/metro_wallet.gd")
const MetroTrafficRules = preload("res://scripts/metro_traffic_rules.gd")
const MetroPoliceResponse = preload("res://scripts/metro_police_response.gd")
const MetroAccidentResponse = preload("res://scripts/metro_accident_response.gd")
const MetroStationEscort = preload("res://scripts/metro_station_escort.gd")
const MetroRoadCrash = preload("res://scripts/metro_road_crash.gd")
const MetroCrashSite = preload("res://scripts/metro_crash_site.gd")
const MetroCraneRecovery = preload("res://scripts/metro_crane_recovery.gd")
const ScooterPickup = preload("res://scripts/metro_delivery_duty.gd")
const MetroTowDuty = preload("res://scripts/metro_tow_duty.gd")
const MetroExcavatorDuty = preload("res://scripts/metro_excavator_duty.gd")
const Weapons = preload("res://scripts/flight_weapons.gd")
const MetroFireDuty = preload("res://scripts/metro_fire_duty.gd")
const MetroAmbulanceDuty = preload("res://scripts/metro_ambulance_duty.gd")
const MetroSweeperDuty = preload("res://scripts/metro_sweeper_duty.gd")
const MetroRefuseDuty = preload("res://scripts/metro_refuse_duty.gd")
const MetroBucketDuty = preload("res://scripts/metro_bucket_duty.gd")
const MetroForkliftDuty = preload("res://scripts/metro_forklift_duty.gd")
const MetroMobileCraneDuty = preload("res://scripts/metro_mobile_crane_duty.gd")
const MetroCraneTowDuty = preload("res://scripts/metro_crane_tow_duty.gd")
const MetroBoxTruckDuty = preload("res://scripts/metro_box_truck_duty.gd")
const MetroPatrolDuty = preload("res://scripts/metro_patrol_duty.gd")
const MetroMailDuty = preload("res://scripts/metro_mail_duty.gd")
const MetroBaggageDuty = preload("res://scripts/metro_baggage_duty.gd")
const MetroRollerDuty = preload("res://scripts/metro_roller_duty.gd")
const MetroSnowplowDuty = preload("res://scripts/metro_snowplow_duty.gd")
const MetroTractorDuty = preload("res://scripts/metro_tractor_duty.gd")
const MetroMixerDuty = preload("res://scripts/metro_mixer_duty.gd")
const MetroBroadcastDuty = preload("res://scripts/metro_broadcast_duty.gd")
const MetroTankDuty = preload("res://scripts/metro_tank_duty.gd")
const MetroFestivalDuty = preload("res://scripts/metro_festival_duty.gd")
const MetroCityRail = preload("res://scripts/metro_city_rail.gd")
const Formula = preload("res://f1/session.gd")
const Railway = preload("res://scripts/alder_railway.gd")
const AlderRailDrive = preload("res://scripts/alder_rail_drive.gd")
const Flight = preload("res://scripts/airplane_flight.gd")
const VrOverlay = preload("res://scripts/vr_overlay.gd")
const VrDrive = preload("res://scripts/vr_drive.gd")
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
const DESTINATION_SOUNDS: Array[StringName] = [&"port_alder", &"copper_basin", &"pine_pass", &"sunlit_room", &"metro_city", &"", &"metro_city"]
const VEHICLE_NAMES := [
	"Rally Pickup", "Comet GT", "Patrol Car", "Fire Engine", "Ambulance",
	"Box Truck", "Road Roller", "City Bus", "Parade Tank", "Alder Vale Locomotive", "Airplane",
	"Biplane", "Twin Turboprop", "Jet Airliner",
	"Passenger Van", "Family SUV", "City Hatch", "Family Sedan",
	"Flatbed Tow", "Mail Van", "Baggage Tug", "Refuse Truck",
	"Street Sweeper", "Snowplow", "Bucket Truck", "Mobile Crane",
	"Concrete Mixer", "Excavator", "Forklift", "Farm Tractor",
	"Broadcast Truck", "Offroad Pickup",
	"Metro Taxi", "Metro Bus", "Delivery Scooter",
]
const STANDARD_VEHICLE_IDS := [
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
const VEHICLE_IDS := STANDARD_VEHICLE_IDS + ["delivery_scooter"]
const METRO_JOBS := {
	"patrol_car": MetroPatrolDuty, "flatbed_tow": MetroTowDuty, "excavator": MetroExcavatorDuty,
	"fire_engine": MetroFireDuty, "ambulance": MetroAmbulanceDuty,
	"street_sweeper": MetroSweeperDuty, "refuse_truck": MetroRefuseDuty, "bucket_truck": MetroBucketDuty,
	"forklift": MetroForkliftDuty, "mobile_crane": MetroMobileCraneDuty, "box_truck": MetroBoxTruckDuty,
	"mail_van": MetroMailDuty, "baggage_tug": MetroBaggageDuty, "road_roller": MetroRollerDuty,
	"snowplow": MetroSnowplowDuty, "farm_tractor": MetroTractorDuty, "concrete_mixer": MetroMixerDuty,
	"broadcast_truck": MetroBroadcastDuty,
}
const METRO_CHALLENGES := {
	"parade_tank": MetroTankDuty,
	"rally_pickup_v1": MetroFestivalDuty, "comet_gt_v1": MetroFestivalDuty, "offroad_pickup": MetroFestivalDuty,
	"alder_locomotive": MetroFestivalDuty, "airfield_plane": MetroFestivalDuty, "biplane": MetroFestivalDuty,
	"twin_turboprop": MetroFestivalDuty, "jet_airliner": MetroFestivalDuty,
}
const PAINTS := [Color("f8bb39"), Color("25b5ac"), Color("e45035"), Color("fff0cd"), Color("4f6050")]
const PAINT_NAMES := ["GOLD", "LAGOON", "VERMILION", "IVORY", "OLIVE"]

var track: PortAlder
var formula: Formula
var railway: Railway
var city_rail: MetroCityRail
var flight: Flight
var vr_flight: VrFlight
var vr_drive: VrDrive
var _vr_overlay: VrOverlay
var _follow_target: Vector3
var _vr_vehicle := VEHICLE_IDS.find("baggage_tug")
var _garage_vehicle: int
var _garage_map: DrivingHud.Destination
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
var destination_trial: DestinationTrial
var _destination_trial_selected := false
var duty: FleetDuty
var _tank_weapons: Weapons
var vehicle_index := 0
var _metro_order := MetroOrder.AUTOMATIC
var free_drive: bool:
	get:
		return _metro_order == MetroOrder.AUTOMATIC
var distance_driven := 0.0
var _repair_remaining := 0.0
var _metro_crane: MetroCraneRecovery
var _metro_crane_delivered := false
var _market_radio_played := false
var _market_caption_remaining := 0.0
var running := false
var finished := false
var lap_time := 0.0
var best_lap := 0.0
var camera_mode := 1
var siren_on := false
var _siren_brake_time := 0.0
var siren_muted := false
var siren_volume := 0.75
var record_path := "user://circuit_record.cfg"
var metro_wallet: MetroWallet
var metro_rules_active := false
var _metro_income_base := 0
var _traffic_rules: MetroTrafficRules
var _road_crash := MetroRoadCrash.new()
var _road_response: MetroPoliceResponse
var _patrol_ticket := 0
var _station_receipt: Dictionary
var _interrupted_task := ""
var _response_layer: int
var _response_mask: int
var _wait_for_pedals := false
var _externally_moved := false

var _started := false
var _last_position := Vector3.ZERO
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
var _shift_random := RandomNumberGenerator.new()
var _variant_random := RandomNumberGenerator.new()
var _district_random := RandomNumberGenerator.new()
var _district_bag: Array[String] = []
var _shift_wait := 0.0
var _shift_jobs_completed := 0
var _shift_history: Dictionary[GDScript, Array] = {}
var _clean_streak := 0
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
	hud.add_to_group(&"posture_hud")
	layer.add_child(hud)
	_vr_overlay = VrOverlay.new()
	_vr_overlay.name = "VRGuide"
	hud.add_child(_vr_overlay)
	hud.add_remote_display_choices()
	hud.remote_display_requested.connect(_select_remote_display)
	hud.set_vr_vehicle(VEHICLE_NAMES[_vr_vehicle])
	hud.start_requested.connect(start_run)
	hud.pause_requested.connect(toggle_pause)
	hud.restart_requested.connect(restart_run)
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
	hud.preferences_requested.connect(func() -> void: hud.open_preferences(_driving_preferences, car.is_scooter and (duty is ScooterPickup or not _started)))
	hud.preferences_applied.connect(_save_driving_preferences)
	hud.vehicle_requested.connect(_cycle_vehicle)
	hud.vehicle_previous_requested.connect(_cycle_vehicle.bind(-1))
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
	hud.selection_requested.connect(_leave_road)
	hud.metro_duty_requested.connect(_enter_metro_duty)
	hud.taxi_style_requested.connect(_switch_taxi_style)
	hud.destination_trial_requested.connect(enter_free_drive.bind(true))
	hud.free_drive_requested.connect(enter_free_drive)
	hud.railway_requested.connect(enter_railway)
	hud.f1_requested.connect(enter_f1)
	hud.standard_vehicle_requested.connect(_leave_scooter)
	hud.flight_requested.connect(enter_flight.bind(-1))
	hud.bird_flight_requested.connect(enter_flight)
	hud.flight_garage_requested.connect(_leave_flight)
	hud.vr_start_requested.connect(_start_vr)
	hud.vr_garage_requested.connect(_leave_vr)
	hud.vr_optics_changed.connect(_apply_vr_optics)
	hud.vr_scope_changed.connect(_set_vr_ble_active)
	vr_ble_host.state_changed.connect(_show_vr_ble_status)
	vr_ble_host.command_received.connect(_apply_vr_command)
	vr_ble_host.center_requested.connect(_center_vr_view)
	vr_ble_host.pause_requested.connect(func() -> void:
		if _vr_stereo != null:
			_toggle_vr_pause())
	audio = RaceAudio.new()
	add_child(audio)
	for action in [hud.vehicle_requested, hud.vehicle_previous_requested]:
		action.connect(audio.play_cue.bind("select"))
	for action in [hud.paint_requested, hud.view_requested, hud.exterior_requested, hud.preferences_requested]:
		action.connect(audio.play_cue.bind("click"))
	var error := _record.load(record_path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("Could not read race records: %s" % error_string(error))
	_driving_preferences.load_from(_record)
	var saved_view: Variant = _record.get_value("vr_ble", "single_view", OS.has_feature("ios"))
	hud.set_remote_display(saved_view if saved_view is bool else OS.has_feature("ios"))
	_vr_overlay.single_view = hud.single_view
	metro_wallet = MetroWallet.new(record_path)
	siren_volume = clampf(float(_record.get_value("audio", "siren_volume", siren_volume)), 0.0, 1.0)
	siren_muted = bool(_record.get_value("audio", "siren_muted", false))
	audio.set_siren_mix(siren_volume, siren_muted)
	for index in STANDARD_VEHICLE_IDS.size():
		var saved_paint := int(_record.get_value("paint", VEHICLE_IDS[index], _paint_indices[index]))
		var paint_count := PAINTS.size() if index == ArcadeCar.OFFROAD_PICKUP else 4
		if saved_paint >= 0 and saved_paint < paint_count:
			_paint_indices[index] = saved_paint
	_build_course()
	_build_car()
	_apply_driving_preferences()
	_enter_grid()
	controls.sample(0.0)
	hud.set_opposite_bottom(controls.opposite_bottom)
	_update_camera(1.0)


func _register_actions() -> void:
	var bindings := {
		"accelerate": [KEY_W, KEY_UP], "accelerate_fast": [KEY_2], "accelerate_third": [KEY_3],
		"accelerate_fourth": [KEY_4], "accelerate_max": [KEY_5],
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
	if OS.has_feature("android"):
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)


func _set_shadow_distance(distance: float) -> void:
	_sun.directional_shadow_max_distance = 45.0 if OS.has_feature("android") else distance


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
	_clear_road_response()
	_clear_metro_crane()
	if track != null:
		if duty is ScooterPickup:
			_clear_shift()
		remove_child(track)
		track.queue_free()
		destination_trial = null
		duty = null
		_tank_weapons = null
	var map := hud.selected_free_drive_map
	if map == DrivingHud.Destination.SUNLIT_ROOM:
		var room := SunlitRoom.new()
		room.zone_entered.connect(_on_room_zone_entered)
		room.relic_collected.connect(_on_room_relic_collected)
		track = room
	elif map == DrivingHud.Destination.METRO_CITY:
		var city := MetroCity.new()
		city.initial_traffic_density = _driving_preferences.traffic_density(vehicle_index == ArcadeCar.VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER and not free_drive)
		city.bucket_lamp_work = VEHICLE_IDS[vehicle_index] == "bucket_truck"
		track = city
	elif map == DrivingHud.Destination.ALDER_VALE_RAILWAY:
		track = AlderRailDrive.new()
	elif map == DrivingHud.Destination.ZHUSHAN:
		track = load("res://assets/zhushan.scn").instantiate()
	elif map != DrivingHud.Destination.PORT_ALDER:
		var backcountry := Backcountry.new()
		backcountry.pine = map == DrivingHud.Destination.PINE_PASS
		track = backcountry
	else:
		var town := PortAlder.new()
		town.repair_bay_open = _port_exploration()
		track = town
	track.name = DrivingHud.FREE_DRIVE_MAP_NAMES[map].replace(" ", "")
	add_child(track)
	track.crash_effect_intensity = _effect_intensity
	hud.setup_open_area(track.destination_lines(), track.destination_shore(), track.destination_bounds(), map)
	_set_course_light(_is_desert())


func _is_desert() -> bool:
	return hud.selected_free_drive_map == DrivingHud.Destination.COPPER_BASIN


func _set_course_light(mesa: bool, open_landscape: bool = false) -> void:
	var area: PortAlder = flight.world if flight != null else track
	var show_map_lighting := flight != null or not open_landscape
	_sky_material.set_shader_parameter("humid", show_map_lighting and area is Zhushan)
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
		_set_shadow_distance(220.0)
		return
	if show_map_lighting and area is Zhushan:
		_sky_material.set_shader_parameter("mesa", 0.0)
		_environment.ambient_light_color = Color("e3e8e8")
		_environment.ambient_light_energy = 0.66
		_environment.ambient_light_sky_contribution = 0.48
		_environment.tonemap_exposure = 0.92
		_environment.fog_light_color = Color("c8d6db")
		_environment.fog_sky_affect = 0.12
		_environment.fog_density = 0.0016
		_sun.rotation_degrees = Vector3(-49, -68, 0)
		_sun.light_color = Color("fffbef")
		_sun.light_energy = 0.37
		_set_shadow_distance(78.0)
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
		_set_shadow_distance(230.0)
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
	_set_shadow_distance(100.0)
	if open_landscape:
		_environment.fog_light_color = Color("93b5b5")
		_environment.fog_density = 0.0007
		_sun.rotation_degrees = Vector3(-30.0, -67.0, 0.0)


func _build_car() -> void:
	if car != null:
		if duty is ScooterPickup:
			_clear_shift()
		remove_child(car)
		car.queue_free()
	car = ArcadeCar.new()
	car.vehicle_index = vehicle_index
	car.block_taxi = VEHICLE_IDS[vehicle_index] == "metro_taxi" and bool(_record.get_value("metro_taxi", "block", false))
	if not car.is_scooter:
		car.set_paint(PAINTS[_paint_indices[vehicle_index]])
		car.set_exterior(bool(_record.get_value("exterior", VEHICLE_IDS[vehicle_index], false)))
	add_child(car)
	controls.forward_gears = car.forward_gears
	hud.set_forward_gears(car.forward_gears)
	car.set_effect_intensity(_effect_intensity)
	car.name = "PlayerCar"
	audio.set_road_vehicle(VEHICLE_IDS[car.vehicle_index])
	car.collision_event.connect(_on_collision)
	car.impact_sound.connect(func(impact: float, cue: StringName) -> void:
		if running or _single_view_driving() or (flight != null and flight.vehicle == car and not flight.paused and not flight.crashed):
			audio.play_impact(impact, cue))
	car.free_drive_impact.connect(_on_free_drive_impact)
	if not car.is_scooter:
		_apply_player_paint()
	if OS.is_debug_build():
		hud.set_paint_pack_available(vehicle_index == 0)


func _cycle_vehicle(direction: int = 1) -> void:
	if _started or flight != null or _vr_stereo != null or hud._overlay_kind not in ["start", "flight_select"]:
		return
	var flying := hud._overlay_kind == "flight_select"
	var count := STANDARD_VEHICLE_IDS.size() if flying else VEHICLE_IDS.size()
	var index := posmod(vehicle_index + direction, count)
	_set_road_selection(index, hud.selected_free_drive_map)
	_enter_grid(hud._overlay_kind)


func _garage_job() -> GDScript:
	if car.is_scooter:
		return ScooterPickup
	var id: String = VEHICLE_IDS[vehicle_index]
	return METRO_JOBS.get(id, METRO_CHALLENGES.get(id))


func _switch_taxi_style() -> void:
	_record.set_value("metro_taxi", "block", not car.block_taxi)
	_save_record()
	_build_car()
	_enter_grid()


func _enter_metro_duty(order: MetroOrder) -> void:
	if _started:
		return
	_metro_order = order
	hud.selected_free_drive_map = DrivingHud.Destination.METRO_CITY
	_build_course()
	_enter_grid()
	start_run()


func _leave_road() -> void:
	_metro_order = MetroOrder.AUTOMATIC
	_destination_trial_selected = false
	if destination_trial != null and _port_exploration():
		_build_course()
	_enter_grid()


func _prepare_attempt(vr_entry := false) -> void:
	_clear_road_response()
	_externally_moved = false
	_patrol_ticket = 0
	_station_receipt = {}
	_interrupted_task = ""
	if metro_rules_active:
		hud.set_metro_wallet(null)
		if car.road_contact.is_connected(_on_road_contact):
			car.road_contact.disconnect(_on_road_contact)
		_save_road_progress()
		_road_crash = MetroRoadCrash.new()
		metro_wallet.settle_all()
		_traffic_rules = null
		metro_rules_active = false
	_clear_metro_crane()
	hud.set_driving_enabled(false)
	hud.set_wreck_reset_visible(false)
	hud.clear_metro_navigation()
	controls.clear_gamepad()
	_sample_road_controls(0.0)
	audio.reset_vehicle_effects()
	running = false
	finished = false
	_started = false
	car.freeze = true
	car.free_drive_impacts = true
	siren_on = false
	car.set_physics_process(false)
	_clear_shift()
	var spawn: Transform3D
	if car.is_scooter:
		spawn = track.get_spawn_transform()
	elif not free_drive:
		_select_duty(vr_entry)
		spawn = duty.order_spawn()
	elif car.is_aircraft:
		spawn = track.get_airfield_spawn_transform()
	else:
		spawn = track.get_spawn_transform()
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
	_last_position = car.global_position
	_last_speed = 0.0
	_acceleration = 0.0
	_stop_driving_feedback()
	_camera_initialized = false
	_wreck_elapsed = -1.0
	_set_course_light(_is_desert())
	_sync_responder()


func _clear_shift() -> void:
	_shift_wait = 0.0
	_shift_jobs_completed = 0
	_shift_history.clear()
	_district_bag.clear()
	_clean_streak = 0
	hud.set_clean_streak(0)
	if _tank_weapons != null:
		track.remove_child(_tank_weapons)
		_tank_weapons.queue_free()
		_tank_weapons = null
	if duty != null:
		if duty is ScooterPickup:
			duty.end_shift()
		track.remove_child(duty)
		duty.queue_free()
		duty = null


func _next_district(first_vr_pickup: bool) -> String:
	if _district_bag.is_empty():
		_district_bag.append("")
		_district_bag.append_array(MetroCity.Facilities.DISTRICTS.keys())
		if _shift_jobs_completed == 0:
			var first := 0 if first_vr_pickup else _district_random.seed % _district_bag.size()
			var district: String = _district_bag.pop_at(first)
			_district_bag.sort()
			return district
		_district_bag.erase(duty.district)
		var next: String = _district_bag.pop_at(_district_random.randi_range(0, _district_bag.size() - 1))
		_district_bag.append(duty.district)
		return next
	return _district_bag.pop_at(_district_random.randi_range(0, _district_bag.size() - 1))


func _next_shift_seed(job: GDScript, first_vr_pickup: bool) -> int:
	var history: Array = _shift_history.get_or_add(job, [])
	var count: int = MetroCrashSite.SITES.size() if _metro_order == MetroOrder.CRASH_RESCUE else job.VARIANTS.size()
	var choices := range(count)
	if history.size() == choices.size():
		choices.erase(history.back())
		history.clear()
	else:
		for variant: int in history:
			choices.erase(variant)
	var next: int = 0 if first_vr_pickup else choices[_variant_random.randi_range(0, choices.size() - 1)]
	history.append(next)
	var order_seed := _variant_random.randi()
	return order_seed - order_seed % count + next


func _shift_job() -> GDScript:
	var job := _garage_job()
	if job == MetroMobileCraneDuty and (_metro_order in [MetroOrder.CRANE_TOW, MetroOrder.CRASH_RESCUE] or (free_drive and _shift_jobs_completed % 2 == 0)):
		return MetroCraneTowDuty
	return job


func _select_duty(vr_entry := false) -> void:
	if _shift_jobs_completed == 0:
		_variant_random.seed = _shift_random.seed & 0xffffffff
		_district_random.seed = (_shift_random.seed >> 32) & 0xffffffff
		_shift_random.seed = _shift_random.randi() | (_shift_random.randi() << 32)
	var job := _shift_job()
	var first_vr_pickup := vr_entry and job == MetroBaggageDuty
	var order: FleetDuty = job.new()
	if _metro_order == MetroOrder.CRASH_RESCUE:
		order.crash_rescue = true
	order.district = _next_district(first_vr_pickup)
	order.shift_seed = _next_shift_seed(job, first_vr_pickup)
	duty = order


func _build_duty() -> void:
	var id: String = VEHICLE_IDS[vehicle_index]
	if duty == null and car.is_scooter:
		duty = ScooterPickup.new(car)
	elif duty == null:
		_select_duty()
	track.add_child(duty)
	duty.setup(id, track)
	if duty is ScooterPickup and duty.order == null:
		_shift_wait = _shift_random.randf_range(3.0, 6.0)
	if duty is MetroCraneTowDuty or duty is MetroTowDuty:
		(track as MetroCity).actors.reserve_tow_pickup(duty, car.global_position)
	if duty is MetroPatrolDuty:
		duty.city_rules = metro_rules_active
	if duty is MetroBoxTruckDuty and vr_drive == null:
		car.free_drive_impacts = false


func _enter_grid(overlay := "start") -> void:
	_prepare_attempt()
	var taxi_style := ""
	if VEHICLE_IDS[vehicle_index] == "metro_taxi":
		taxi_style = "Switch to Classic Taxi" if car.block_taxi else "Switch to Block Taxi"
	hud.set_selection(VEHICLE_NAMES[vehicle_index], _garage_job(), taxi_style, free_drive, car.is_aircraft)
	best_lap = 0.0
	if destination_trial != null:
		best_lap = float(_record.get_value(_destination_section(), "best_seconds", 0.0))
		hud.set_destination_trial(destination_trial.title)
	if free_drive:
		_update_free_drive_hud()
	_sync_responder()
	hud.set_driving_enabled(false)
	hud.show_overlay(overlay)
	hud.set_view_label("FIRST PERSON" if camera_mode == 0 else "CHASE CAM")


func enter_free_drive(challenge := false) -> void:
	if running:
		return
	_destination_trial_selected = challenge
	if challenge and vehicle_index not in [0, ArcadeCar.OFFROAD_PICKUP]:
		vehicle_index = 0
		_build_car()
	_metro_order = MetroOrder.AUTOMATIC
	if not (_port_exploration() and track.repair_bay_open):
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
	hud.set_free_drive_progress(track.district_at(Vector2(car.position.x, car.position.z)), distance_driven, -car.global_basis.z)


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


func enter_f1() -> void:
	if _started or formula != null or railway != null or flight != null:
		return
	_leave_scooter()
	_set_road_active(false)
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
	_leave_scooter()
	_set_road_active(false)
	_environment.fog_density = 0.00045
	_set_shadow_distance(220.0)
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
	if metro_rules_active:
		_save_road_progress()
		_traffic_rules.reset_approach()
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
	(track as MetroCity).actors.refresh_traffic(car.global_position)


func _leave_scooter() -> void:
	if car.is_scooter:
		_set_road_selection(0, hud.selected_free_drive_map)
		_enter_grid(hud._overlay_kind)


func enter_flight(bird_species: int) -> void:
	if _started or railway != null or flight != null or _vr_stereo != null:
		return
	_leave_scooter()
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
	if flight.world is MetroCity:
		(flight.world as MetroCity).actors.refresh_traffic(flight.plane.global_position)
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


func _select_remote_display(single: bool) -> void:
	if single == hud.single_view:
		return
	hud.set_remote_display(single)
	_vr_overlay.single_view = single
	_record.set_value("vr_ble", "single_view", single)
	_save_record()
	_show_vr_selection()
	_publish_vr_state()


func _vr_job() -> GDScript:
	if _vr_vehicle == ArcadeCar.VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER:
		return ScooterPickup
	return METRO_JOBS.get(VEHICLE_IDS[_vr_vehicle])


func _vr_can_fly() -> bool:
	if _vr_vehicle == ArcadeCar.VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER:
		return false
	return ArcadeCar.AIRCRAFT_KINDS.has(_vr_vehicle) or not METRO_CHALLENGES.has(VEHICLE_IDS[_vr_vehicle])


func _vr_assignment() -> String:
	var job := _vr_job()
	if job != null:
		return AppLocale.t(job.TITLE)
	match VEHICLE_IDS[_vr_vehicle]:
		"metro_bus", "city_bus": return AppLocale.t("BUS ROUTE")
		"metro_taxi": return AppLocale.t("TAXI")
	if not _vr_can_fly():
		return AppLocale.t("FREE DRIVE")
	return AppLocale.t("FREE DRIVE") + " · " + AppLocale.t("TAKE OFF")


func _set_road_selection(index: int, map: DrivingHud.Destination) -> void:
	var map_changed := hud.selected_free_drive_map != map
	vehicle_index = index
	hud.selected_free_drive_map = map
	if map_changed or (track is MetroCity and track.bucket_lamp_work != (VEHICLE_IDS[index] == "bucket_truck")):
		_build_course()
	if car.vehicle_index != index:
		_build_car()


func _start_vr() -> void:
	if _started or railway != null or city_rail != null or flight != null or _vr_stereo != null:
		return
	var driving := hud.vr_subject() == VrBleProtocol.CAR_SUBJECT
	if driving:
		_garage_vehicle = vehicle_index
		_garage_map = hud.selected_free_drive_map
		_metro_order = MetroOrder.PRIMARY if _vr_job() != null else MetroOrder.AUTOMATIC
		_set_road_selection(_vr_vehicle, DrivingHud.Destination.METRO_CITY)
		_prepare_attempt(true)
		var delivery_duty := car.is_scooter and not free_drive
		(track as MetroCity).configure_vehicle(VEHICLE_IDS[vehicle_index], _driving_preferences.traffic_density(delivery_duty), delivery_duty)
	else:
		_set_road_active(false)
	_vr_overlay.hide()
	hud.show()
	hud.set_driving_enabled(false)
	controls.sample(0.0)
	hud.set_opposite_bottom(controls.opposite_bottom)
	get_viewport().disable_3d = true
	_vr_stereo = VrStereo.new()
	_vr_stereo.pivot_offset_ratio = Vector2(0.5, 0.5)
	_vr_stereo.rotation = hud.rotation
	_vr_stereo.single_view = hud.single_view
	if hud.single_view:
		_camera_initialized = false
	else:
		_vr_tracking = VrHeadTracking.new(controls.opposite_bottom)
		_vr_stereo.add_to_group(&"stereo_view")
	if driving:
		_vr_stereo.road_world = get_world_3d()
	_vr_stereo.graphics_quality = _driving_preferences.values[&"graphics_quality"]
	_vr_stereo.name = "RemoteView" if hud.single_view else "VRStereo"
	add_child(_vr_stereo)
	_apply_vr_optics()
	if driving:
		var city := track as MetroCity
		vr_drive = VrDrive.new(car, city, vr_ble_host, free_drive and city.active_service_mode == "free" and _vr_can_fly())
		vr_drive.single_view = hud.single_view
		if not free_drive:
			_build_duty()
			if hud.single_view:
				_vr_stereo.flight_viewport.get_camera_3d().environment = camera.environment
			siren_on = duty.wants_siren
		vr_drive.name = "VRDrive"
		_vr_stereo.flight_viewport.add_child(vr_drive)
		city.actors.remote_cameras.assign(_vr_stereo._cameras)
	else:
		_add_vr_lighting()
		vr_flight = VrFlight.new()
		vr_flight.name = "VRFlight"
		vr_flight.bird_species = hud.vr_subject() - 1
		vr_flight.mode = hud.vr_mode()
		vr_flight.ble_host = vr_ble_host
		vr_flight.paused = true
		_vr_stereo.flight_viewport.add_child(vr_flight)
	_update_vr_pose()
	if driving:
		(track as MetroCity).actors.refresh_traffic(car.global_position)
	_begin_vr_countdown()


func _set_vr_ble_active(active: bool) -> void:
	_publish_vr_state()
	if not active:
		vr_ble_host.stop()
		hud.set_vr_remote_default(false)
		_vr_overlay.hide()
		hud.show()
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
	if hud.is_vr_overlay() and _vr_stereo == null:
		hud.set_vr_remote_default(vr_ble_host.connected)
		_show_vr_selection()
		_publish_vr_state()


func _show_vr_selection() -> void:
	hud.show_remote_selection(vr_ble_host.connected)
	if not vr_ble_host.connected:
		_vr_overlay.hide()
		return
	var slot := hud.vr_subject()
	var driving := slot == VrBleProtocol.CAR_SUBJECT
	var title: String = VEHICLE_NAMES[_vr_vehicle] if driving else ("BIPLANE" if slot == 0 else BirdVisual.NAMES[slot - 1].to_upper())
	var assignment := _vr_assignment() if driving else AppLocale.t(DrivingHud.VR_MODE_CAPTIONS[hud.vr_mode()])
	_vr_overlay.show_selection(driving, AppLocale.t(title), assignment, vr_ble_host.pairing_code)


func _apply_vr_optics() -> void:
	if _vr_stereo == null or hud.single_view:
		return
	_vr_stereo.ipd_mm = hud.vr_ipd_mm()
	_vr_stereo.distortion = hud.vr_distortion


func _center_vr_view() -> void:
	if _vr_stereo == null:
		return
	if not hud.single_view:
		_vr_tracking.recenter()
	_update_vr_pose()


func _update_vr_pose(delta := 0.0) -> void:
	if hud.single_view:
		_vr_stereo.set_eye_pose(_remote_follow_pose(delta) if vr_drive != null else vr_flight.follow_pose())
	elif vr_drive != null:
		_vr_stereo.set_eye_pose(vr_drive.eye_pose(_vr_tracking.angles))
	else:
		vr_flight.head_angles = _vr_tracking.angles
		_vr_stereo.set_eye_pose(vr_flight.eye_pose())


func _apply_vr_command(command: VrBleProtocol.HostCommand) -> void:
	match command.opcode:
		VrBleProtocol.CommandCode.CENTER:
			_center_vr_view()
		VrBleProtocol.CommandCode.SET_PAUSE:
			if _vr_stereo != null and command.parameter <= 1 and (command.parameter == 1) != _vr_menu_open():
				_toggle_vr_pause()
		VrBleProtocol.CommandCode.SET_IPD:
			if not hud.single_view:
				hud.set_vr_ipd_mm(command.parameter)
		VrBleProtocol.CommandCode.SET_DISTORTION:
			if not hud.single_view and command.parameter <= VrStereo.LensDistortion.STANDARD:
				hud.set_vr_distortion(command.parameter as VrStereo.LensDistortion)
		VrBleProtocol.CommandCode.SET_SINGLE_VIEW:
			if hud.is_vr_overlay() and _vr_stereo == null and command.parameter <= 1:
				_select_remote_display(command.parameter == 1)
			return
		VrBleProtocol.CommandCode.SET_SUBJECT:
			if _vr_stereo == null and command.parameter <= VrBleProtocol.CAR_SUBJECT:
				hud.set_vr_subject(command.parameter)
			elif vr_flight != null and command.parameter <= BirdVisual.NAMES.size():
				hud.set_vr_subject(command.parameter)
				vr_flight.change_subject(command.parameter - 1)
				_update_vr_pose()
		VrBleProtocol.CommandCode.SET_MODE:
			if hud.single_view and command.parameter == VrBleProtocol.FlightMode.HEAD_STEERING:
				return
			if hud.vr_subject() != VrBleProtocol.CAR_SUBJECT and command.parameter <= VrBleProtocol.FlightMode.REMOTE:
				var mode := command.parameter as VrBleProtocol.FlightMode
				hud.set_vr_mode(mode)
				if vr_flight != null:
					vr_flight.mode = mode
		VrBleProtocol.CommandCode.CYCLE_CHOICE:
			if _vr_stereo == null and command.parameter <= 1:
				var step := 1 if command.parameter == 1 else -1
				if hud.vr_subject() == VrBleProtocol.CAR_SUBJECT:
					_vr_vehicle = posmod(_vr_vehicle + step, VEHICLE_IDS.size())
					hud.set_vr_vehicle(VEHICLE_NAMES[_vr_vehicle])
				else:
					hud.set_vr_subject(posmod(hud.vr_subject() + step, BirdVisual.NAMES.size() + 1))
		VrBleProtocol.CommandCode.OPERATE, VrBleProtocol.CommandCode.CANCEL_WORK:
			if vr_drive != null and not vr_drive.paused and duty != null:
				_vr_work(command.opcode == VrBleProtocol.CommandCode.CANCEL_WORK)
		VrBleProtocol.CommandCode.START:
			if hud.is_vr_overlay() and _vr_stereo == null:
				_start_vr()
		VrBleProtocol.CommandCode.RETURN_TO_SELECTION:
			if _vr_stereo != null:
				_leave_vr("vr_select")
	if _vr_stereo == null and hud.is_vr_overlay():
		_show_vr_selection()
	_publish_vr_state(command.opcode == VrBleProtocol.CommandCode.REQUEST_STATE)


func _vr_interaction() -> VrBleProtocol.Interaction:
	if vr_drive == null:
		return VrBleProtocol.Interaction.NORMAL
	if vr_drive.needs_recovery():
		return VrBleProtocol.Interaction.BUSY
	if vr_drive.flyable:
		return VrBleProtocol.Interaction.FLYABLE
	if duty != null and duty.locked:
		return VrBleProtocol.Interaction.TOOL if duty.vr_tool_active() else VrBleProtocol.Interaction.BUSY
	return VrBleProtocol.Interaction.READY if vr_drive.work_ready else VrBleProtocol.Interaction.NORMAL


func _vr_work(cancel: bool) -> void:
	var action := _vr_interaction()
	if action == VrBleProtocol.Interaction.READY:
		vr_drive.work_ready = false
		vr_drive.release_controls()
		if cancel or not duty.vr_ready(car):
			return
	elif action != VrBleProtocol.Interaction.TOOL or cancel:
		return
	var previous_siren := duty.wants_siren
	var previous_stage := duty.stage
	var was_locked := duty.locked
	var was_pumping := duty.pump_on
	duty.operate(car)
	_after_duty_action(previous_siren, previous_stage, was_locked, was_pumping)


func _advance_vr_shift(delta: float) -> void:
	vr_drive.sample_controls()
	var input := vr_drive.controls
	if _shift_wait > 0.0:
		_shift_wait = maxf(0.0, _shift_wait - delta)
		if _shift_wait == 0.0:
			_assign_next_shift_order()
	var working := duty != null and not duty.completed
	if working and not duty.locked:
		var stopped := car.speed_kph < 1.0 and duty.vr_ready(car)
		if not stopped:
			vr_drive.work_ready = false
		elif vr_drive.brake_held() and not vr_drive.work_ready:
			vr_drive.work_ready = true
			audio.play_cue("stamp")
	_advance_siren_hold(delta, vr_drive.brake_held() and not vr_ble_host.accelerator_held() and _vr_interaction() == VrBleProtocol.Interaction.NORMAL)
	if working and (duty.locked or vr_drive.work_ready):
		car.set_controls(0.0, 0.0, 1.0)
	else:
		var drive_factor := duty.drive_factor if working else 1.0
		car.set_controls(input.steering, input.throttle * drive_factor, input.brake, input.drive_tier, true)
	if not working:
		return
	lap_time += delta
	var previous_siren := duty.wants_siren
	var previous_stage := duty.stage
	var was_locked := duty.locked
	var was_pumping := duty.pump_on
	var pedals := vr_ble_host.pedals()
	if duty is MetroBroadcastDuty:
		var held := vr_ble_host._buttons & (VrBleProtocol.ACCELERATOR_HELD | VrBleProtocol.BRAKE_HELD)
		duty.pedals_released = vr_ble_host.remote_input_active() and held == 0 and pedals == Vector2.ZERO
	if vr_drive.work_ready or _vr_interaction() == VrBleProtocol.Interaction.BUSY:
		pedals = Vector2.ZERO
	duty.throttle_input = maxf(0.0, pedals.x)
	duty.vr_auto_work(car)
	duty.advance(delta, car, pedals.y)
	_after_duty_action(previous_siren, previous_stage, was_locked, was_pumping)


func _publish_vr_state(force := false) -> void:
	_vr_state.phase = VrBleProtocol.Phase.SELECTION if hud.is_vr_overlay() else VrBleProtocol.Phase.GARAGE
	_vr_state.subject = hud.vr_subject()
	_vr_state.mode = hud.vr_mode()
	_vr_state.ipd_mm = roundi(hud.vr_ipd_mm())
	_vr_state.distortion = hud.vr_distortion
	_vr_state.countdown = ceili(_vr_center_remaining)
	_vr_state.flags = VrBleProtocol.STATE_SINGLE_VIEW if hud.single_view else 0
	_vr_state.vehicle = _vr_vehicle if _vr_state.subject == VrBleProtocol.CAR_SUBJECT else 0
	_vr_state.interaction = _vr_interaction()
	if _vr_stereo != null:
		if vr_drive != null and car.forward_gears == 5:
			_vr_state.flags |= VrBleProtocol.STATE_FIVE_GEARS
		if _vr_center_remaining > 0.0:
			_vr_state.phase = VrBleProtocol.Phase.COUNTDOWN
		elif _vr_menu_open():
			_vr_state.phase = VrBleProtocol.Phase.PAUSE
		else:
			_vr_state.phase = VrBleProtocol.Phase.FLIGHT
			if _vr_state.mode == VrBleProtocol.FlightMode.REMOTE and vr_ble_host.remote_input_active():
				_vr_state.flags |= VrBleProtocol.STATE_REMOTE_INPUT
			if vr_flight != null and vr_flight.airspace_protection_active:
				_vr_state.flags |= VrBleProtocol.STATE_AIRSPACE_PROTECTION
		if not hud.single_view and _vr_tracking.has_motion:
			_vr_state.flags |= VrBleProtocol.STATE_HEAD_MOTION
	elif _vr_state.phase == VrBleProtocol.Phase.SELECTION:
		_vr_state.flags |= VrBleProtocol.STATE_CAN_SET_DISPLAY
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


func _update_vr(delta: float) -> void:
	if not _vr_menu_open():
		if not hud.single_view:
			_vr_tracking.update(delta)
		if _vr_center_remaining > 0.0:
			_vr_center_remaining = maxf(0.0, _vr_center_remaining - delta)
			if _vr_center_remaining == 0.0:
				if not hud.single_view:
					_vr_tracking.recenter()
				_set_vr_paused(false)
			_vr_stereo.set_countdown(ceili(_vr_center_remaining))
		_update_vr_pose(delta)
		if _vr_center_remaining == 0.0:
			_update_vr_guide(delta)
	if vr_drive != null:
		if vr_drive.uses_road_controls():
			audio.update_car(car.speed_kph, car.engine_load, car.drift_strength, not vr_drive.paused, delta, car.damage < 1.0)
		else:
			audio.update_vr_flight(car.is_aircraft, vr_drive.paused, delta)
	else:
		audio.update_vr_flight(vr_flight.bird_species == -1, vr_flight.paused, delta)
	audio.score.update_score(&"paused" if _vr_paused() else &"drive", 0.16, delta)


func _update_vr_guide(delta: float) -> void:
	var calibration := vr_ble_host.calibration()
	if vr_drive == null:
		if calibration > 0:
			_vr_overlay.show_drive("", "", "", "", "", calibration)
		else:
			_vr_overlay.hide()
		return
	if vr_drive.needs_recovery():
		var stage := AppLocale.t("ENGINE DISABLED")
		if _metro_crane != null:
			stage = AppLocale.t(MetroCraneRecovery.CAPTIONS[_metro_crane.phase])
		elif _repair_remaining > 0.0:
			stage = "%s  %.1fs" % [AppLocale.t("REPAIR"), _repair_remaining]
		_vr_overlay.show_drive("", "", stage, "", "", 0)
		return
	var city := track as MetroCity
	var objective := ""
	var detail := ""
	var action := ""
	var route := ""
	if duty != null:
		objective = AppLocale.t(duty.objective)
		detail = AppLocale.t(duty.describe_detail())
		var progress := AppLocale.t(duty.work_label)
		if duty.completed:
			objective = AppLocale.t("Job complete")
			detail = "%s  ·  %d" % [AppLocale.t("Completed jobs"), _shift_jobs_completed]
		elif not progress.is_empty():
			objective += "  ·  " + progress
		if vr_drive.work_ready:
			action = AppLocale.t("RELEASE THEN TAP RIGHT") + "  ·  " + AppLocale.t(duty.action_label)
			detail = AppLocale.t("TAP LEFT TO REPOSITION")
		elif duty.vr_tool_active() and not duty.action_label.is_empty():
			action = AppLocale.t("TAP RIGHT") + "  ·  " + AppLocale.t(duty.action_label)
		elif not duty.completed and not duty.locked and duty.vr_ready(car):
			action = AppLocale.t("BRAKE TO WORK")
			detail = ""
		elif not duty.completed and not duty.locked and duty is MetroBaggageDuty:
			detail = AppLocale.t("BRAKE IN THE BAY")
	elif city.active_service_mode != "free":
		var service := city.step_service(car, delta)
		var status: Dictionary = service.hud_status
		objective = "%s  ·  %s  ·  $%d" % [AppLocale.t(status.badge), AppLocale.t(status.occupancy), status.fare_total]
		detail = AppLocale.t(status.detail, status.stop_names)
		if service.get("earned_delta", 0) > 0 or service.has("picked_up") or service.get("just_completed_stop", false):
			audio.play_cue("stamp")
	if duty != null or city.active_service_mode != "free":
		var navigation := city.step_navigation(car.global_position, -car.global_basis.z, delta)
		if navigation.has_target:
			var turn := AppLocale.t(DrivingHud.METRO_TURNS[navigation.next_turn][0])
			route = "%s  %d m" % [turn, roundi(navigation.turn_dist_m)]
			if navigation.next_turn == "arrive" and navigation.turn_dist_m < 0.5:
				route = AppLocale.t("ARRIVED")
			var destination := AppLocale.t(navigation.target_name, navigation.stop_names)
			if not objective.begins_with(destination):
				route += "  ·  " + destination
	if hud.single_view:
		_vr_overlay.show_drive(vr_drive.gear(), route, objective, detail, action, calibration, roundi(vr_drive.speed_kph()), vr_drive.ready_action(), car.damage)
	else:
		_vr_overlay.show_drive(vr_drive.gear(), route, objective, detail, action, calibration)


func _vr_paused() -> bool:
	return vr_drive.paused if vr_drive != null else vr_flight.paused


func _set_vr_paused(paused: bool) -> void:
	if vr_drive != null:
		vr_drive.set_paused(paused)
		if duty != null:
			duty.pause_tool(paused)
			car.freeze = paused or duty.locked
		if vr_drive.needs_recovery():
			car.freeze = true
			car.set_physics_process(false)
		_sync_responder()
	else:
		vr_flight.paused = paused


func _toggle_vr_pause() -> void:
	if _vr_menu_open():
		_begin_vr_countdown()
		return
	_set_vr_paused(true)
	_vr_overlay.hide()
	_vr_center_remaining = 0.0
	_vr_stereo.set_countdown(0)
	hud.show_overlay("vr_pause")


func _begin_vr_countdown() -> void:
	_vr_center_remaining = VR_CENTER_SECONDS
	_vr_stereo.set_countdown(ceili(_vr_center_remaining))
	hud.show_overlay("vr_flight")


func _vr_menu_open() -> bool:
	return _vr_paused() and _vr_center_remaining == 0.0


func _leave_vr(overlay := "start") -> void:
	if vr_drive != null:
		_clear_metro_crane()
		(track as MetroCity).actors.remote_cameras.clear()
		vr_drive.release_vehicle()
	remove_child(_vr_stereo)
	_vr_stereo.queue_free()
	_vr_stereo = null
	_vr_overlay.hide()
	if vr_drive != null:
		vr_drive = null
		_metro_order = MetroOrder.AUTOMATIC
		_set_road_selection(_garage_vehicle, _garage_map)
		_enter_grid(overlay)
	vr_flight = null
	_vr_tracking = null
	_vr_center_remaining = 0.0
	get_viewport().disable_3d = false
	_return_to_garage(overlay)
	if overlay == "vr_select":
		_show_vr_selection()


func _set_road_active(active: bool) -> void:
	track.visible = active
	track.process_mode = Node.PROCESS_MODE_DISABLED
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


func _physics_process(delta: float) -> void:
	if vr_drive != null:
		if vr_drive.paused:
			return
		if vr_drive.needs_recovery():
			if _metro_crane != null:
				_advance_metro_crane(delta)
			elif _repair_remaining > 0.0:
				_advance_repair(delta)
			else:
				vr_drive.work_ready = false
				_dispatch_metro_crane()
		elif not vr_drive.flyable:
			_advance_vr_shift(delta)
		return
	if not running:
		return
	if _road_response != null:
		_advance_road_response(delta)
		return
	if _road_crash.active:
		car.set_controls(0.0, 0.0, 1.0)
		_last_position = car.global_position
		if _road_crash.advance(delta, metro_wallet):
			_start_road_response()
		return
	if _metro_crane != null:
		_advance_metro_crane(delta)
		return
	if destination_trial != null and destination_trial.countdown > 0.0:
		destination_trial.countdown = maxf(0.0, destination_trial.countdown - delta)
		if destination_trial.countdown == 0.0:
			car.freeze = false
		return
	if _tank_weapons != null:
		_tank_weapons.advance(delta)
	if _shift_wait > 0.0 and _repair_remaining == 0.0:
		_shift_wait = maxf(0.0, _shift_wait - delta)
		if _shift_wait == 0.0:
			_assign_next_shift_order()
	var working := duty != null and _shift_wait == 0.0 and _repair_remaining == 0.0
	_advance_siren_hold(delta, controls.brake > 0.0 and controls.throttle == 0.0 and not car.freeze and _wreck_elapsed < 0.0)
	if working:
		if duty is MetroBroadcastDuty:
			duty.pedals_released = not _wait_for_pedals and controls.throttle == 0.0 and controls.brake == 0.0
		duty.throttle_input = maxf(controls.throttle, 0.0)
	if _wreck_elapsed >= 0.0 or _repair_remaining > 0.0 or (working and duty.locked):
		car.set_controls(0.0, 0.0, 1.0)
	else:
		car.set_controls(controls.steering, controls.throttle * (duty.drive_factor if working else 1.0), controls.brake, controls.drive_tier, controls.device_active)
	var travelled := (car.global_position - _last_position).slide(Vector3.UP).length()
	distance_driven += travelled
	if metro_rules_active:
		_count_safe_metres(travelled, car.linear_velocity, delta)
	if _repair_remaining > 0.0:
		_advance_repair(delta)
	if (destination_trial != null or duty != null) and _shift_wait == 0.0:
		lap_time += delta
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
			var was_pumping := duty.pump_on
			duty.advance(delta, car, controls.brake)
			_after_duty_action(previous_siren, previous_stage, was_locked, was_pumping)
		if metro_rules_active:
			_deliver_camera_mail(delta)
	if not running:
		return
	_last_position = car.global_position
	var speed := car.speed_kph / 3.6
	_acceleration = lerpf(_acceleration, (speed - _last_speed) / delta, 1.0 - exp(-8.0 * delta))
	_last_speed = speed
	if car.global_position.y < -8.0:
		restart_run()


func _update_duty_hud() -> void:
	var action := _free_drive_action()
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
	if not running or not track is MetroCity or hud._overlay_kind != "hidden" or _road_taken_over():
		return
	var city := track as MetroCity
	if city.repair_navigation_active:
		return
	if cycle_destination:
		if duty != null:
			if not duty.can_cycle_stop():
				return
			duty.cycle_stop()
			_update_duty_hud()
		else:
			var target := city.cycle_mode_action()
			if city.active_service_mode == "bus" and not target.is_empty():
				hud.show_message(String(target.name).to_upper())
	else:
		city.toggle_route_assist()
	if duty == null:
		_update_metro_service(city, 0.0)
	_update_metro_navigation(city, 0.0)


func _can_request_metro_repair_navigation() -> bool:
	return (not car.is_aircraft or duty is MetroFestivalDuty) and car.damage >= REPAIR_NAVIGATION_DAMAGE


func _toggle_metro_repair_navigation() -> void:
	if not running or not track is MetroCity or hud._overlay_kind != "hidden" or _road_taken_over():
		return
	var city := track as MetroCity
	if city.repair_navigation_active:
		city.dismiss_repair_navigation(duty == null)
	elif _can_request_metro_repair_navigation():
		city.request_repair_navigation(car.global_position, -car.global_basis.z)
	_update_metro_navigation(city, 0.0)


func _can_request_metro_crane() -> bool:
	return not _road_taken_over() and not car.is_aircraft and car.damage >= CRANE_RECOVERY_DAMAGE and _repair_remaining == 0.0 and not _metro_crane_delivered \
		and (duty == null or _shift_wait > 0.0 or not duty.locked)


func _request_metro_crane() -> void:
	if not running or not track is MetroCity or hud._overlay_kind != "hidden":
		return
	if _choosing_tow():
		_handoff_to_repair()
	elif _can_request_metro_crane():
		_dispatch_metro_crane()


func _dispatch_metro_crane(onsite: MetroCraneRecovery.Bodywork = null) -> void:
	var city := track as MetroCity
	var dispatch := city.crane_recovery_route(car.global_position, -car.global_basis.z)
	if dispatch.is_empty():
		if onsite != null:
			onsite.model.free()
			_resume_road()
		return
	if metro_rules_active:
		_traffic_rules.reset_approach()
		hud.set_rules_signal(-1, 0, false)
	_metro_crane = MetroCraneRecovery.new()
	_metro_crane.name = "RecoveryCrane"
	city.add_child(_metro_crane)
	_metro_crane.setup(car, dispatch, onsite)
	city.guidance.set_route_visual(PackedVector2Array(), Color.WHITE, false)
	city.guidance.set_destination_marker(Vector2.ZERO, Color.WHITE, false)
	controls.clear_gamepad()
	_stop_driving_feedback()
	_sync_responder()
	hud.set_work_action("")
	hud.set_wreck_reset_visible(false)
	hud.set_driving_enabled(false)
	hud.set_metro_crane(false, MetroCraneRecovery.CAPTIONS[_metro_crane.phase])


func _advance_metro_crane(delta: float) -> void:
	if _metro_crane.advance(delta):
		_arrive_at_repair(_metro_crane.station_name)
	elif vr_drive == null:
		hud.set_metro_crane(false, MetroCraneRecovery.CAPTIONS[_metro_crane.phase])
	if duty != null and not duty.completed:
		duty.sync_cargo(car)


func _arrive_at_repair(station: String) -> void:
	_clear_metro_crane()
	(track as MetroCity).actors.refresh_traffic(car.global_position)
	_camera_initialized = false
	if vr_drive != null:
		car.freeze = true
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		_repair_remaining = REPAIR_SECONDS
		(track as MetroCity).invalidate_route()
		_sync_responder()
		return
	_metro_crane_delivered = true
	car.freeze = false
	car.set_physics_process(true)
	_last_position = car.global_position
	_last_speed = 0.0
	if car.damage >= 1.0:
		_wreck_elapsed = WRECK_PULLBACK_SECONDS
		_wreck_offset = Vector3.ZERO
	if metro_rules_active:
		_wait_for_pedals = true
		_sample_road_controls(0.0)
		(track as MetroCity).invalidate_route()
		if duty != null:
			duty.pause_tool(false)
	hud.set_driving_enabled(car.damage < 1.0)
	_sync_responder()
	hud.show_message("REPAIR BAY  ·  " + station.to_upper())


func _advance_repair(delta: float) -> void:
	_repair_remaining = maxf(0.0, _repair_remaining - delta)
	if not is_zero_approx(_repair_remaining):
		return
	_repair_remaining = 0.0
	car.repair_damage()
	car.freeze = false
	if vr_drive != null:
		car.set_physics_process(true)
		vr_drive.release_controls()
		_sync_responder()
		return
	if _wreck_elapsed >= 0.0:
		_wreck_elapsed = -1.0
		_camera_initialized = false
		hud.set_wreck_reset_visible(false)
	_metro_crane_delivered = false
	if track is MetroCity and (track as MetroCity).repair_navigation_active:
		(track as MetroCity).dismiss_repair_navigation(duty == null)
	hud.set_free_drive_damage(car.damage)
	hud.set_driving_enabled(true)
	hud.show_message("REPAIRED")


func _clear_metro_crane() -> void:
	if _metro_crane != null:
		_metro_crane.release_car()
		_metro_crane.free()
		_metro_crane = null
	_metro_crane_delivered = false
	hud.set_metro_crane(false, "")


func _update_traffic_rules(city: MetroCity, delta: float) -> void:
	var crossed := false
	if _repair_remaining > 0.0 or _wreck_elapsed >= 0.0 or (duty != null and duty.locked):
		_traffic_rules.reset_approach()
	else:
		crossed = _traffic_rules.advance(car, city.actors, delta, siren_on)
	hud.set_rules_signal(_traffic_rules.color, _traffic_rules.seconds, _traffic_rules.camera)
	if duty == null:
		_update_metro_service(city, delta)
		_deliver_camera_mail(delta)
	if crossed:
		_issue_red_ticket()


func _deliver_camera_mail(delta: float) -> void:
	if not metro_wallet.pending.is_empty():
		var letter := metro_wallet.advance_mail(delta)
		if not letter.is_empty():
			hud.show_camera_letter(letter)


func _issue_red_ticket() -> void:
	if duty is MetroPatrolDuty:
		duty.register_red_light()
	var facts := {"vehicle_id": VEHICLE_IDS[vehicle_index], "direction": _traffic_rules.approach.edge_id, "color": "red"}
	if _traffic_rules.camera:
		facts.remaining = MetroTrafficRules.POST_DELAY
		metro_wallet.open_case("camera", -MetroTrafficRules.FINE, _traffic_rules.location, facts)
		audio.play_cue("camera")
		hud.show_camera_capture(metro_wallet.pending.back(), _effect_intensity > 0.0, car.model)
	else:
		_patrol_ticket = metro_wallet.open_case("patrol", -MetroTrafficRules.FINE, _traffic_rules.location, facts)
		if not _road_crash.active:
			_start_road_response()


func _count_safe_metres(metres: float, velocity: Vector3, delta: float) -> void:
	if metro_wallet.points == 0 or car.freeze or not car.grounded or _wreck_elapsed >= 0.0:
		return
	if _externally_moved:
		_externally_moved = controls.throttle * velocity.dot(-car.global_basis.z) <= 0.05
		return
	var speed := velocity.slide(Vector3.UP).length()
	if speed > 0.05 and metres <= maxf(speed, _last_speed) * delta + 0.05:
		metro_wallet.drive_safely(metres)


func _save_road_progress() -> void:
	_road_crash.record(metro_wallet)
	if metro_wallet.safe_metres > 0.0:
		metro_wallet.save()


func _start_road_response(escort_crane: MetroCraneRecovery.Bodywork = null) -> void:
	var city := track as MetroCity
	if escort_crane != null:
		_road_response = MetroStationEscort.new()
	elif _road_crash.active:
		_road_response = MetroAccidentResponse.new()
	else:
		_road_response = MetroPoliceResponse.new()
	city.add_child(_road_response)
	car.freeze = true
	_response_layer = car.collision_layer
	_response_mask = car.collision_mask
	var extra := 0.0
	if duty is MetroBaggageDuty and not duty.completed:
		extra = duty.work_done * (MetroBaggageDuty.DRAWBAR + MetroBaggageDuty.REAR_PIN)
	elif duty is MetroCraneTowDuty and duty.stage == 1:
		extra = MetroCraneTowDuty.CARRY_POSE.origin.z
	if _road_response is MetroStationEscort:
		_road_response.setup_escort(car, city, escort_crane)
	elif _road_response is MetroAccidentResponse:
		_road_response.setup_crash(car, city, _road_crash, extra, _patrol_ticket != 0)
	else:
		_road_response.setup(car, city, extra)
	car.collision_layer = 0
	car.collision_mask = 0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.speed_kph = 0.0
	car.set_controls(0.0, 0.0, 1.0)
	car.set_physics_process(false)
	controls.clear_gamepad()
	_stop_driving_feedback()
	city.guidance.set_route_visual(PackedVector2Array(), Color.WHITE, false)
	city.guidance.set_destination_marker(Vector2.ZERO, Color.WHITE, false)
	_traffic_rules.reset_approach()
	hud.set_driving_enabled(false)
	hud.set_road_response(_road_response.caption, _road_response.can_skip)
	if duty != null:
		duty.pause_tool(true)
	_sync_responder()


func _advance_road_response(delta: float) -> void:
	if _choosing_tow():
		return
	var could_skip := _road_response.can_skip
	var done := _road_response.advance(delta)
	if duty != null and not duty.completed:
		duty.sync_cargo(car)
	if done:
		_finish_road_response()
		return
	if could_skip != _road_response.can_skip:
		_sync_responder()
	hud.set_road_response(_road_response.caption, _road_response.can_skip)


func _finish_road_response() -> void:
	if _road_response is MetroStationEscort:
		running = false
		finished = true
		track.process_mode = Node.PROCESS_MODE_DISABLED
		_sync_responder()
		hud.set_road_response("", false)
		hud.show_station_result(_station_receipt, _interrupted_task)
		return
	var patrol_fine := 0
	var patrol_waived := 0
	var patrol_debited := 0
	if _patrol_ticket != 0:
		var ticket := metro_wallet.settle(_patrol_ticket)
		patrol_fine = -ticket.amount
		patrol_waived = ticket.waived
		patrol_debited = ticket.debited
		_patrol_ticket = 0
	if _road_crash.active:
		(track as MetroCity).actors.release_crash(_road_crash.involved, _road_response)
		var receipt := _road_crash.settle(metro_wallet)
		if receipt.kind == "station":
			_station_receipt = receipt.duplicate()
			_station_receipt.patrol_fine = patrol_fine
			_station_receipt.patrol_waived = patrol_waived
			_station_receipt.patrol_debited = patrol_debited
			_escort_to_station()
			return
		hud.show_crash_result(receipt, patrol_fine, patrol_waived)
		if not car.is_aircraft and car.damage >= CRANE_RECOVERY_DAMAGE:
			if car.damage >= 1.0:
				_handoff_to_repair()
			else:
				hud.set_road_response("Continue or tow to repair?", false, true)
			return
	else:
		hud.show_message("Red light · Fine $2")
	_resume_road()


func _choosing_tow() -> bool:
	return _road_response is MetroAccidentResponse and not _road_crash.active


func _take_scene_crane() -> MetroCraneRecovery.Bodywork:
	var crane := (_road_response as MetroAccidentResponse).crane
	crane.model.reparent(track)
	_clear_road_response()
	return crane


func _handoff_to_repair() -> void:
	_dispatch_metro_crane(_take_scene_crane())


func _escort_to_station() -> void:
	var city := track as MetroCity
	if duty != null and not duty.completed:
		_interrupted_task = "Crash Rescue" if _metro_order == MetroOrder.CRASH_RESCUE else duty.get_script().TITLE
	elif city.active_service_mode != "free":
		_interrupted_task = VEHICLE_NAMES[vehicle_index]
	var crane := _take_scene_crane()
	_clear_shift()
	siren_on = false
	car.set_work_pose(0.0)
	car.set_taxi_occupied(false)
	city.clear_service()
	hud.clear_metro_navigation()
	_start_road_response(crane)


func _resume_road() -> void:
	_clear_road_response()
	_last_position = car.global_position
	_last_speed = 0.0
	_acceleration = 0.0
	_camera_initialized = false
	controls.clear_gamepad()
	_sample_road_controls(0.0)
	PhysicsServer3D.body_set_state(car.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, car.global_transform)
	car.freeze = false
	car.sleeping = false
	car.set_physics_process(true)
	hud.set_driving_enabled(car.damage < 1.0)
	if duty != null:
		duty.pause_tool(false)
	var city := track as MetroCity
	city.actors.refresh_traffic(car.global_position)
	city.invalidate_route()
	_update_metro_navigation(city, 0.0)
	hud.set_work_action(_free_drive_action())
	_sync_responder()


func _clear_road_response() -> void:
	if _road_response == null:
		return
	car.collision_layer = _response_layer
	car.collision_mask = _response_mask
	car.visible = true
	if _road_response is MetroAccidentResponse and _road_response.tow_target is MetroCity.CityActors.TrafficCar:
		_road_response.hide()
		get_tree().process_frame.connect(_road_response.queue_free, CONNECT_ONE_SHOT)
	else:
		_road_response.free()
	_road_response = null
	_wait_for_pedals = true
	hud.set_road_response("", false)


func _road_taken_over() -> bool:
	return _metro_crane != null or _road_crash.active or _road_response != null


func _update_metro_service(city: MetroCity, delta: float) -> void:
	var service := city.step_service(car, delta, metro_rules_active and _traffic_rules.waiting)
	hud.set_metro_service_status(service.hud_status)
	if service.hud_status.is_empty():
		return
	if metro_rules_active and service.get("earned_delta", 0) > 0:
		var delivered := city.taxi_service.delivered_total if city.active_service_mode == "taxi" else city.bus_service.delivered_total
		metro_wallet.earn(_metro_income_base + delivered, city.active_service_mode, service.earned_delta)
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
	state["repair_available"] = _can_request_metro_repair_navigation()
	if duty != null:
		var preview := not city.repair_navigation_active and duty.can_cycle_stop()
		state["mode_button_label"] = "NEXT STOP" if preview else ""
		if preview and duty is ScooterPickup and state.enabled:
			state.poi_markers = state.poi_markers.duplicate()
			state.poi_markers.append(duty.alternate_marker())
		hud.set_map_heading(-car.global_basis.z)
	hud.set_metro_navigation(state)
	if state.just_arrived:
		audio.play_cue("stamp")
		hud.show_message("ARRIVED  ·  " + state.target_name.to_upper(), 2.0, false, state.stop_names)


func _can_repair() -> bool:
	if duty != null and _shift_wait == 0.0 and duty.locked:
		return false
	if (duty is MetroTowDuty or duty is MetroCraneTowDuty) and _shift_wait == 0.0 and duty.is_in_unload_bay(car.global_position) \
			and not _metro_crane_delivered and not (track as MetroCity).repair_navigation_active and car.damage < 1.0:
		return false
	if (car.is_aircraft and not duty is MetroFestivalDuty) or car.damage <= 0.0 or not car.grounded or car.linear_velocity.length() * 3.6 >= 1.0:
		return false
	if track is MetroCity:
		return (track as MetroCity).encloses_repair_vehicle(car)
	return car.damage < 1.0 and _port_exploration() and VEHICLE_IDS[vehicle_index] == "family_sedan" and PortLayout.REPAIR_BAY.encloses(car.road_footprint())


func _free_drive_action() -> String:
	if _choosing_tow():
		return "CONTINUE"
	if _road_response != null:
		return "SKIP" if _road_response.can_skip else ""
	if _metro_crane != null or _road_crash.active:
		return ""
	if _repair_remaining > 0.0:
		return "CANCEL  %.1fs" % _repair_remaining
	if _can_repair():
		return "REPAIR"
	if duty != null and _shift_wait == 0.0:
		return duty.action_label
	if free_drive and track is MetroCity:
		var city := track as MetroCity
		if city.near_rail_entry(car.global_position):
			return "DRIVE METRO"
		if city.near_plaza_lookout(car.global_position):
			return "PANORAMA"
		if _tank_weapons != null and car.damage < 1.0:
			return "FIRE"
	if track is SunlitRoom and (track as SunlitRoom).near_lookout(car.global_position):
		return "PANORAMA"
	return ""


func _operate() -> void:
	if _road_response != null:
		if not running:
			return
		if _choosing_tow():
			_resume_road()
		elif _road_response.can_skip:
			_road_response.skip()
			if duty != null and not duty.completed:
				duty.sync_cargo(car)
			_finish_road_response()
		return
	if city_rail != null or _metro_crane != null or _road_crash.active:
		return
	if flight != null:
		match flight.phase:
			Flight.Phase.AIRBORNE: flight.request_landing()
			Flight.Phase.DRIVING: flight.request_takeoff()
		return
	if running:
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
		elif _tank_weapons != null and car.grounded and car.damage < 1.0:
			var basis := car.global_basis.orthonormalized()
			var pose := Transform3D(basis, car.work_tip_world() - basis * Weapons.CANNON_SOURCE_OFFSET)
			_tank_weapons.fire(pose, car.linear_velocity, false)
		return
	if running and free_drive and track is SunlitRoom:
		var room := track as SunlitRoom
		if room.near_lookout(car.global_position):
			toggle_pause()
			hud.orbit_requested.emit(true)
			hud.show_message("SUNLIT WINDOWSILL  ·  %d/%d ZONES  ·  %d/10 RELICS" % [room.visited_zones.size(), SunlitRoom.TOTAL_ZONES, room.relics_collected], 4.0)
		return
	if not running or duty == null or _shift_wait > 0.0:
		return
	if duty is MetroFestivalDuty and duty.can_signal():
		_honk()
		return
	var previous_siren := duty.wants_siren
	var previous_stage := duty.stage
	var was_locked := duty.locked
	var was_pumping := duty.pump_on
	duty.operate(car)
	_after_duty_action(previous_siren, previous_stage, was_locked, was_pumping)


func _after_duty_action(previous_siren: bool, previous_stage: int, was_locked: bool, was_pumping: bool) -> void:
	if vr_drive != null and was_locked and (not duty.locked or duty.completed):
		vr_drive.release_controls()
	if was_locked != duty.locked:
		if car.is_scooter and vr_drive == null:
			_update_metro_navigation(track as MetroCity, 0.0)
			hud.set_driving_enabled(not duty.locked)
			if was_locked:
				_wait_for_pedals = true
				_sample_road_controls(0.0)
		car.freeze = duty.locked
		if duty.locked:
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.speed_kph = 0.0
	if duty.completed:
		_complete_duty()
		return
	if previous_siren != duty.wants_siren:
		siren_on = duty.wants_siren
	if previous_siren != duty.wants_siren or was_locked != duty.locked or was_pumping != duty.pump_on:
		_sync_responder()
	if previous_stage != duty.stage:
		audio.play_cue("stamp")
	_update_duty_hud()


func _honk() -> void:
	if not hud.can_honk():
		return
	audio.play_horn()
	if running and duty is MetroFestivalDuty and not duty.completed:
		duty.operate(car)
		_update_duty_hud()
	if running and free_drive and track is MetroCity:
		var response := (track as MetroCity).handle_horn(car.global_position)
		if response.excited_count > 0:
			hud.show_message("TAXI!  ·  " + String(response.nearest_name).to_upper())


func _advance_siren_hold(delta: float, brake_only: bool) -> void:
	if not brake_only or not RaceAudio.SIRENS.has(VEHICLE_IDS[vehicle_index]):
		_siren_brake_time = 0.0
	elif _siren_brake_time < SIREN_HOLD_SECONDS:
		_siren_brake_time += delta
		if _siren_brake_time >= SIREN_HOLD_SECONDS or is_equal_approx(_siren_brake_time, SIREN_HOLD_SECONDS):
			_siren_brake_time = SIREN_HOLD_SECONDS
			_toggle_siren()


func _responder_driving() -> bool:
	if vr_drive != null:
		return not vr_drive.paused and not vr_drive.needs_recovery()
	return running and city_rail == null and _metro_crane == null


func _toggle_siren() -> void:
	if _responder_driving() and not _road_taken_over() and RaceAudio.SIRENS.has(VEHICLE_IDS[vehicle_index]):
		siren_on = not siren_on
		_sync_responder()


func _sync_responder() -> void:
	var driving := _responder_driving()
	if not driving or _road_taken_over():
		_siren_brake_time = 0.0
	if duty is MetroPatrolDuty:
		duty.siren_on = siren_on
	if _road_response != null:
		car.set_beacons(false)
		audio.set_responder_audio("patrol_car", running and not _road_response.can_skip, false)
		hud.set_responder_controls(false, false, siren_volume, siren_muted)
		return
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


func _sample_road_controls(delta: float) -> void:
	controls.sample(delta, _uses_road_gamepad())
	if _wait_for_pedals:
		_wait_for_pedals = controls.throttle != 0.0 or controls.brake != 0.0
		controls.throttle = 0.0
		controls.brake = 0.0


func _process(delta: float) -> void:
	vr_ble_host.poll()
	if _vr_stereo != null:
		_update_vr(delta)
		_publish_vr_state()
		return
	if hud.is_vr_overlay():
		_publish_vr_state()
	if city_rail != null:
		if not city_rail.paused:
			(track as MetroCity).update_city(city_rail.camera.global_position, delta)
		audio.score.update_score(&"paused" if city_rail.paused else &"drive", 0.0, delta)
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
		audio.soundscape.update_destination(DESTINATION_SOUNDS[hud.selected_flight_map] if active else &"", delta)
		audio.update_vehicle_effects(car, on_road, delta)
		audio.update_car(speed_kph, load, drift, active, delta, flight.vehicle != null)
		audio.score.update_score(&"paused" if flight.paused else &"drive", smoothstep(28.0, 100.0, speed_kph), delta)
		return
	_sample_road_controls(delta)
	hud.set_opposite_bottom(controls.opposite_bottom)
	hud.update_steering_preview(controls)
	_phase += delta
	_update_camera(delta)
	audio.update_vehicle_effects(car, running, delta)
	audio.update_car(car.speed_kph, car.engine_load, car.drift_strength, running, delta, car.damage < 1.0)
	var music_context := &"garage"
	var destination := &""
	if running:
		music_context = &"drive"
		hud.update_state(car.speed_kph, lap_time, car.drift_strength, car.global_position)
		destination = DESTINATION_SOUNDS[hud.selected_free_drive_map]
		if track is MetroCity and (_road_response == null or _road_crash.active):
			var city := track as MetroCity
			city.update_city(car.global_position, delta)
			if _road_crash.active:
				if not _traffic_rules.approach.is_empty():
					var inbound := -Vector2(_traffic_rules.approach.dir)
					var approach_velocity := _road_crash.approach_velocity
					var forward := Vector2(approach_velocity.x, approach_velocity.z).dot(inbound)
					if forward > 0.0 and _traffic_rules.advance(car, city.actors, delta, siren_on):
						_issue_red_ticket()
					_traffic_rules.reset_approach()
					hud.set_rules_signal(-1, 0, false)
			elif _metro_crane == null:
				if metro_rules_active:
					_update_traffic_rules(city, delta)
				elif duty == null:
					_update_metro_service(city, delta)
				if _road_response == null:
					_update_metro_navigation(city, delta)
				if _metro_crane_delivered and not city.encloses_repair_vehicle(car):
					_metro_crane_delivered = false
				hud.set_metro_crane(_can_request_metro_crane(), "")
		elif track is SunlitRoom:
			(track as SunlitRoom).update_exploration(car.global_position)
		elif _port_exploration():
			_update_market_radio(delta)
		if free_drive:
			_update_free_drive_hud()
		hud.set_work_action(_free_drive_action())
	elif _started and not finished:
		music_context = &"paused"
	audio.score.update_score(music_context, smoothstep(28.0, 100.0, car.speed_kph), delta)
	audio.soundscape.update_destination(destination, delta)


func _crane_camera_pose(origin: Vector3, delta: float) -> Transform3D:
	var length := car.global_position.distance_to(_metro_crane.global_position)
	var subject := car.global_position.lerp(_metro_crane.global_position, minf(0.46, 7.0 / maxf(1.0, length))) + Vector3.UP * 1.6
	var rear := -_metro_crane.global_basis.z * (5.0 + minf(length * 0.15, 2.0))
	var side := _metro_crane.global_basis.x * (7.5 + minf(length * 0.13, 2.6))
	var eye := _clear_camera_position(subject, subject + rear + side + Vector3.UP * 4.4)
	if eye.distance_squared_to(subject) < 45.0:
		var opposite := _clear_camera_position(subject, subject + rear - side + Vector3.UP * 4.4)
		if opposite.distance_squared_to(subject) > eye.distance_squared_to(subject):
			eye = opposite
	var position := origin.lerp(eye, 1.0 - exp(-7.0 * delta))
	return Transform3D(Basis.looking_at(subject - position), position)


func _update_camera(delta: float) -> void:
	if _road_response != null:
		if not _road_response is MetroStationEscort:
			car.visible = true
		_road_response.frame_camera(camera, is_zero_approx(_motion_scale))
		if controls.opposite_bottom:
			camera.rotate_object_local(Vector3.BACK, PI)
		return
	if hud.orbit.visible:
		hud.orbit.place_camera(camera, car, controls.visual_roll)
		return
	if _metro_crane != null:
		camera.global_transform = _crane_camera_pose(camera.global_position, delta)
		camera.fov = lerpf(camera.fov, 62.0 + _fov_offset, 1.0 - exp(-7.0 * delta))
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
	if car.is_scooter and car.scooter.handoff_active:
		camera.fov = 46.0
		camera.global_transform = _scooter_handoff_pose(get_viewport().get_visible_rect().size.aspect())
		camera.rotate_object_local(Vector3.BACK, controls.visual_roll)
		car.visible = true
		_camera_initialized = false
		return
	if not running:
		var subject := car.global_position + Vector3.UP * ((0.68 if tall else 0.32) * car.chase_scale)
		var eye := subject + (right * 4.45 + forward * 5.65 + Vector3.UP * 0.97) * car.chase_scale
		if car.is_scooter:
			subject = car.global_position + Vector3.UP * 0.19
			eye = subject + right * 3.6 + forward * 1.87 + Vector3.UP * 0.72
		elif tall:
			eye = subject + right * 5.85 + forward * 6.05 + Vector3.UP * 1.46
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
	var road_forward := -car.global_basis.z
	var target_position: Vector3
	var look_target: Vector3
	if camera_mode == 0:
		target_position = car.global_transform * car.cockpit_eye
		look_target = target_position + road_forward * 30.0 + Vector3.DOWN * 0.8
		if duty is MetroFireDuty and duty.pump_on:
			look_target = duty.hose_focus()
	else:
		var framing := _chase_framing(forward, right, tall, speed_ratio)
		target_position = framing[0]
		look_target = framing[1]
	var side_motion := right * (sin(_phase * 27.0) * 0.025 + clampf(car.slip_angle, -0.65, 0.65) * 0.30) * car.drift_strength
	var acceleration_motion := -forward * clampf(_acceleration * 0.016, -0.20, 0.15)
	_impact_offset = _impact_offset.lerp(Vector3.ZERO, 1.0 - exp(-28.0 * delta))
	if _impact_offset.length_squared() < 0.000004:
		_impact_offset = Vector3.ZERO
	_impact_strength = move_toward(_impact_strength, 0.0, delta * 4.5)
	hud.set_impact_feedback(_impact_strength * _effect_intensity, clampf(-_impact_offset.dot(right) / 0.10, -1.0, 1.0))
	target_position += (side_motion + acceleration_motion) * _motion_scale
	if not _camera_initialized or camera_mode == 0 or _camera_base.distance_to(target_position) > 30.0:
		_camera_base = target_position
	else:
		_camera_base = _camera_base.lerp(target_position, 1.0 - exp(-12.0 * delta))
	camera.global_position = _camera_base + _impact_offset * _motion_scale
	if camera_mode == 1:
		var camera_anchor := car.global_position + Vector3.UP * ((1.45 if tall else 0.9) * car.chase_scale)
		camera.global_position = _clear_camera_position(camera_anchor, camera.global_position)
	camera.look_at(look_target, Vector3.UP)
	camera.rotate_object_local(Vector3.BACK, controls.visual_roll)
	var target_fov := (72.0 if camera_mode == 0 else 63.0) + _fov_offset + speed_ratio * 10.0 * _motion_scale
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-5.0 * delta)) if _camera_initialized else target_fov
	_camera_initialized = true
	car.visible = camera_mode != 0


func _chase_framing(forward: Vector3, right: Vector3, tall: bool, speed_ratio: float) -> Array[Vector3]:
	var road_forward := -car.global_basis.z
	var target_position: Vector3
	var look_target: Vector3
	var travel := car.linear_velocity.slide(Vector3.UP)
	var chase_forward := forward
	if travel.length_squared() > 16.0:
		chase_forward = forward.lerp(travel.normalized(), 0.28 * _motion_scale).normalized()
	chase_forward = chase_forward * road_forward.slide(Vector3.UP).length() + Vector3.UP * road_forward.y
	target_position = car.global_position - chase_forward * ((8.1 if tall else 6.55) * car.chase_scale + speed_ratio * 0.8) + Vector3.UP * ((4.0 if tall else 3.05) * car.chase_scale)
	look_target = car.global_position + road_forward * 6.3 + Vector3.UP * 0.64 * car.chase_scale
	if duty is MetroCraneTowDuty:
		target_position = car.global_position - chase_forward * 14.5 + Vector3.UP * 5.25
		look_target = car.global_position + road_forward + Vector3.UP * 0.5
	elif duty is MetroBaggageDuty and duty.work_done > 0:
		target_position = car.global_position - chase_forward * 12.0 + Vector3.UP * 5.5
		look_target = car.global_position + road_forward * 1.8
	elif (duty is MetroMixerDuty or duty is MetroBroadcastDuty) and duty.locked:
		target_position = car.global_position + right * 6.0 - forward * 7.0 + Vector3.UP * 4.0
		look_target = car.global_position + Vector3.UP * 1.5
	elif duty is MetroFireDuty and duty.pump_on:
		var fire: Vector3 = duty.hose_focus()
		var aim := (fire - car.global_position).slide(Vector3.UP).normalized()
		look_target = fire.lerp(car.global_position, 0.33)
		target_position = look_target - aim * 7.3 + aim.cross(Vector3.UP) * 2.8 + Vector3.UP * 5.3
	elif duty is MetroExcavatorDuty and duty.locked:
		look_target = duty.bays[mini(duty.stage, duty.bays.size() - 1)].global_position + Vector3(0, 0.9, -1.0)
		target_position = look_target + Vector3(0.0, 7.3, 5.5)
	elif duty is MetroBucketDuty and duty.locked:
		var lamp: Vector3 = duty.site.lamps[duty.stage].global_position
		look_target = car.global_position.lerp(lamp, 0.60)
		target_position = look_target - right * 5.2 - forward * 5.6 + Vector3.UP * 1.4
	elif duty is MetroMobileCraneDuty and duty.locked:
		var frame: Transform3D = duty.work_frame()
		look_target = frame * Vector3(0.0, 0.9, -1.3)
		target_position = look_target + frame.basis * Vector3(-5.4, 9.4, 3.6)
	if (duty is MetroTowDuty or duty is MetroCraneTowDuty) and duty.stage == 0:
		var to_bay := duty.target_position - car.global_position
		var behind := -forward.dot(to_bay)
		var backing := smoothstep(-4.0, 1.0, behind) * (1.0 - smoothstep(20.0, 33.0, to_bay.length()))
		backing *= 1.0 - smoothstep(4.5, 10.0, absf(to_bay.dot(right)))
		var eye := duty.target_position - forward * 19.0 - right * 4.5 + Vector3.UP * 10.0
		target_position = target_position.lerp(eye, backing)
		look_target = look_target.lerp(car.global_position + to_bay * 0.55 - forward * 4.0, backing)
	return [target_position, look_target]


func _scooter_handoff_pose(aspect: float) -> Transform3D:
	var pickup := duty as ScooterPickup
	var subject := car.global_position.lerp(pickup.counter, 0.39) + Vector3.UP * 1.17
	var rear := pickup.bay.global_basis.z
	var side := pickup.bay.global_basis.x
	var position := subject + (rear * 8.65 - side * 3.2 + Vector3.UP * 1.66) * maxf(1.0, 1.55 / aspect)
	return Transform3D(Basis.looking_at(subject - position), position)


func _remote_follow_pose(delta: float) -> Transform3D:
	var follow_camera := _vr_stereo.flight_viewport.get_camera_3d()
	if _metro_crane != null:
		follow_camera.fov = 64.0
		return _crane_camera_pose(follow_camera.global_position, delta)
	if car.is_scooter and car.scooter.handoff_active:
		follow_camera.fov = 46.0
		_camera_initialized = false
		return _scooter_handoff_pose(Vector2(_vr_stereo.flight_viewport.size).aspect())
	follow_camera.fov = 64.0
	var on_road := vr_drive.uses_road_controls()
	var body: Node3D = car if on_road else vr_drive.plane
	var direction := -body.global_basis.z
	var forward := direction.slide(Vector3.UP).normalized()
	var center := body.global_position
	var tall := vehicle_index == 3 or vehicle_index == 4
	var anchor := center + Vector3.UP * ((1.45 if tall else 0.9) * car.chase_scale)
	var eye: Vector3
	var target: Vector3
	if not on_road:
		eye = center + (-forward * 10.0 + Vector3.UP * (4.0 - 2.5 * direction.y)) * car.chase_scale
		target = center + (direction * 2.3 + Vector3.UP * 0.42) * car.chase_scale
	else:
		var right := forward.cross(Vector3.UP)
		var framing := _chase_framing(forward, right, tall, clampf(car.speed_kph / 145.0, 0.0, 1.0))
		eye = framing[0]
		target = framing[1]
		if duty is MetroForkliftDuty and duty.locked:
			target = center.lerp(car.work_tip_world(), 0.65) + Vector3.UP * 0.5
			eye = target - forward * 5.5 + right * 4.6 + Vector3.UP * 2.3
		elif car.reverse_gear and (duty == null or not duty.locked):
			var reach := maxf(eye.distance_to(anchor), 8.0 * car.chase_scale)
			eye = anchor + (Vector3.UP * 0.85 - forward) * reach
			target = center - forward * 2.0 * car.chase_scale
	var snap := not _camera_initialized or delta == 0.0 or _camera_base.distance_to(eye) > 30.0
	var blend := 1.0 if snap else 1.0 - exp(-9.0 * delta)
	_camera_base = _camera_base.lerp(eye, blend)
	_follow_target = _follow_target.lerp(target, blend)
	_camera_initialized = true
	var position := _clear_camera_position(anchor, _camera_base)
	return Transform3D(Basis.looking_at(_follow_target - position), position)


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


func start_run() -> void:
	if running or finished:
		return
	if not _started and track is MetroCity:
		var id: String = VEHICLE_IDS[vehicle_index]
		var delivery_duty := car.is_scooter and not free_drive
		(track as MetroCity).configure_vehicle(id, _driving_preferences.traffic_density(delivery_duty), delivery_duty)
		metro_rules_active = _driving_preferences.values[&"metro_rules"] == 1
		if metro_rules_active:
			car.road_contact.connect(_on_road_contact)
			_metro_income_base = metro_wallet.last_income_id
			_traffic_rules = MetroTrafficRules.new(car)
			(track as MetroCity).guidance.build_rules_signs(MetroTrafficRules.CAMERA_IDS)
			hud.set_metro_wallet(metro_wallet)
		if not free_drive or METRO_JOBS.has(id):
			_build_duty()
			hud.set_duty_hud(true)
			_update_duty_hud()
		elif id == "parade_tank":
			_tank_weapons = Weapons.new()
			_tank_weapons.world = track
			_tank_weapons.muzzle_anchor = car
			_tank_weapons.collision_mask = car.collision_mask
			_tank_weapons.exclusions = [car.get_rid()]
			_tank_weapons.effect_intensity = _effect_intensity
			_tank_weapons.cannon_fired.connect(audio.play_cannon)
			_tank_weapons.impact.connect(audio.play_impact)
			track.add_child(_tank_weapons)
		(track as MetroCity).actors.refresh_traffic(car.global_position)
	car.freeze = _road_response != null or _metro_crane != null or _repair_remaining > 0.0 or (duty != null and _shift_wait == 0.0 and duty.locked) or (destination_trial != null and destination_trial.countdown > 0.0)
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
		duty.pause_tool(_road_response != null)
	if not _started:
		audio.play_cue("go")
	_started = true
	running = true
	audio.market_radio.stream_paused = false
	car.set_physics_process(_metro_crane == null and _road_response == null)
	hud.show_overlay("hidden")
	hud.set_driving_enabled(_road_response == null and _metro_crane == null and _wreck_elapsed < 0.0 and _repair_remaining == 0.0
		and not (car.is_scooter and car.scooter.handoff_active))
	_sync_responder()
	hud.update_state(car.speed_kph, lap_time, car.drift_strength, car.global_position)
	if track is MetroCity and not _road_taken_over():
		var city := track as MetroCity
		if duty == null:
			_update_metro_service(city, 0.0)
		_update_metro_navigation(city, 0.0)


func toggle_pause() -> void:
	if _vr_stereo != null:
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
	if metro_rules_active:
		_save_road_progress()
	var parked_pose := car.global_transform
	_paused_velocity = car.linear_velocity
	_paused_angular_velocity = car.angular_velocity
	running = false
	audio.market_radio.stream_paused = true
	track.process_mode = Node.PROCESS_MODE_DISABLED
	if duty != null:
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
	if flight != null:
		hud.set_driving_enabled(false)
		flight.restart(true)
		if flight.world is MetroCity:
			(flight.world as MetroCity).actors.refresh_traffic(flight.plane.global_position)
		audio.reset_vehicle_effects()
		hud.show_overlay("flight")
		_update_flight_hud(flight.uses_road_controls())
		return
	_prepare_attempt()
	start_run()


func switch_view() -> void:
	if _wreck_elapsed >= 0.0 or _road_taken_over() or (car.is_scooter and car.scooter.handoff_active):
		return
	camera_mode = 1 - camera_mode
	_camera_initialized = false
	hud.set_view_label("FIRST PERSON" if camera_mode == 0 else "CHASE CAM")


func _calibrate() -> void:
	if flight != null:
		flight.calibrate()
		return
	controls.calibrate()
	hud.show_message("WHEEL CENTRED")


func _toggle_motion() -> void:
	_driving_preferences.adjust(&"camera_motion", 1 if is_zero_approx(_motion_scale) else -1)
	_commit_driving_preferences()


func _apply_graphics_preferences() -> void:
	var values := _driving_preferences.values
	var quality := values[&"graphics_quality"]
	var viewport := get_viewport()
	var scale_3d: float = ProjectSettings.get_setting_with_override("rendering/scaling_3d/scale")
	if OS.has_feature("android"):
		scale_3d = [0.4, 0.5, 0.75][quality]
		viewport.msaa_3d = Viewport.MSAA_DISABLED
	else:
		if quality == DrivingPreferences.GraphicsQuality.LOW:
			scale_3d *= 0.7
		viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	viewport.scaling_3d_scale = scale_3d
	_sun.shadow_enabled = quality != DrivingPreferences.GraphicsQuality.LOW
	Engine.max_fps = DrivingPreferences.FRAME_LIMITS[values[&"frame_limit"]]


func _apply_driving_preferences() -> void:
	var values := _driving_preferences.values
	var previous_zh := AppLocale.is_zh()
	AppLocale.set_mode(values[&"language"])
	controls.steering_sensitivity = values[&"steering_sensitivity"] / 100.0
	controls.steering_deadzone = deg_to_rad(values[&"steering_deadzone"])
	_motion_scale = values[&"camera_motion"] / 100.0
	_fov_offset = float(values[&"field_of_view"])
	_apply_graphics_preferences()
	_effect_intensity = _driving_preferences.effect_scale()
	car.set_effect_intensity(_effect_intensity)
	track.crash_effect_intensity = _effect_intensity
	if _metro_crane != null:
		_metro_crane.refresh_beacons()
	if _tank_weapons != null:
		_tank_weapons.effect_intensity = _effect_intensity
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
	if car.is_scooter:
		return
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
	if car.is_scooter:
		return
	var id: String = VEHICLE_IDS[vehicle_index]
	var fitted := not bool(_record.get_value("exterior", id, false))
	car.set_exterior(fitted)
	_record.set_value("exterior", id, fitted)
	_save_record()
	_apply_player_paint()


func _on_road_contact(target: PhysicsBody3D, player_velocity: Vector3, other_velocity: Vector3, normal: Vector3, point: Vector3) -> void:
	if not running or car.freeze or city_rail != null or _metro_crane != null:
		return
	var previous := _road_crash.involved.size()
	_road_crash.contact(target, player_velocity, other_velocity, normal, point)
	if _road_crash.involved.size() == previous:
		if other_velocity.dot(normal) > maxf(0.0, -player_velocity.dot(normal)):
			_externally_moved = true
		return
	(track as MetroCity).actors.hold_for_crash(target)
	if previous == 0:
		var metres := (car.global_position - _last_position).slide(Vector3.UP).length()
		_count_safe_metres(metres, player_velocity, get_physics_process_delta_time())
		if not _traffic_rules.approach.is_empty() and Vector2(normal.x, normal.z).dot(-_traffic_rules.approach.dir) > 0.0:
			_traffic_rules.defer_after_push()
		car.set_controls(0.0, 0.0, 1.0)
		hud.set_driving_enabled(false)
		hud.set_road_response("Checking collision", false)


func _single_view_driving() -> bool:
	return vr_drive != null and vr_drive.single_view and not vr_drive.paused


func _on_free_drive_impact(target: PhysicsBody3D, strength: float, normal: Vector3) -> void:
	if not (running or _single_view_driving()) or city_rail != null:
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
	if duty is ScooterPickup and _shift_wait == 0.0 and absf(normal.y) < 0.6:
		duty.register_impact(effective_strength / car.mass)
		if duty.quality > 0.0 and _clean_streak > 0:
			_clean_streak = 0
			hud.set_clean_streak(0)
	var previous_damage := car.damage
	var contact := car._impact_contact
	car.resolve_free_drive_impact(effective_strength, target, normal)
	if not target.has_method(&"apply_crash_impact") and effective_strength / car.mass >= 2.6 and contact.is_finite():
		track.spawn_impact_feedback(contact, normal, car.damage >= 1.0)
	if vr_drive != null:
		return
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
	if not (running or _single_view_driving()) or impact < 0.7:
		return
	if metro_rules_active and not _road_crash.active and direction.dot(-car.global_basis.z) > 0.3:
		_traffic_rules.defer_after_push()
	_apply_impact_kick(direction, clampf(impact * 0.020, 0.03, 0.24))
	_impact_strength = maxf(_impact_strength, clampf(impact / 12.0, 0.0, 1.0))
	if absf(direction.y) < 0.6 and duty != null and not duty is ScooterPickup and _shift_wait == 0.0:
		duty.register_impact(impact)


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


func _complete_duty() -> void:
	duty.process_mode = Node.PROCESS_MODE_DISABLED
	duty.stop_tool()
	for sign: Label3D in duty.find_children("*", "Label3D", true, false):
		sign.hide()
	(track as MetroCity).clear_activity_destination(false)
	var quality := roundi(duty.quality * duty.quality_scale())
	_shift_jobs_completed += 1
	if metro_rules_active:
		metro_wallet.earn(_metro_income_base + _shift_jobs_completed, "duty", MetroWallet.DUTY_PAY)
	_clean_streak = _clean_streak + 1 if quality == 0 else 0
	_shift_wait = _shift_random.randf_range(3.0, 6.0)
	car.set_work_pose(0.0)
	car.freeze = false
	siren_on = false
	hud.set_clean_streak(_clean_streak)
	hud.set_duty_progress("Clean job" if _clean_streak > 0 else "Job complete", "%s  ·  %d" % [AppLocale.t("Completed jobs"), _shift_jobs_completed],
		duty.work_label, duty.quality_label, "", Vector3.ZERO, false)
	_sync_responder()
	audio.play_cue("record" if _clean_streak > 1 else "finish")


func _assign_next_shift_order() -> void:
	var previous := duty
	if previous is ScooterPickup:
		previous.end_shift()
		duty = ScooterPickup.new(car, previous.dispatch)
	else:
		_select_duty()
	track.remove_child(previous)
	previous.queue_free()
	_build_duty()
	lap_time = 0.0
	siren_on = duty.wants_siren
	car.freeze = duty.locked
	_update_duty_hud()
	_sync_responder()
	if _shift_wait > 0.0:
		return
	hud.show_message("NEW WORK ORDER")
	audio.play_cue("split")


func _show_result(new_record: bool) -> void:
	finished = true
	running = false
	siren_on = false
	car.freeze = true
	car.set_controls(0.0, 0.0, 0.0)
	car.set_physics_process(false)
	_stop_driving_feedback()
	hud.set_driving_enabled(false)
	_sync_responder()
	hud.show_overlay("result")
	audio.play_cue("record" if new_record else "finish")


func _save_record() -> void:
	var error := _record.save(record_path)
	if error != OK:
		push_error("Could not save race records: %s" % error_string(error))


func _uses_road_gamepad() -> bool:
	return running and city_rail == null and not _road_taken_over() and not OS.has_feature("mobile")


func _input(event: InputEvent) -> void:
	if _vr_stereo != null and not hud.single_view and not _vr_menu_open() and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_vr_tracking.look_delta(event.relative)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion and _uses_road_gamepad():
		controls.set_gamepad_axis(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and metro_rules_active:
		_save_road_progress()
		metro_wallet.settle_all()
		return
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
	if _vr_stereo != null:
		if not _vr_menu_open():
			_toggle_vr_pause()
		return
	if city_rail == null and running:
		toggle_pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if running and (_road_response != null or _road_crash.active) and event.physical_keycode not in [KEY_ESCAPE, KEY_P, KEY_F, KEY_R, KEY_K]:
		get_viewport().set_input_as_handled()
		return
	if _vr_stereo != null:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P: _toggle_vr_pause()
			KEY_T: _center_vr_view()
			_: return
		get_viewport().set_input_as_handled()
		return
	if hud.orbit.visible:
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_orbit()
		get_viewport().set_input_as_handled()
		return
	if hud.is_editing_preferences():
		if event.physical_keycode == KEY_ESCAPE:
			hud.close_preferences()
		get_viewport().set_input_as_handled()
		return
	if hud._overlay_kind == "metro_wallet":
		if event.physical_keycode in [KEY_ESCAPE, KEY_P]:
			hud.close_metro_wallet()
		get_viewport().set_input_as_handled()
		return
	if hud._overlay_kind == "metro_station":
		match event.physical_keycode:
			KEY_ESCAPE: _leave_road()
			KEY_R: restart_run()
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
			if get_viewport().gui_get_focus_owner() is Button:
				return
			if finished:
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

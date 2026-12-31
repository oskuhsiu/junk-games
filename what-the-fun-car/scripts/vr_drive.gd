extends "res://scripts/airplane_flight.gd"

const Dashboard = preload("res://scripts/vr_dashboard.gd")
const BleHost = preload("res://scripts/vr_ble_host.gd")
const Protocol = preload("res://scripts/vr_ble_protocol.gd")
const MetroCity = preload("res://scripts/metro_city.gd")
const SINGLE_VIEW_PARTICLE_DENSITY := 0.125

var _host: BleHost
var _dashboard: Dashboard
var single_view := false
var _wait_for_release := false
var flyable: bool
var work_ready := false
var _spawn: Transform3D


func _init(car: ArcadeCar, track: MetroCity, host: BleHost, can_fly: bool) -> void:
	vehicle = car
	world = track
	_host = host
	controls = MotionControls.new()
	controls.device_active = true
	motion_scale = 0.0
	flyable = can_fly
	_spawn = world.get_airfield_spawn_transform() if flyable else car.global_transform


func _ready() -> void:
	vehicle.damage_enabled = single_view
	if single_view:
		_set_particle_density(SINGLE_VIEW_PARTICLE_DENSITY)
	else:
		_dashboard = Dashboard.new()
		add_child(_dashboard)
	if flyable:
		_build_airframe()
		vehicle.model.visible = single_view
		_host.maneuver_requested.connect(_maneuver)
		_start_on_ground()
	else:
		_driving = true
		phase = Phase.DRIVING
		vehicle.visible = single_view
		set_physics_process(false)
	set_paused(true)


func release_vehicle() -> void:
	vehicle.damage_enabled = true
	if single_view:
		_set_particle_density(1.0)
	if flyable:
		super()


func _set_particle_density(density: float) -> void:
	vehicle.set_smoke_density(density)
	world.crash_particle_density = density


func needs_recovery() -> bool:
	return single_view and uses_road_controls() and not vehicle.is_aircraft and vehicle.damage >= 1.0


func _start_on_ground() -> void:
	if uses_road_controls():
		_leave_ground()
	vehicle.repair_damage()
	_velocity = Vector3.ZERO
	_obstacle_contacts.clear()
	plane.global_transform = _spawn
	plane.reset_physics_interpolation()
	_land(Vector3.UP)
	vehicle.visible = single_view
	crashed = false
	_landing_ready = false
	_wait_for_release = _host.accelerator_held()


func _maneuver(action: Protocol.ControlEvent) -> void:
	if paused or _wait_for_release or needs_recovery():
		return
	if action == Protocol.ControlEvent.TAKEOFF:
		request_takeoff()
	else:
		request_landing()


func _crash() -> void:
	crashed = true


func release_controls() -> void:
	_wait_for_release = _host.accelerator_held() or _host.pedals().y > 0.0
	vehicle.set_controls(0.0, 0.0, 1.0)


func brake_held() -> bool:
	return not _wait_for_release and _host.pedals().y > 0.0


func sample_controls() -> Vector2:
	var axes := _host.axes()
	var pedals := _host.pedals()
	controls.drive_tier = _host.drive_tier(vehicle.forward_gears)
	if not _host.remote_input_active():
		pedals.y = 1.0
		if not _host.connected and not OS.has_feature("mobile"):
			axes.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
			axes.y = float(Input.is_physical_key_pressed(KEY_I)) - float(Input.is_physical_key_pressed(KEY_K))
			pedals.x = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
			for tier in range(vehicle.forward_gears, 1, -1):
				if Input.is_action_pressed(MotionControls.THROTTLE_ACTIONS[tier - 1]):
					controls.drive_tier = tier
					pedals.x = 1.0
					break
			pedals.y = float(pedals.x == 0.0 or Input.is_physical_key_pressed(KEY_SPACE))
	if _wait_for_release:
		_wait_for_release = _host.accelerator_held() or (not flyable and _host.pedals().y > 0.0)
		pedals = Vector2.DOWN
	controls.steering = axes.x
	controls.throttle = pedals.x
	controls.brake = pedals.y
	return axes


func _physics_process(delta: float) -> void:
	if paused or needs_recovery():
		return
	var body := vehicle as Node3D if uses_road_controls() else plane as Node3D
	if crashed or body.global_position.y < -8.0:
		_start_on_ground()
	var axes := sample_controls()
	if uses_road_controls():
		if phase == Phase.TAKEOFF and _host.accelerator_held():
			controls.throttle = 1.0
			controls.brake = 0.0
		_drive(delta)
	else:
		_fly(axes, delta)
		_wrap_airspace()
		if uses_road_controls():
			vehicle.visible = single_view
			_wait_for_release = _host.accelerator_held()
		elif single_view:
			vehicle.advance_flight_visual(delta)


func _process(delta: float) -> void:
	if paused:
		return
	var location := vehicle.global_position if uses_road_controls() else plane.global_position
	(world as MetroCity).update_city(location, delta)


func eye_pose(angles: Vector3) -> Transform3D:
	var body := vehicle as Node3D if uses_road_controls() else plane as Node3D
	var seat := Transform3D(Basis.looking_at(-body.global_basis.z), body.global_transform * vehicle.cockpit_eye)
	_dashboard.global_transform = seat
	_dashboard.update(controls.steering, speed_kph(), ready_action())
	return seat * Transform3D(Basis.from_euler(angles), Vector3.ZERO)


func ready_action() -> String:
	if flyable and not _wait_for_release:
		if can_takeoff():
			return AppLocale.t("TAKE OFF")
		elif can_land():
			return AppLocale.t("LANDING")
	return ""


func speed_kph() -> float:
	return vehicle.speed_kph if uses_road_controls() else airspeed * 3.6


func gear() -> String:
	if not uses_road_controls():
		return ""
	return "R" if vehicle.reverse_gear else "D%d" % controls.drive_tier


func set_paused(value: bool) -> void:
	super(value)
	if not value:
		release_controls()

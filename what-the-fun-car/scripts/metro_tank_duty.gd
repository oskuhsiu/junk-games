extends "res://scripts/fleet_duty.gd"

const Layout = preload("res://scripts/metro_city_layout.gd")
const TITLE := "Balloon Cannon Parade"
const VARIANTS := [
	[Vector2(60, 26), Vector2(60, -29), Vector2(60, -115)],
	[Vector2(60, -15), Vector2(60, -104), Vector2(60, -183)],
	[Vector2(60, 2), Vector2(60, -60), Vector2(-19, -60)],
	[Vector2(60, 60), Vector2(126, 60), Vector2(191, 60)],
]
const BAY_SIZE := Vector2(20.0, 30.0)
const PARADE_WAVES := [[16, 40, 64], [16, 64, 40], [40, 16, 64], [40, 64, 16]]
const PARADE_BAY_SIZE := Vector2(12, 22)
const COLORS := [Color("ffc445"), Color("fc5678"), Color("32dcca")]
const FLIGHT_TIME := 0.32
const CHAIN_RADIUS := 4.0

var _route: Array[Transform3D] = []
var _bay_size := BAY_SIZE
var _bay: Node3D
var _balloons: Array[Node3D] = []
var _shell: MeshInstance3D
var _origin: Vector3
var _flight := 0.0
var _clock := 0.0
var _spread := 0.0
var _chain := false


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Layout.SPAWN)


func order_spawn() -> Transform3D:
	return spawn_transform() if district.is_empty() else Layout.parade_pose(district, 0).translated(Vector3.UP * 0.76)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var variant := shift_seed % VARIANTS.size()
	if district.is_empty():
		var from := Vector2(Layout.SPAWN.x, Layout.SPAWN.z)
		for point: Vector2 in VARIANTS[variant]:
			_route.append(MetroCityRoads.road_pose(point, from.direction_to(point), 1.5))
			from = point
	else:
		_bay_size = PARADE_BAY_SIZE
		(track as MetroMap).reserve_work_lane(self, order_spawn().origin, Layout.parade_pose(district, 64.0).origin)
		var previous := 0
		for along: int in PARADE_WAVES[variant]:
			var pose := Layout.parade_pose(district, along)
			if along < previous:
				pose = pose.rotated_local(Vector3.UP, PI)
			_route.append(pose)
			previous = along
	_bay = make_bay_at(Transform3D.IDENTITY, "", _bay_size)
	var globe := SphereMesh.new()
	globe.radial_segments = 16
	globe.rings = 8
	for color: Color in COLORS:
		var balloon := BAY_PARTS.part(_bay, Vector3.ZERO, globe, BAY_PARTS.material(color))
		balloon.scale = Vector3(1.8, 2.2, 1.8)
		BAY_PARTS.cylinder(balloon, Vector3(0, -0.51, 0), 0.057, 0.10, color, 6)
		BAY_PARTS.block(balloon, Vector3(0, -0.77, 0), Vector3(0.019, 0.43, 0.019), Color.WHITE)
		_balloons.append(balloon)
	_shell = BAY_PARTS.part(self, Vector3.ZERO, globe, BAY_PARTS.material(LINE_COLOR))
	_shell.scale = Vector3.ONE * 0.48
	_shell.hide()
	_next_wave()


func _next_wave() -> void:
	_bay.global_transform = _route[stage].translated(Vector3.UP * 0.015)
	for balloon in _balloons:
		balloon.show()
	_float_balloons()
	guide_to(_bay, "Pop the balloons", "FIRE")
	detail = "Fire from the yellow zone"


func _float_balloons() -> void:
	_spread = 3.6 + 1.55 * sin(_clock * 1.7)
	for i in _balloons.size():
		var y := 4.6 + 0.35 * sin(_clock * 2.5 + i) + (0.8 if i == 0 else 0.0)
		_balloons[i].position = Vector3([0.0, -_spread, _spread][i], y, -10.0)


func vr_auto_work(car: ArcadeCar) -> void:
	operate(car)


func operate(car: ArcadeCar) -> void:
	if completed or _shell.visible or not inside_bay(car, _bay, _bay_size):
		return
	_chain = _spread <= CHAIN_RADIUS or not _balloons[0].visible
	_origin = car.work_tip_world()
	_flight = 0.0
	_shell.global_position = _origin
	_shell.show()
	play_tool("patrol_pop")
	action_label = ""
	detail = "Triple pop!" if _chain and _balloons[0].visible else "Shot away!"


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if _shell.visible:
		_flight = minf(1.0, _flight + delta / FLIGHT_TIME)
		_shell.global_position = _origin.lerp(_balloons[0].global_position, _flight) + Vector3.UP * (5.0 * _flight * (1.0 - _flight))
		if _flight == 1.0:
			_burst()
		return
	_clock += delta
	_float_balloons()
	if not inside_bay(car, _bay, _bay_size):
		detail = "Fire from the yellow zone"
	elif not _balloons[0].visible:
		detail = "Fire again for both!"
	elif _spread <= CHAIN_RADIUS:
		detail = "Fire now for all three!"
	else:
		detail = "Fire or wait for a cluster"


func _burst() -> void:
	_shell.hide()
	play_tool("postal_bell")
	for i in _balloons.size():
		var balloon := _balloons[i]
		if balloon.visible and (i == 0 or _chain):
			(_track as MetroMap).spawn_crash_debris(balloon.global_position, _bay.global_basis.z, COLORS[i], 0.29)
			balloon.hide()
			work_done += 1
	if not _chain:
		quality += 1
		action_label = "FIRE"
		return
	stage += 1
	if stage == _route.size():
		completed = true
		_bay.hide()
	else:
		_next_wave()


func describe_work() -> String:
	return "Balloons  ·  %d/%d" % [work_done, _route.size() * COLORS.size()]


func describe_quality(value: float) -> String:
	return "Extra shots  ·  %d" % roundi(value)

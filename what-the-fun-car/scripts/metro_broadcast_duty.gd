extends "res://scripts/fleet_duty.gd"

const TITLE := "Metro Live"
const SITES := [
	{"place": "Metro Plaza", "point": Vector3(-24, 0, 60)},
	{"place": "Apex Plaza", "point": Vector3(34, 0, -60)},
	{"place": "Midtown Cinema", "point": Vector3(114, 0, 60)},
	{"place": "Civic Gallery", "point": Vector3(-113, 0, 60)},
]
const VARIANTS := [[0, 1], [1, 2], [2, 3], [3, 0]]
const BAY_SIZE := Vector2(16, 12)
const TUNE_SECONDS := 1.6
const LIVE_SECONDS := 1.5

var pedals_released := false
var _route: Array
var _bay: Node3D
var _venue := ""
var _waves: Array[MeshInstance3D] = []
var _direction := 1.0
var _signal := 0.0
var _live := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-86, 0.76, 64))


func _venue_kind(index: int) -> String:
	return "transit" if index % 2 == 0 else "warehouse"


func order_spawn() -> Transform3D:
	if district.is_empty():
		return spawn_transform()
	var route: Array = VARIANTS[shift_seed % VARIANTS.size()]
	var kind := _venue_kind(route[0])
	var entrance: Vector2 = facility(kind).entrance
	var spawn := district_street_pose(kind, -15, 4.75, 0.76)
	return spawn.looking_at(Vector3(entrance.x, spawn.origin.y, entrance.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 6
	var glow := BAY_PARTS.material(SCENERY.MINT)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for index in 3:
		var wave := BAY_PARTS.part(self, Vector3.ZERO, ring, glow)
		wave.hide()
		_waves.append(wave)
	_route = VARIANTS[shift_seed % VARIANTS.size()]
	_next_segment()


func _next_segment() -> void:
	var index: int = _route[stage]
	_direction = 1.0 if index % 2 == 0 else -1.0
	var pose: Transform3D
	var area := Rect2()
	if district.is_empty():
		_venue = SITES[index].place
		pose = Transform3D(Basis.IDENTITY, SITES[index].point)
	else:
		var site := facility(_venue_kind(index))
		_venue = site.name
		pose = site.pose.translated_local(Vector3(0, 0.11, -12 if site.kind == "transit" else -7))
		area = MetroCityRoads.point_bounds(site.footprint)
	_bay = make_bay_at(pose, "TV", BAY_SIZE)
	guide_to(_bay, _venue, "RAISE DISH", [], area)
	detail = "Slow to 15 km/h in the bay"


func describe_work() -> String:
	return "Clips  ·  %d/2" % work_done


func describe_quality(value: float) -> String:
	return "Retunes  ·  %d" % roundi(value)


func _parked_for_work(car: ArcadeCar) -> bool:
	return ready_in_bay(car, _bay, BAY_SIZE)


func vr_tool_active() -> bool:
	return park_lock


func operate(car: ArcadeCar) -> void:
	if completed or _signal == 1.0:
		return
	if park_lock:
		quality += 1
		_stow(car)
		objective = _venue
		action_label = "RAISE DISH"
		detail = "Ready to go live"
		return
	if not _parked_for_work(car):
		return
	park_lock = true
	car.set_work_pose(1)
	play_tool("link_tone_0")
	objective = "Tune the dish"
	detail = "Hold GO to tune" if _direction > 0 else "Hold BRAKE to tune"
	action_label = "STOW DISH"


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	var axis := tool_axis(brake_input)
	if completed:
		return
	if not park_lock:
		detail = "Ready to go live" if _parked_for_work(car) else "Slow to 15 km/h in the bay"
		return
	if _signal < 1.0:
		var band := floori(_signal * 6)
		_signal = minf(1.0, _signal + maxf(axis * _direction, 0) * delta / TUNE_SECONDS)
		car.set_work_pose(1, -_direction * _signal * PI * 0.72)
		if floori(_signal * 6) > band:
			play_tool("link_tone_%d" % floori(_signal * 6))
		var cue := "Hold GO to tune" if _direction > 0 else "Hold BRAKE to tune"
		if _direction < 0 and brake_input > 0.0 and axis >= 0.0:
			cue = "Release pedals"
		detail = "%s  ·  %d%%" % [cue, floori(_signal * 100)]
		if _signal < 1.0:
			return
		action_label = ""
		objective = "On air"
	if not pedals_released:
		detail = "Release pedals"
		return
	_live += delta
	for index in _waves.size():
		var wave := _waves[index]
		var progress := fposmod(_live + float(index) / _waves.size(), 1.0)
		wave.global_position = car.work_tip_world() + Vector3.UP * (0.2 + progress * 1.5)
		wave.scale = Vector3.ONE * (0.2 + progress)
		wave.show()
	if _live < LIVE_SECONDS:
		detail = "Recording  ·  %d%%" % floori(_live / LIVE_SECONDS * 100)
	else:
		_stow(car)
		_bay.hide()
		stage += 1
		work_done += 1
		completed = stage == _route.size()
		if not completed:
			_next_segment()


func _stow(car: ArcadeCar) -> void:
	park_lock = false
	_signal = 0
	_live = 0
	for wave in _waves:
		wave.hide()
	car.set_work_pose(0)
	play_tool("basket_stow")

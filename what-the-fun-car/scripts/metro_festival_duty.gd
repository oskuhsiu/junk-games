extends "res://scripts/fleet_duty.gd"

const Layout = preload("res://scripts/metro_city_layout.gd")
const TITLE := "Boulevard Light Show"
const VARIANTS := [
	[Vector2(-60, 158), Vector2(-60, 99), Vector2(13, 60)],
	[Vector2(-60, 172), Vector2(-60, 85), Vector2(26, 60), Vector2(60, 158)],
	[Vector2(-60, 138), Vector2(-60, 23), Vector2(-60, -23), Vector2(19, -60), Vector2(60, -139)],
	[Vector2(-60, 167), Vector2(-60, 97), Vector2(12, 60), Vector2(60, 16), Vector2(60, -26), Vector2(-14, -60)],
]
const GATE_SIZE := Vector2(20, 10)
const PARADE_GATE_SIZE := Vector2(12.2, 8)
const SIGNAL_RANGE := 40.0
const GOLD := Color("ffbd35")
const LIT := Color("2df5ce")
const WAITING := Color("485476")

enum Bonus { SPRINT, SIGNAL, TAXI }

var _bonus := Bonus.SPRINT
var _gate_size := GATE_SIZE
var _gates: Array[Node3D] = []
var _lights: Array[StandardMaterial3D] = []
var _signaled := false
var _elapsed := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Layout.AIRFIELD_SPAWN)


func order_spawn() -> Transform3D:
	return spawn_transform() if district.is_empty() else Layout.parade_pose(district, 0).translated(Vector3.UP * 0.76)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	var route: Array = VARIANTS[shift_seed % VARIANTS.size()]
	match vehicle_id:
		"airfield_plane", "biplane", "twin_turboprop", "jet_airliner":
			_bonus = Bonus.TAXI
			detail = "Gold at 45 km/h or less"
		"alder_locomotive":
			_bonus = Bonus.SIGNAL
			detail = "Signal within 40 m for gold"
		_:
			detail = "Gold at 25 km/h or more"
	if district.is_empty():
		for index in route.size():
			var point: Vector2 = route[index]
			if _bonus == Bonus.TAXI:
				point = Vector2(Layout.AIRFIELD_SPAWN.x, lerpf(168, 70, float(index) / (route.size() - 1)))
			_add_gate(MetroCityRoads.road_pose(point, MetroCityRoads.distance_to_roads(point).tangent, 1.5))
	else:
		_gate_size = PARADE_GATE_SIZE
		var outbound := route.size() - 2
		for index in outbound:
			_add_gate(Layout.parade_pose(district, lerpf(14.0, 61.0, float(index) / outbound)))
		_add_gate(Layout.parade_pose(district, 74.0))
		_add_gate(Layout.parade_pose(district, 61.0))
		(track as MetroMap).reserve_work_lane(self, order_spawn().origin, _gates[-2].global_position)
	_guide()


func _add_gate(pose: Transform3D) -> void:
	var gate := Node3D.new()
	add_child(gate)
	gate.global_transform = pose
	_gates.append(gate)
	var light := BAY_PARTS.material(WAITING)
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lights.append(light)
	var half := _gate_size.x * 0.5
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * half, 0, 0)
		var shoulder := Vector3(side * (half - 2), 6.2, 0)
		BAY_PARTS.rail(gate, foot, foot + Vector3.UP * 4.2, 0.36, light)
		BAY_PARTS.rail(gate, foot + Vector3.UP * 4.2, shoulder, 0.36, light)
		BAY_PARTS.rail(gate, shoulder, Vector3.UP * 6.2, 0.26, light)
	var pitch := _gate_size.x / 10.0
	for strip in 10:
		var start := Vector3(strip * pitch - half + 0.17, 0.055, 0)
		BAY_PARTS.rail(gate, start, start + Vector3.RIGHT * (pitch - 0.34), 0.09, light)
	var number := Label3D.new()
	number.font = AppLocale.body_font()
	number.font_size = 72
	number.pixel_size = 0.022
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.position.y = 6.2
	number.text = str(_gates.size())
	gate.add_child(number)


func _guide() -> void:
	_signaled = false
	_lights[work_done].albedo_color = LINE_COLOR
	var instruction := "Taxi through the lights" if _bonus == Bonus.TAXI else "Drive through the lights"
	if not district.is_empty() and work_done == _gates.size() - 1:
		instruction = "Reverse through the lights"
	guide_to(_gates[work_done], instruction, "SIGNAL" if _bonus == Bonus.SIGNAL else "")


func _in_signal_range(car: ArcadeCar) -> bool:
	return (target_position - car.global_position).slide(Vector3.UP).length() <= SIGNAL_RANGE


func vr_auto_work(car: ArcadeCar) -> void:
	operate(car)


func can_signal() -> bool:
	return not completed and _bonus == Bonus.SIGNAL and not _signaled


func operate(car: ArcadeCar) -> void:
	if can_signal() and _in_signal_range(car):
		_signaled = true
		action_label = ""
		detail = "Signal sent"


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if district.is_empty() and _bonus == Bonus.TAXI and _elapsed == 0.0 and car.global_position.z < Layout.AIRFIELD_RUN.get_center().y:
		for gate in _gates:
			gate.position.z = 2 * Layout.AIRFIELD_RUN.get_center().y - gate.position.z
		_guide()
	_elapsed += delta
	if can_signal():
		detail = "Signal now for gold" if _in_signal_range(car) else "Signal within 40 m for gold"
	elif _bonus == Bonus.TAXI:
		var behind := car.global_basis.z.dot(target_position - car.global_position) > 0.0
		objective = "Reverse through the lights" if behind else "Taxi through the lights"
	_lights[work_done].albedo_color = GOLD if _signaled else LINE_COLOR.lerp(Color("ff679e"), 0.5 + 0.5 * sin(_elapsed * 6))
	if not inside_bay(car, _gates[work_done], _gate_size):
		return
	var bonus := _signaled
	match _bonus:
		Bonus.TAXI: bonus = car.speed_kph <= 45.0
		Bonus.SPRINT: bonus = car.speed_kph >= 25.0
	_lights[work_done].albedo_color = GOLD if bonus else LIT
	if not bonus:
		quality += 1.0
	work_done += 1
	stage = work_done
	completed = work_done == _gates.size()
	if not completed:
		_guide()


func describe_work() -> String:
	return "Lights  ·  %d/%d" % [work_done, _gates.size()]


func describe_quality(value: float) -> String:
	return "Gold gates  ·  %d" % (work_done - roundi(value))

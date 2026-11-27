extends "res://scripts/practice_yard.gd"

const SIGNALS := ["Green", "Amber", "Red"]
const BULBS := [Color("65fa98"), Color("ffc338"), Color("ff553d")]
const STOP_Z := 5.0
const FINISH_Z := -15.0

var phase_time := 0.0
var phase := 0
var cross_car: Node3D
var _lamps: Array[MeshInstance3D] = []
var _dark := Parts.material(Color("28383b"))
var _lit: Array[StandardMaterial3D] = []
var _front_z: float


func setup(vehicle_id: String, _track_owner: RacingTrack, car: ArcadeCar) -> void:
	title = "Signal Crossing"
	brief = "Cross the stop line on green, then park in the teal box across the junction."
	record_section = "road_trial/%s/signal_crossing_v1" % vehicle_id
	build_yard()
	var asphalt := Color("283b41")
	Parts.block(self, CENTER, Vector3(7.5, 0.06, 48), asphalt)
	Parts.block(self, CENTER + Vector3.UP * 0.008, Vector3(60, 0.06, 7.5), asphalt)
	for side: float in [-1, 1]:
		Parts.block(self, CENTER + Vector3(side * 3.8, 0.04, 0), Vector3(0.13, 0.02, 48), PAINT)
		for end: float in [-1, 1]:
			Parts.block(self, CENTER + Vector3(end * 17.0, 0.04, side * 3.8), Vector3(25, 0.02, 0.13), PAINT)
	for z: float in [STOP_Z, FINISH_Z]:
		var marker := Node3D.new()
		add_child(marker)
		marker.position = CENTER + Vector3.BACK * z
		_markers.append(marker)
	Parts.block(_markers[0], Vector3.UP * 0.07, Vector3(7.4, 0.03, 0.35), PAINT)
	Parts.block(_markers[1], Vector3.UP * 0.07, Vector3(6.8, 0.04, 8.0), TEAL)
	_objectives.assign(["Cross the stop line on green", "Stop in the teal box"])
	spawn = Transform3D(Basis.IDENTITY, CENTER + Vector3(0, 0.75, 20))
	for collider: Node in car.get_children():
		if collider is CollisionShape3D and collider.shape is BoxShape3D:
			_front_z = minf(_front_z, collider.position.z - collider.shape.size.z * 0.5)
	_previous_position = spawn * Vector3(0, 0, _front_z)
	var mast := _markers[0]
	Parts.block(mast, Vector3(4.25, 2.1, 0), Vector3(0.23, 4.2, 0.23), TEAL)
	Parts.block(mast, Vector3(3.5, 4.35, 0), Vector3(1.75, 0.22, 0.25), TEAL)
	Parts.block(mast, Vector3(2.8, 3.6, 0), Vector3(0.96, 2.8, 0.45), Color("18272e"))
	for index in 3:
		var lamp := Parts.cylinder(mast, Vector3(2.8, 2.77 + 0.82 * index, 0.27), 0.32, 0.12, BULBS[index], 18)
		lamp.rotation.x = PI / 2
		var lit := Parts.material(BULBS[index])
		lit.emission_enabled = true
		lit.emission = BULBS[index]
		_lit.append(lit)
		_lamps.append(lamp)
	cross_car = Parts.comet(Color("ffbf40"))
	cross_car.name = "CrossTraffic"
	cross_car.rotation.y = PI / 2
	cross_car.scale = Vector3.ONE * 1.25
	add_child(cross_car)
	_show_phase()


func _show_phase() -> void:
	for index in _lamps.size():
		_lamps[index].material_override = _lit[index] if phase == index else _dark
	cross_car.visible = phase == 2
	detail = SIGNALS[phase] + " light"


func advance(car: ArcadeCar, _controls: MotionControls) -> void:
	phase_time = fmod(phase_time + get_physics_process_delta_time(), 12.0)
	var current := 0 if phase_time < 6.0 else (1 if phase_time < 8.0 else 2)
	if current != phase:
		phase = current
		_show_phase()
	if phase == 2:
		cross_car.position = CENTER + Vector3(lerpf(-34, 34, (phase_time - 8.0) / 4.0), 0.08, 0)
	var nose := car.global_transform * Vector3(0, 0, _front_z)
	if stage == 0:
		var line := _markers[0].position
		if _previous_position.z > line.z and nose.z <= line.z and absf(nose.x - line.x) < 3.75 and not car.reverse_gear and car.basis.z.z > 0:
			measurements.crossed_on = SIGNALS[phase]
			summary = "Crossed on " + SIGNALS[phase].to_lower()
			_next()
	else:
		var local := _markers[1].to_local(car.position)
		if absf(local.x) < 3.4 and absf(local.z) < 4.0 and car.speed_kph < 1.0:
			if measurements.crossed_on == "Green":
				_next()
			else:
				failure = summary + ". Wait for green."
	_previous_position = nose

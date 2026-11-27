extends Node3D

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const ROUTES := {
	"comet_gt_v1": ["Flag Return", 0, "Collect the flag, pass both numbered gates, then deliver it at BASE within 90 seconds.", "flag_return_v1"],
	"rally_pickup_v1": ["Pier Jump", 0, "Take the ramp at 30 km/h. Land between the flags and brake inside the box.", "pier_jump_v1"],
	"passenger_van": ["Harbor Slalom", 0, "Weave slowly, clear the narrow gate, then park the entire van.", "harbor_slalom_v1"],
	"family_suv": ["Canyon Crest", 1, "Cross the crest at 50 km/h, lift for the hairpin, then take the exit.", "canyon_crest_v1"],
	"city_hatch": ["Market Alley", 0, "Weave through the alley and turn around inside the painted box.", "market_alley_v1"],
	"family_sedan": ["Seawall Brake Test", 0, "Cross at 60 ± 5 km/h, change lanes, then brake inside the box.", "seawall_braking_v1"]
}
const PAINT := Color("ffe7a5")
const CORAL := Color("e55d33")
const TEAL := Color("217e80")

var title: String
var brief: String
var record_section: String
var spawn: Transform3D
var stage := 0
var completed := false
var failure := ""
var measurements := {}
var summary := ""
var detail := ""
var objective: String:
	get: return _objectives[stage]
var target_position: Vector3:
	get: return _markers[stage].position
var work_label: String:
	get: return "%d / %d checks" % [stage, _markers.size()]

var _id: String
var _track: RacingTrack
var _markers: Array[Node3D] = []
var _objectives: Array[String] = []
var _widths: Array[float] = []
var _depths: Array[float] = []
var _hull_bounds := Rect2()
var _footprint := PackedVector3Array()
var _cones: Array[Node3D] = []
var _previous_position: Vector3
var _crossed := false
var _braking := false
var _brake_distance := 0.0
var _lifted := false
var _turn_entry := Vector3.ZERO
var _supported_at_lip := false
var _settled_seconds := 0.0


func setup(vehicle_id: String, track: RacingTrack, car: ArcadeCar) -> void:
	_id = vehicle_id
	_track = track
	var route: Array = ROUTES[vehicle_id]
	title = route[0]
	brief = route[2]
	record_section = "road_trial/%s/%s" % [vehicle_id, route[3]]
	spawn = track.get_spawn_transform()
	for collider: Node in car.get_children():
		if collider is CollisionShape3D and collider.shape is BoxShape3D:
			var half: Vector3 = collider.shape.size * 0.5
			for x: float in [-half.x, half.x]:
				for z: float in [-half.z, half.z]:
					_footprint.append(collider.transform * Vector3(x, 0, z))
	_hull_bounds = Rect2(Vector2(_footprint[0].x, _footprint[0].z), Vector2.ZERO)
	for corner in _footprint:
		_hull_bounds = _hull_bounds.expand(Vector2(corner.x, corner.z))
	for wheel in car._wheels:
		_footprint.append(car.to_local(wheel.global_position))

	match vehicle_id:
		"rally_pickup_v1":
			_station(36, 0, 3.0, "Approach the ramp at 30 km/h")
			_station(45, 0, 3.0, "Drive off the striped lip")
			var lip := _markers[1]
			lip.position.y += 1.65
			var deck := SurfaceTool.new()
			deck.begin(Mesh.PRIMITIVE_TRIANGLES)
			var entry := _markers[0].transform
			var crest := lip.transform
			Parts.add_quad(deck, entry * Vector3(-3, 0, 0), entry * Vector3(3, 0, 0), crest * Vector3(3, 0, 0), crest * Vector3(-3, 0, 0), Vector3.UP)
			var ramp := Parts.part(self, Vector3.ZERO, deck.commit(), Parts.material(CORAL))
			ramp.create_trimesh_collision()
			_station(57, 0, 3.5, "Land between the flags", 7.0)
			var box := _markers[2]
			Parts.block(box, Vector3(0, 0.033, 0), Vector3(6.95, 0.015, 13.95), TEAL)
			for side: float in [-1, 1]:
				for end: float in [-1, 1]:
					Parts.cylinder(box, Vector3(side * 3.7, 1.5, end * 7), 0.075, 3.0, TEAL, 8)
					Parts.block(box, Vector3(side * 4.15, 2.7, end * 7), Vector3(0.9, 0.52, 0.06), CORAL)
			_markers.append(box)
			_objectives.append("Brake and settle inside the box")
			_widths.append(3.5)
			_depths.append(7.0)
		"passenger_van":
			_station(20, -2.6, 2.5, "Left of the first pillar")
			_station(38, 2.6, 2.5, "Right of the second pillar")
			_station(56, 0, 1.85, "Clear the narrow gate")
			_station(74, 0, 1.85, "Park the whole van", 4.6)
			var gate := _markers[2]
			for side: float in [-1.0, 1.0]:
				Parts.block(gate, Vector3(side * 2.1, 1.65, 0), Vector3(0.46, 3.3, 0.6), TEAL)
				Parts.block(gate, Vector3(side * 2.1, 2.45, 0), Vector3(0.47, 0.34, 0.61), PAINT)
			Parts.block(gate, Vector3(0, 3.25, 0), Vector3(4.64, 0.36, 0.6), TEAL)
		"family_suv":
			var apex := track.curve.get_closest_offset(track.curve.get_point_position(9))
			var crest := apex - 44.0
			measurements.peak_compression_m = 0.0
			measurements.peak_rebound_m = 0.0
			spawn = track.sample_transform(crest - 62.0)
			spawn.origin.y += 0.75
			_build_ramp(crest)
			_station(crest, 0, 4.5, "Crest at 45–55 km/h")
			_markers[0].position.y += 2.2
			_station(apex - 10, 0, 5.0, "Lift into the hairpin")
			_station(apex + 8, 0, 5.0, "Follow the apex")
			_station(apex + 30, 0, 5.0, "Control the exit")
		"city_hatch":
			_station(16, 2.6, 2.5, "Weave right")
			_station(29, -2.6, 2.5, "Weave left")
			_station(47, -3.4, 1.8, "Clear the market gate")
			_station(56, 0, 7.5, "U-turn inside the box", 9.5)
			for index in 3:
				var stall := Node3D.new()
				add_child(stall)
				stall.transform = track.sample_transform(18 + index * 14).translated_local(Vector3(11.5, 0, 0))
				Parts.block(stall, Vector3(0, 0.53, 0), Vector3(2.2, 1.06, 3.4), TEAL)
				for z: float in [-1.62, 1.62]:
					Parts.block(stall, Vector3(0, 1.65, z), Vector3(0.12, 1.35, 0.12), PAINT)
				for stripe in 6:
					Parts.block(stall, Vector3(0, 2.32, (stripe - 2.5) * 0.64), Vector3(2.8, 0.18, 0.64), PAINT if stripe % 2 == 0 else CORAL)
			measurements.cone_contacts = 0
			summary = "0 cone contacts"
		"family_sedan":
			_station(53, -2.8, 2.35, "Cross at 55–65 km/h")
			_station(86, 2.6, 2.35, "Change into the right lane")
			_station(111, 2.6, 2.8, "Stop inside the brake box", 6.0)
			for distance in range(8, 111, 6):
				var stripe := Parts.block(self, Vector3.ZERO, Vector3(0.12, 0.03, 2.8), PAINT)
				stripe.transform = track.sample_transform(distance).translated_local(Vector3.UP * 0.055)
	_previous_position = spawn.origin
	detail = "%d m to marker" % roundi(spawn.origin.distance_to(target_position))


func _station(distance: float, lane: float, half_width: float, instruction: String, half_depth := 0.0) -> void:
	var marker := Node3D.new()
	add_child(marker)
	marker.transform = _track.sample_transform(distance).translated_local(Vector3(lane, 0, 0))
	_markers.append(marker)
	_objectives.append(instruction)
	_widths.append(half_width)
	_depths.append(half_depth)
	for side: float in [-1.0, 1.0]:
		if half_depth > 0:
			Parts.block(marker, Vector3(side * half_width, 0.055, 0), Vector3(0.16, 0.025, half_depth * 2.0), PAINT)
			Parts.block(marker, Vector3(0, 0.055, side * half_depth), Vector3(half_width * 2.0, 0.025, 0.16), PAINT)
		elif _id == "city_hatch":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.055
			cone.bottom_radius = 0.34
			cone.height = 0.9
			var post := Parts.part(marker, Vector3(side * (half_width + 0.22), 0.45, 0), cone, Parts.material(CORAL))
			Parts.cylinder(post, Vector3(0, 0.05, 0), 0.20, 0.13, PAINT, 10)
			_cones.append(post)
		else:
			var x := side * (half_width + 0.2)
			Parts.cylinder(marker, Vector3(x, 0.68, 0), 0.2, 1.36, TEAL, 12)
			Parts.cylinder(marker, Vector3(x, 1.12, 0), 0.21, 0.18, PAINT, 12)
		if half_depth == 0:
			Parts.block(marker, Vector3(side * half_width * 0.5, 0.055, 0), Vector3(half_width, 0.03, 0.22), PAINT)
	var signboard := Parts.block(marker, Vector3(half_width + 0.45, 1.7, 0), Vector3(0.9, 0.83, 0.12), TEAL)
	var sign := Label3D.new()
	sign.text = str(_markers.size())
	sign.pixel_size = 0.009
	signboard.add_child(sign)
	sign.position.z = 0.08


func _build_ramp(crest: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(48):
		var a := _track.sample_transform(crest - 24.0 + index)
		var b := _track.sample_transform(crest - 23.0 + index)
		a.origin.y += 2.2 * pow(sin(PI * index / 48.0), 2)
		b.origin.y += 2.2 * pow(sin(PI * (index + 1) / 48.0), 2)
		Parts.add_quad(surface, a * Vector3(-5, 0, 0), a * Vector3(5, 0, 0), b * Vector3(5, 0, 0), b * Vector3(-5, 0, 0), Vector3.UP)
	var ramp := Parts.part(self, Vector3.ZERO, surface.commit(), Parts.material(Color("954f3d")))
	ramp.create_trimesh_collision()


func advance(car: ArcadeCar, controls: MotionControls) -> void:
	var marker := _markers[stage]
	var local := marker.to_local(car.position)
	var previous := marker.to_local(_previous_position)
	var step := car.position.distance_to(_previous_position)
	_previous_position = car.position
	var local_car := marker.global_transform.affine_inverse() * car.global_transform
	var bounds := Rect2()
	for index in _footprint.size():
		var corner := local_car * _footprint[index]
		var point := Vector2(corner.x, corner.z)
		if index == 0:
			bounds = Rect2(point, Vector2.ZERO)
		else:
			bounds = bounds.expand(point)
	var width := _widths[stage]
	var depth := _depths[stage]
	var aligned := (-marker.basis.z).dot(-car.basis.z)
	detail = "%d m to marker" % roundi(Vector2(local.x, local.z).length())
	match _id:
		"rally_pickup_v1":
			_advance_jump(car, local, previous, bounds)
			return
		"city_hatch":
			_touch_cones(car)
		"family_suv":
			if car.position.distance_to(_markers[0].position) < 25.0:
				measurements.peak_compression_m = maxf(measurements.peak_compression_m, car.suspension_compression)
				measurements.peak_rebound_m = maxf(measurements.peak_rebound_m, -car.suspension_compression)
			if stage == 1 and absf(local.z) < 8.0 and absf(controls.throttle) < 0.1:
				_lifted = true
		"family_sedan":
			if stage > 0:
				if stage == 1 and car.speed_kph < 1.0:
					failure = "The car stopped before the brake box."
					return
				if controls.brake > 0.1:
					_braking = true
				elif controls.throttle > 0.15:
					_braking = false
					_brake_distance = 0.0
				if _braking:
					_brake_distance += step
				if absf(car.slip_angle) > 0.42 and car.speed_kph > 12:
					failure = "The car slid during the lane change."
					return

	if depth > 0:
		var inside := Rect2(-width, -depth, width * 2, depth * 2).encloses(bounds)
		if _id == "city_hatch":
			if not inside or car.reverse_gear:
				failure = "Stay inside the box and turn in one forward arc."
			elif _turn_entry == Vector3.ZERO:
				_turn_entry = -car.basis.z
			elif aligned < -0.98 and _turn_entry.dot(-car.basis.z) < cos(deg_to_rad(170.0)):
				measurements.turn_angle_deg = rad_to_deg(_turn_entry.angle_to(-car.basis.z))
				summary = "%.0f° turn · %d cone contacts" % [measurements.turn_angle_deg, measurements.cone_contacts]
				_next()
		elif car.speed_kph < 1.0:
			if inside:
				if _id == "family_sedan":
					if not _braking:
						failure = "Use the brake to stop in the box."
						return
					measurements.braking_distance_m = _brake_distance
					summary = "%.1f km/h · %.1f m braking" % [measurements.entry_kph, _brake_distance]
				else:
					measurements.tail_clearance_m = depth - bounds.end.y
					measurements.side_clearance_m = width - maxf(absf(bounds.position.x), absf(bounds.end.x))
					summary = "Tail %.1f m · sides %.1f m clear" % [measurements.tail_clearance_m, measurements.side_clearance_m]
				_next()
			elif _id == "family_sedan":
				failure = "The car stopped outside the brake box."
			else:
				detail = "Bring the wheels and tail inside the lines"
		elif local.z < -depth - 3.0:
			failure = "The car passed the end of the box."
		return

	if bounds.position.y <= 0.0 and bounds.end.y >= 0.0:
		var strict_gate := _id == "passenger_van" or (_id == "city_hatch" and stage == 2)
		if strict_gate and (bounds.position.x < -width or bounds.end.x > width):
			failure = "Keep the whole van clear of the pillar." if stage < 2 else "The whole vehicle must clear the narrow gate."
			return
	if previous.z > 0 and local.z <= 0:
		if absf(local.x) > width or aligned < 0.55 or car.reverse_gear:
			failure = "Missed the marked gate."
			return
		if _id == "passenger_van" and stage < 2 and car.speed_kph > 25:
			failure = "Weave below 25 km/h."
			return
		if stage == 0 and _id in ["family_suv", "family_sedan"]:
			measurements.entry_kph = car.speed_kph
			var target := 50.0 if _id == "family_suv" else 60.0
			summary = "%.1f km/h at the line" % car.speed_kph
			if absf(car.speed_kph - target) > 5.0:
				failure = "Cross at %d ± 5 km/h." % int(target)
				return
		if _id == "family_suv" and stage == 1 and not _lifted:
			failure = "Lift the throttle on the descent."
			return
		if _id == "family_suv" and stage == 3:
			measurements.exit_kph = car.speed_kph
			measurements.exit_slip_deg = absf(rad_to_deg(car.slip_angle))
			if measurements.exit_slip_deg > 18.0:
				failure = "Straighten the car at the exit."
				return
			summary = "%.1f km/h · %.1f cm travel · %.1f° slip" % [measurements.entry_kph, 100.0 * (measurements.peak_compression_m + measurements.peak_rebound_m), measurements.exit_slip_deg]
		_crossed = true
	if _crossed and bounds.end.y < 0.0:
		_next()


func _touch_cones(car: ArcadeCar) -> void:
	for index in range(_cones.size() - 1, -1, -1):
		var cone := _cones[index]
		var relative := car.to_local(cone.global_position)
		var point := Vector2(relative.x, relative.z)
		if point.distance_to(point.clamp(_hull_bounds.position, _hull_bounds.end)) <= 0.28:
			cone.rotation.x = 1.25
			cone.position.y = 0.22
			_cones.remove_at(index)
			measurements.cone_contacts += 1
			summary = "%d cone contacts" % measurements.cone_contacts


func _next() -> void:
	stage += 1
	_crossed = false
	completed = stage == _markers.size()


func _advance_jump(car: ArcadeCar, local: Vector3, previous: Vector3, bounds: Rect2) -> void:
	if local.y < -2.0:
		failure = "The pickup fell off the course."
		return
	match stage:
		0:
			if previous.z > -_hull_bounds.position.y and local.z <= -_hull_bounds.position.y:
				if absf(local.x) > _widths[0] or car.reverse_gear:
					failure = "Enter the ramp between the posts."
					return
				measurements.entry_kph = car.speed_kph
				_next()
		1:
			if car.grounded and absf(local.z) < 2.0 and absf(local.x) < _widths[1] and local.y > 0.4:
				_supported_at_lip = true
			if _supported_at_lip and not car.grounded and local.z < -_hull_bounds.end.y:
				measurements.takeoff_m = -local.z
				_next()
			elif local.z < -3.0:
				failure = "The pickup must leave the ramp in the air."
		2:
			if car.grounded:
				var from_lip := _markers[1].to_local(car.position)
				measurements.first_landing_m = -from_lip.z
				measurements.first_landing_lateral_m = local.x
				summary = "%.1f km/h entry · %.1f m jump from lip" % [measurements.entry_kph, -from_lip.z]
				if absf(local.x) > _widths[2] or absf(local.z) > _depths[2]:
					failure = "First touchdown missed the landing box."
					return
				_next()
		3:
			if absf(local.x) > _widths[3] or absf(local.z) > _depths[3]:
				failure = "The pickup left the landing box."
				return
			var box := Rect2(-_widths[3], -_depths[3], _widths[3] * 2.0, _depths[3] * 2.0)
			if car.grounded and car.speed_kph < 1.0 and box.encloses(bounds):
				_settled_seconds += get_physics_process_delta_time()
				if _settled_seconds >= 0.5:
					_next()
			else:
				_settled_seconds = 0.0

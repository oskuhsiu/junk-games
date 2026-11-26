extends Node3D

const IVORY := Color("#cfc7b9")
const DECK := Color("#a7a38f")
const CREAM := Color("#e6e3d7")
const TEAL := Color("#2e6b71")
const PETROL := Color("#224956")
const CORAL := Color("#ce7562")
const YELLOW := Color("#f3ba45")
const BRASS := Color("#b69251")
const INK := Color("#243c49")

var _material: StandardMaterial3D
var _primitives: Dictionary = {}
var _builder: SurfaceTool
var _course: Node3D
var _sector_nodes: Dictionary = {}
var _pad_visuals: Dictionary = {}
var _pending: Array[int] = []
var _belts: Dictionary = {}
var _current_sector := -1

func dress(course: Node3D, initial_sector := 0) -> void:
	_course = course
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = false
	_material.roughness = 0.72
	_material.metallic_specular = 0.42
	_environment()
	show_near(initial_sector)

func show_near(sector: int) -> void:
	if sector == _current_sector:
		return
	_current_sector = sector
	_pending.clear()
	for loaded: int in _sector_nodes.keys():
		if absi(loaded - sector) <= 2:
			continue
		for index: int in _pad_visuals.keys():
			var pad: PhysicsBody3D = _course.pads[index]
			if int(pad.get_meta("sector")) == loaded:
				for visual: Node3D in _pad_visuals[index]:
					visual.free()
				_pad_visuals.erase(index)
				_belts.erase(index)
		(_sector_nodes[loaded] as Node3D).free()
		_sector_nodes.erase(loaded)
	var count: int = _course.checkpoints.size()
	for offset in [0, 1, -1, 2, -2]:
		var nearby: int = sector + offset
		if nearby < 0 or nearby >= count:
			continue
		if not _sector_nodes.has(nearby):
			var context := Node3D.new()
			context.name = "SectorContext%02d" % (nearby + 1)
			add_child(context)
			_sector_nodes[nearby] = context
			_dress_landmark(nearby, context)
		var first: int = _course.checkpoints[nearby]
		var last: int = _course.checkpoints[nearby + 1] if nearby + 1 < count else _course.pads.size()
		for index in range(first, last):
			if _pad_visuals.has(index):
				continue
			if offset == 0 or index == first:
				_dress_index(index)
			else:
				_pending.append(index)

func _process(delta: float) -> void:
	if not _pending.is_empty():
		_dress_index(_pending.pop_front())
	for index: int in _belts:
		var tread: Node3D = _belts[index]
		var span: float = tread.get_meta("span")
		var speed: float = tread.get_meta("speed")
		for marker: Node3D in tread.get_children():
			marker.position.z = fposmod(marker.position.z - speed * delta + span * 0.5, span) - span * 0.5

func _dress_index(index: int) -> void:
	var pad: PhysicsBody3D = _course.pads[index]
	var sector: int = pad.get_meta("sector")
	_dress_pad(pad)
	if pad.get_meta("kind") in [&"shuttle", &"lift", &"orbit"]:
		_begin()
		_fixed_guides(pad)
		_finish(_sector_nodes[sector], "PlatformGuide%03d" % index, 145.0, false)

func _dress_landmark(sector: int, context: Node3D) -> void:
	var pad: PhysicsBody3D = _course.pads[_course.checkpoints[sector]]
	var anchor := Node3D.new()
	anchor.name = "PortLandmark%02d" % (sector + 1)
	context.add_child(anchor)
	anchor.position = pad.position
	anchor.rotation.y = float(pad.get_meta("course_yaw"))
	_begin()
	var side := -1.0 if sector % 2 == 0 else 1.0
	if sector < 12:
		match sector % 6:
			0:
				_hangar(Vector3(side * 16.0, -4.7, -8.0))
				_seaplane(Vector3(-side * 14.0, 0.0, -21.0))
			1:
				_mail_crane(Vector3(side * 11.5, -5.5, -8.0), side)
			2:
				_airship(Vector3(side * 25.0, 8.0, -14.0), 0.82)
				_seaplane(Vector3(-side * 13.0, -1.0, -17.0))
			3:
				_cargo_rig(Vector3(side * 12.0, -7.0, -7.0))
			4:
				_lighthouse(Vector3(side * 24.0, -29.0, -10.0), 1.0)
			5:
				_airship(Vector3(side * 29.0, 7.0, -17.0), 0.7)
				_mail_crane(Vector3(-side * 13.0, -6.0, -11.0), -side)
	elif sector < 24:
		match sector % 3:
			0:
				_turbine(Vector3(side * 18.0, -7.0, -12.0), 1.1)
				_turbine(Vector3(side * 24.0, -8.0, -33.0), 0.75)
				_seaplane(Vector3(-side * 16.0, -1.0, -18.0))
			1:
				_airship(Vector3(side * 25.0, 11.0, -17.0), 0.9)
				_mail_crane(Vector3(-side * 15.0, -5.0, -13.0), -side)
				_windsock(Vector3(-side * 11.0, 0.0, -28.0), 1.2)
			2:
				_cargo_rig(Vector3(side * 15.0, -8.0, -16.0))
				_turbine(Vector3(-side * 22.0, -8.0, -22.0), 1.35)
				_windsock(Vector3(side * 10.0, -1.0, -7.0), 0.95)
	elif sector < 36:
		match sector % 3:
			0:
				_cargo_rig(Vector3(side * 14.0, -8.0, -12.0))
				_mail_crane(Vector3(-side * 17.0, -5.5, -16.0), -side)
			1:
				_hangar(Vector3(side * 18.0, -5.0, -15.0))
				_hangar(Vector3(side * 18.0, -5.0, -34.0))
				_seaplane(Vector3(-side * 17.0, -1.5, -21.0))
			2:
				_mail_crane(Vector3(side * 14.0, -5.5, -10.0), side)
				_mail_crane(Vector3(side * 15.0, -5.5, -28.0), side)
				_airship(Vector3(-side * 25.0, 8.0, -21.0), 0.65)
		for load_index in 3:
			_crate(Vector3(side * 11.0, -2.0 + float(load_index) * 1.6, -22.0), Vector3(3.0, 1.5, 3.0))
	else:
		match sector % 3:
			0:
				_signal_tower(Vector3(side * 20.0, -9.0, -15.0))
				_airship(Vector3(-side * 28.0, 13.0, -22.0), 0.86)
			1:
				for beacon in 3:
					var at := Vector3(side * (13.0 + float(beacon) * 3.0), -15.0, -9.0 - float(beacon) * 13.0)
					_lighthouse(at, 0.46)
				_seaplane(Vector3(-side * 17.0, 2.0, -14.0))
			2:
				_signal_tower(Vector3(-side * 24.0, -9.0, -23.0))
				_lighthouse(Vector3(side * 36.0, -30.0, -35.0), 0.85)
				_airship(Vector3(side * 26.0, 10.0, -12.0), 0.56)
	_cloud_bank(Vector3(side * 34.0, 14.5 + float(sector % 3) * 2.2, -24.0), 1.15)
	_cloud_bank(Vector3(-side * 31.0, 12.0 + float((sector + 1) % 3) * 2.0, -32.0), 0.92)
	_finish(anchor, "SectorSilhouette", 250.0, false)
	if sector == _course.checkpoints.size() - 1:
		var final_pad: PhysicsBody3D = _course.pads.back()
		_begin()
		_lighthouse(final_pad.position + Basis(Vector3.UP, float(final_pad.get_meta("course_yaw"))) * Vector3(18.0, -27.0, -18.0), 1.15)
		_finish(context, "ArrivalLighthouse", 320.0, false)

func _dress_pad(pad: PhysicsBody3D) -> void:
	var footprint: Vector2 = pad.get_meta("local_footprint")
	var yaw := float(pad.get_meta("course_yaw"))
	var arrow_yaw := float(pad.get_meta("heading")) - yaw
	var kind: StringName = pad.get_meta("kind")
	var sector: int = pad.get_meta("sector")
	var index: int = pad.get_meta("index")
	var w := footprint.x
	var length := footprint.y
	var top_color := IVORY
	var edge_color := CORAL
	if sector >= 12 and sector < 24:
		top_color = CREAM
		edge_color = YELLOW
	elif sector >= 24 and sector < 36:
		top_color = Color("#bfd0ca")
	elif sector >= 36:
		top_color = Color("#d6c7af")
		edge_color = PETROL
	_begin()
	if kind == &"drum":
		var diameter := minf(w, length)
		_part("drum", Transform3D(Basis.IDENTITY.scaled(Vector3(diameter, 0.6, diameter)), Vector3(0.0, -0.3, 0.0)), TEAL)
		_part("drum", Transform3D(Basis.IDENTITY.scaled(Vector3(diameter, 0.08, diameter)), Vector3(0.0, -0.04, 0.0)), top_color)
		_ring(Vector3(0.0, 0.008, 0.0), Vector2.ONE * (diameter * 0.43), 0.065, BRASS)
		_ring(Vector3(0.0, 0.011, 0.0), Vector2.ONE * (diameter * 0.28), 0.048, PETROL)
		_ring(Vector3(0.0, 0.014, 0.0), Vector2.ONE * (diameter * 0.14), 0.036, CORAL)
		for cardinal in 4:
			var angle := float(cardinal) * TAU * 0.25
			var rim_pos := Vector3(cos(angle) * diameter * 0.46, 0.006, sin(angle) * diameter * 0.46)
			_box(rim_pos, Vector3(0.14, 0.032, 0.14), BRASS)
		_arrow(Vector3(0.0, 0.025, 0.0), diameter * 0.2, edge_color, arrow_yaw)
		_cylinder(Vector3(0.0, -0.9, 0.0), diameter * 0.32, diameter * 0.2, 0.9, PETROL)
		_ring(Vector3(0.0, -0.58, 0.0), Vector2.ONE * (diameter * 0.34), 0.055, BRASS)
	else:
		_box(Vector3(0.0, -0.25, 0.0), Vector3(w, 0.4, length), TEAL)
		_box(Vector3(0.0, -0.035, 0.0), Vector3(w, 0.07, length), top_color)
		var rim := minf(0.11, w * 0.08)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (w * 0.5 - rim * 0.5), 0.006, 0.0), Vector3(rim, 0.012, length), BRASS)
			_box(Vector3(side * (w * 0.5 - 0.2), -0.43, 0.0), Vector3(0.16, 0.22, length * 0.86), PETROL)
		for end in [-1.0, 1.0]:
			_box(Vector3(0.0, 0.012, end * (length * 0.5 - 0.09)), Vector3(w - rim * 2.0, 0.024, 0.15), edge_color)
		var corner_span := minf(0.24, minf(w, length) * 0.15)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(Vector3(sx * (w * 0.5 - corner_span * 0.5), 0.015, sz * (length * 0.5 - corner_span * 0.5)), Vector3(corner_span, 0.018, corner_span), BRASS)
				_box(Vector3(sx * (w * 0.5 - corner_span * 0.52), 0.026, sz * (length * 0.5 - corner_span * 0.52)), Vector3(0.055, 0.012, 0.055), INK)
		var takeoff_stripes := maxi(3, int(w / 0.55))
		var stripe_span := (w - corner_span * 2.2) / float(takeoff_stripes)
		for s in takeoff_stripes:
			var sx := -(w - corner_span * 2.2) * 0.5 + (float(s) + 0.5) * stripe_span
			_box(Vector3(sx, 0.019, -(length * 0.5 - 0.19)), Vector3(stripe_span * 0.78, 0.014, 0.075), YELLOW if s % 2 == 0 else INK)
		if kind == &"beam":
			_box(Vector3(0.0, 0.013, 0.0), Vector3(minf(0.10, w * 0.15), 0.026, length * 0.78), CREAM)
			var dash_count := maxi(3, int(length / 0.9))
			for dash in dash_count:
				var dz := -length * 0.34 + float(dash) * (length * 0.68) / float(maxi(1, dash_count - 1))
				_box(Vector3(0.0, 0.022, dz), Vector3(minf(0.14, w * 0.22), 0.014, 0.24), YELLOW if dash % 2 == 0 else CORAL)
		else:
			for side in [-1.0, 1.0]:
				_box(Vector3(side * w * 0.22, 0.014, 0.0), Vector3(0.07, 0.028, length * 0.65), CREAM)
			var rib_steps := maxi(2, int(length / 0.8))
			for rib in range(1, rib_steps):
				var z := -length * 0.5 + float(rib) * length / float(rib_steps)
				_box(Vector3(0.0, 0.003, z), Vector3(w - 0.25, 0.006, 0.018), DECK)
				_box(Vector3(0.0, 0.016, z - length / float(rib_steps) * 0.5), Vector3(0.09, 0.014, minf(0.28, length / float(rib_steps) * 0.48)), YELLOW if rib % 2 == 0 else CREAM)
			_arrow(Vector3(0.0, 0.033, -length * 0.12), minf(w * 0.26, 0.65), edge_color, arrow_yaw)
	if kind == &"checkpoint" or kind == &"finish":
		_gate(w, length, kind == &"finish", sector)
		_box(Vector3(0.0, -0.62, 0.0), Vector3(w * 0.86, 0.46, length * 0.82), PETROL)
		for side in [-1.0, 1.0]:
			_bar(Vector3(side * w * 0.43, -0.54, length * 0.3), Vector3(side * w * 0.25, -3.8, -length * 0.3), 0.12, TEAL)
	elif kind == &"shuttle":
		_box(Vector3(0.0, -0.7, 0.0), Vector3(w * 0.6, 0.55, length * 0.78), CORAL)
		for side in [-1.0, 1.0]:
			_ellipsoid(Vector3(side * (w * 0.5 + 0.2), -0.7, 0.0), Vector3(0.42, 0.42, length * 0.72), PETROL)
			_box(Vector3(side * (w * 0.5 + 0.19), -0.68, 0.0), Vector3(0.1, 0.18, length * 0.76), BRASS)
	elif kind == &"lift":
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (w * 0.5 - 0.14), -0.7, 0.0), Vector3(0.12, 0.9, length * 0.7), PETROL)
			_bar(Vector3(side * w * 0.45, -0.42, -length * 0.36), Vector3(0.0, -2.6, 0.0), 0.07, BRASS)
		_cylinder(Vector3(0.0, -2.65, 0.0), 0.5, 0.65, 0.24, TEAL)
	elif kind == &"crumble":
		for end_dir in [-1.0, 1.0]:
			for stripe in 5:
				var sx := -w * 0.34 + float(stripe) * w * 0.17
				_box(Vector3(sx, 0.022, end_dir * length * 0.31), Vector3(w * 0.11, 0.036, 0.13), YELLOW if stripe % 2 == 0 else CORAL)
		_box(Vector3(0.0, -0.57, 0.0), Vector3(w * 0.8, 0.4, length * 0.8), BRASS)
		var crack := [Vector3(-w * 0.47, 0.024, -length * 0.2), Vector3(-w * 0.12, 0.024, length * 0.03), Vector3(w * 0.13, 0.024, -length * 0.08), Vector3(w * 0.47, 0.024, length * 0.16)]
		for piece in crack.size() - 1:
			_bar(crack[piece], crack[piece + 1], 0.048, INK)
		_bar(crack[1], Vector3(-w * 0.24, 0.024, length * 0.26), 0.036, PETROL)
		_bar(crack[2], Vector3(w * 0.28, 0.024, -length * 0.27), 0.036, PETROL)
		_box(Vector3(-w * 0.22, -1.0, 0.2), Vector3(w * 0.56, 0.09, length * 0.72), CORAL)
		_box(Vector3(w * 0.33, -1.3, -0.2), Vector3(w * 0.3, 0.09, length * 0.72), IVORY)
	elif kind == &"spring":
		_box(Vector3(0.0, 0.018, 0.0), Vector3(w * 0.72, 0.035, length * 0.76), PETROL)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * w * 0.34, 0.038, 0.0), Vector3(0.055, 0.018, length * 0.72), YELLOW)
			_box(Vector3(0.0, 0.038, side * length * 0.36), Vector3(w * 0.70, 0.018, 0.055), YELLOW)
			_box(Vector3(side * w * 0.26, 0.041, 0.0), Vector3(0.04, 0.016, length * 0.56), CORAL)
			_box(Vector3(0.0, 0.041, side * length * 0.28), Vector3(w * 0.54, 0.016, 0.04), CORAL)
		for marking in [-0.18, 0.18]:
			_arrow(Vector3(0.0, 0.047, length * marking), minf(w * 0.3, 0.85), YELLOW, arrow_yaw)
		for side in [-1.0, 1.0]:
			_bar(Vector3(side * w * 0.28, -0.22, 0.0), Vector3(side * w * 0.28, -1.45, 0.0), 0.09, BRASS)
			_bar(Vector3(side * w * 0.36, -0.35, -length * 0.26), Vector3(0.0, -1.42, length * 0.26), 0.055, TEAL)
			for coil in 5:
				_ring(Vector3(side * w * 0.28, -0.52 - float(coil) * 0.18, 0.0), Vector2.ONE * minf(w * 0.17, 0.42), 0.085, YELLOW)
		_box(Vector3(0.0, -1.5, 0.0), Vector3(w * 0.8, 0.25, length * 0.8), PETROL)
		_box(Vector3(0.0, -1.36, 0.0), Vector3(w * 0.66, 0.08, length * 0.66), BRASS)
	elif kind == &"belt":
		_box(Vector3(0.0, 0.022, 0.0), Vector3(w * 0.8, 0.04, length * 0.94), PETROL)
		var direction := 0.0 if float(pad.get_meta("belt_speed")) >= 0.0 else PI
		_arrow(Vector3(w * 0.31, 0.053, 0.0), minf(w * 0.14, 0.35), CREAM, direction)
		for end in [-1.0, 1.0]:
			var roller := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, -0.35, end * length * 0.44))
			_part("pipe", roller.scaled_local(Vector3(0.55, w * 0.9, 0.55)), BRASS)
	elif kind == &"orbit":
		_box(Vector3(0.0, -0.66, 0.0), Vector3(w * 0.75, 0.55, length * 0.75), CORAL)
		_ring(Vector3(0.0, -1.1, 0.0), Vector2(w * 0.53, length * 0.53), 0.12, BRASS)
		for side in [-1.0, 1.0]:
			_ellipsoid(Vector3(side * w * 0.48, -0.75, 0.0), Vector3(0.4, 0.5, length * 0.7), PETROL)
	elif kind == &"pulse":
		for marking in 5:
			var z := -length * 0.35 + float(marking) * length * 0.175
			_box(Vector3(0.0, 0.023, z), Vector3(w * 0.78, 0.025, 0.12), CORAL)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (w * 0.5 + 0.18), -0.32, 0.0), Vector3(0.2, 0.3, length * 0.84), PETROL)
	elif kind == &"deck" and w > 1.8 and index % 3 == 1:
		_biplane(w, length, sector)
	elif kind == &"deck" and index % 3 == 0:
		for side in [-1.0, 1.0]:
			_bar(Vector3(side * w * 0.4, -0.3, length * 0.35), Vector3(0.0, -2.2, 0.0), 0.10, TEAL)
	if sector == 1 or sector == 9:
		for side in [-1.0, 1.0]:
			_crate(Vector3(side * (w * 0.5 + 0.56), -0.9, length * 0.12), Vector3(0.95, 1.5, minf(length * 0.64, 2.2)))
			_crate(Vector3(side * (w * 0.5 + 0.3), -2.3, -length * 0.12), Vector3(1.25, 1.25, minf(length * 0.64, 2.2)))
	if pad.has_meta("crosswind"):
		var wind: Vector3 = Basis(Vector3.UP, -yaw) * (pad.get_meta("crosswind") as Vector3)
		var side := signf(wind.x)
		_windsock(Vector3(side * (w * 0.5 + 0.7), 0.0, -length * 0.18), 0.7, atan2(-wind.z, wind.x), true)
	var visual := pad.get_node("Visual") as Node3D
	var deck := _finish(visual, "AirfieldDeck", 145.0, true)
	deck.rotation.y = yaw
	_pad_visuals[index] = [deck]
	if kind == &"belt":
		var tread := Node3D.new()
		tread.name = "BeltTread"
		tread.rotation.y = yaw
		tread.set_meta("span", length * 0.68)
		tread.set_meta("speed", float(pad.get_meta("belt_speed")))
		visual.add_child(tread)
		var direction := 0.0 if float(pad.get_meta("belt_speed")) >= 0.0 else PI
		for marker_index in 3:
			_begin()
			_arrow(Vector3(0.0, 0.061, 0.0), minf(w * 0.28, minf(length * 0.12, 0.58)), YELLOW, direction)
			var marker := _finish(tread, "Tread%02d" % marker_index, 145.0, false)
			marker.position.z = (float(marker_index) - 1.0) * length * 0.68 / 3.0
		_belts[index] = tread
		_pad_visuals[index].append(tread)
	if kind == &"pulse":
		_begin()
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (w * 0.5 + 0.35), -0.75, 0.0), Vector3(0.16, 0.14, length + 0.7), YELLOW)
			_box(Vector3(0.0, -0.75, side * (length * 0.5 + 0.35)), Vector3(w + 0.7, 0.14, 0.16), CORAL)
			_box(Vector3(side * (w * 0.5 + 0.35), -1.15, 0.0), Vector3(0.14, 0.8, 0.16), PETROL)
		var frame := _finish(pad, "RetractedPulseFrame", 145.0, false)
		frame.rotation.y = yaw
		_pad_visuals[index].append(frame)
		_begin()
		var lamp := Vector3(w * 0.5 + 0.3, 0.55, 0.0)
		_ellipsoid(lamp, Vector3(0.4, 0.65, 0.4), CORAL)
		_ring(lamp, Vector2.ONE * 0.32, 0.065, YELLOW)
		var beacon := _finish(visual, "PulseBeacon", 145.0, false)
		beacon.rotation.y = yaw
		beacon.visible = bool(pad.get_meta("pulse_warning", false))
		_pad_visuals[index].append(beacon)

func _fixed_guides(pad: PhysicsBody3D) -> void:
	var kind: StringName = pad.get_meta("kind")
	var rest: Vector3 = pad.get_meta("rest_position")
	var amplitude: float = pad.get_meta("motion_amplitude")
	var footprint: Vector2 = pad.get_meta("local_footprint")
	var basis := Basis(Vector3.UP, float(pad.get_meta("course_yaw")))
	if kind == &"orbit":
		var ring := Transform3D(basis, rest + Vector3.DOWN * 0.8)
		_part("ring", ring.scaled_local(Vector3(amplitude * 2.0, 2.5, amplitude * 1.3)), BRASS)
		for mark in 4:
			var angle := float(mark) * TAU / 4.0
			var point := rest + basis * Vector3(cos(angle) * amplitude, -1.0, sin(angle) * amplitude * 0.65)
			_box(point, Vector3(0.28, 0.6, 0.28), PETROL)
	elif kind == &"shuttle":
		var axis: Vector3 = pad.get_meta("motion_axis")
		var reach := amplitude + footprint.x * 0.5 + 1.0
		for side in [-1.0, 1.0]:
			var offset := basis * Vector3(0.0, -0.72, side * footprint.y * 0.32)
			_bar(rest + offset - axis * reach, rest + offset + axis * reach, 0.045, BRASS)
			for end in [-1.0, 1.0]:
				var anchor: Vector3 = rest + offset + axis * reach * end
				_box(anchor + Vector3(0.0, -0.6, 0.0), Vector3(0.22, 1.25, 0.22), TEAL)
				_ellipsoid(anchor, Vector3(0.32, 0.32, 0.32), YELLOW)
	else:
		for side in [-1.0, 1.0]:
			var anchor := rest + basis * Vector3(side * (footprint.x * 0.5 + 0.65), 0.0, 0.0)
			_bar(anchor + Vector3(0.0, -3.3, 0.0), anchor + Vector3(0.0, amplitude + 2.7, 0.0), 0.035, BRASS)
			_box(anchor + Vector3(0.0, -3.0, 0.0), Vector3(0.45, 0.4, 0.45), TEAL)
			_ellipsoid(anchor + Vector3(0.0, amplitude + 2.7, 0.0), Vector3(0.36, 0.36, 0.36), YELLOW)

func _gate(w: float, length: float, finish: bool, sector: int) -> void:
	var width := w * 0.5 + 0.3
	var height := 3.7
	var z := length * 0.22
	for side in [-1.0, 1.0]:
		_box(Vector3(side * width, 1.7, z), Vector3(0.16, height + 0.3, 0.18), YELLOW)
		_box(Vector3(side * width, 0.17, z), Vector3(0.45, 0.34, 0.5), PETROL)
		_bar(Vector3(side * (width - 0.55), 0.04, z), Vector3(side * width, 1.05, z), 0.075, BRASS)
		_bar(Vector3(side * width, 0.04, z - 0.52), Vector3(side * width, 0.95, z), 0.07, TEAL)
		_ring(Vector3(side * width, height + 0.22, z), Vector2.ONE * 0.22, 0.045, BRASS)
		_ellipsoid(Vector3(side * width, height + 0.42, z), Vector3(0.32, 0.38, 0.32), CORAL if finish else YELLOW)
		for band in 4:
			_box(Vector3(side * width, 0.6 + float(band) * 0.7, z + 0.1), Vector3(0.18, 0.2, 0.04), IVORY)
	_box(Vector3(0.0, height, z), Vector3(width * 2.0 + 0.16, 0.26, 0.2), YELLOW)
	_box(Vector3(0.0, height, z + 0.08), Vector3(1.56, 0.62, 0.06), BRASS)
	_box(Vector3(0.0, height, z + 0.12), Vector3(1.0, 0.5, 0.08), PETROL)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 1.12, height + 0.05, z + 0.1), Vector3(0.56, 0.11, 0.05), CORAL)
		_box(Vector3(side * 1.04, height - 0.1, z + 0.1), Vector3(0.42, 0.09, 0.05), CREAM)
	_ellipsoid(Vector3(0.0, height + 0.44, z + 0.08), Vector3(0.26, 0.32, 0.26), YELLOW if finish else CORAL)
	for i in 3:
		_box(Vector3((float(i) - 1.0) * 0.23, height, z + 0.17), Vector3(0.1, 0.22, 0.025), CREAM if finish or i <= sector % 3 else TEAL)
	if finish:
		for flag in 8:
			_box(Vector3(-width + 0.2 + float(flag) * (width * 2.0 - 0.4) / 7.0, height - 0.37, z), Vector3(0.27, 0.36, 0.055), CREAM if flag % 2 == 0 else PETROL)
	else:
		_windsock(Vector3(width + 0.75, 0.0, z - 0.5), 0.75)

func _biplane(w: float, length: float, sector: int) -> void:
	var tint := CORAL if sector % 2 == 0 else TEAL
	var body_x := -w * 0.5 - 0.25
	_ellipsoid(Vector3(body_x, -0.75, 0.0), Vector3(1.2, 0.9, maxf(length * 1.8, 5.2)), tint)
	_box(Vector3(0.0, -1.85, 0.0), Vector3(maxf(w + 3.2, 6.7), 0.12, length * 0.8), IVORY)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * maxf(w * 0.5 + 1.1, 2.6), -1.83, 0.0), Vector3(0.32, 0.16, length * 0.78), CORAL)
		_bar(Vector3(side * w * 0.37, -0.38, -length * 0.3), Vector3(side * maxf(w * 0.5 + 0.7, 2.2), -1.78, length * 0.3), 0.055, PETROL)
		_bar(Vector3(side * w * 0.37, -0.38, length * 0.3), Vector3(side * maxf(w * 0.5 + 0.7, 2.2), -1.78, -length * 0.3), 0.055, PETROL)
	_box(Vector3(body_x, -0.65, -length * 0.7), Vector3(2.3, 0.09, 0.72), IVORY)
	_box(Vector3(body_x, -0.43, -length * 0.7), Vector3(0.1, 0.4, 0.85), tint)
	var nose := maxf(length * 0.84, 2.4)
	_ellipsoid(Vector3(body_x, -0.75, nose), Vector3(0.78, 0.78, 0.55), BRASS)
	_box(Vector3(body_x, -0.75, nose + 0.3), Vector3(0.11, 1.3, 0.06), PETROL)
	_box(Vector3(body_x, -0.75, nose + 0.3), Vector3(1.3, 0.11, 0.06), PETROL)
	for side in [-1.0, 1.0]:
		_ellipsoid(Vector3(side * 0.55, -2.35, -0.4), Vector3(0.22, 0.48, 0.48), INK)
		_bar(Vector3(0.0, -1.3, -0.3), Vector3(side * 0.55, -2.35, -0.4), 0.07, BRASS)

func _hangar(at: Vector3) -> void:
	_box(at + Vector3(0.0, -0.25, 0.0), Vector3(12.0, 0.5, 14.0), PETROL)
	for side in [-1.0, 1.0]:
		_box(at + Vector3(side * 5.6, 3.2, 0.0), Vector3(0.25, 6.4, 13.0), TEAL)
		for rib in 5:
			var z := -6.0 + float(rib) * 3.0
			_bar(at + Vector3(side * 5.8, 0.0, z), at + Vector3(side * 5.8, 6.3, z), 0.22, BRASS)
			_bar(at + Vector3(side * 5.8, 6.3, z), at + Vector3(0.0, 9.0, z), 0.16, TEAL)
		var roof := Transform3D(Basis(Vector3.FORWARD, side * 0.43), at + Vector3(side * 2.8, 7.66, 0.0))
		_part("box", roof.scaled_local(Vector3(6.3, 0.13, 13.0)), CORAL)
	_box(at + Vector3(0.0, 9.15, 0.0), Vector3(1.4, 0.45, 11.2), BRASS)
	_box(at + Vector3(0.0, 3.1, -6.2), Vector3(11.2, 6.2, 0.2), TEAL)
	_box(at + Vector3(0.0, 5.3, 6.6), Vector3(5.1, 0.8, 0.12), IVORY)
	for side in [-1.0, 1.0]:
		_box(at + Vector3(side * 3.2, 5.3, 6.58), Vector3(1.1, 0.24, 0.08), YELLOW)
	for stripe in 5:
		_box(at + Vector3(-1.5 + float(stripe) * 0.75, 5.3, 6.68), Vector3(0.26, 0.35, 0.04), PETROL)
	for tank in 2:
		_cylinder(at + Vector3(-6.7, 1.6, -2.5 + float(tank) * 3.2), 0.75, 0.75, 3.2, BRASS)
	for crate in 5:
		_crate(at + Vector3(-4.0 + float(crate) * 1.8, 0.8, 4.2), Vector3(1.4, 1.5, 1.3))
	_windsock(at + Vector3(6.5, 1.0, 4.0), 1.0)

func _mail_crane(at: Vector3, side: float) -> void:
	_box(at, Vector3(4.2, 0.45, 5.0), PETROL)
	for leg in [-1.0, 1.0]:
		_box(at + Vector3(leg * 1.5, 4.0, 0.0), Vector3(0.3, 8.0, 0.4), TEAL)
		_bar(at + Vector3(leg * 1.5, 0.0, 0.0), at + Vector3(-leg * 1.5, 7.8, 0.0), 0.12, BRASS)
	_box(at + Vector3(-side * 1.7, 8.0, 0.0), Vector3(7.5, 0.4, 0.5), CORAL)
	_bar(at + Vector3(side * 1.4, 9.1, 0.0), at + Vector3(-side * 5.0, 8.0, 0.0), 0.09, BRASS)
	_bar(at + Vector3(-side * 4.5, 7.8, 0.0), at + Vector3(-side * 4.5, 3.3, 0.0), 0.035, INK)
	_crate(at + Vector3(-side * 4.5, 2.6, 0.0), Vector3(1.5, 1.4, 1.4))
	_windsock(at + Vector3(2.0, 2.0, 1.0), 1.0)

func _cargo_rig(at: Vector3) -> void:
	_box(at, Vector3(7.5, 0.5, 7.0), TEAL)
	for x in [-3.0, 3.0]:
		for z in [-2.7, 2.7]:
			_box(at + Vector3(x, 5.3, z), Vector3(0.22, 10.6, 0.22), PETROL)
			_bar(at + Vector3(x, 0.0, z), at + Vector3(-x, 5.2, z), 0.09, BRASS)
		_box(at + Vector3(x, 10.5, 0.0), Vector3(0.4, 0.4, 6.0), CORAL)
	for i in 6:
		_crate(at + Vector3(float(i % 3) * 1.8 - 1.8, 1.2 + float(i / 3) * 2.1, float(i % 2) * 1.8 - 0.9), Vector3(1.6, 2.0, 1.6))
	_box(at + Vector3(0.0, 10.6, 0.0), Vector3(6.7, 0.3, 0.4), TEAL)

func _airship(at: Vector3, size: float) -> void:
	_ellipsoid(at, Vector3(12.0, 9.0, 31.0) * size, IVORY)
	_ellipsoid(at + Vector3(0.0, -0.13, 0.0) * size, Vector3(12.12, 3.1, 29.2) * size, CORAL)
	_ellipsoid(at + Vector3(0.0, 0.72, 0.0) * size, Vector3(11.96, 1.15, 27.6) * size, YELLOW)
	_ellipsoid(at + Vector3(0.0, -1.1, 0.0) * size, Vector3(11.6, 0.95, 26.8) * size, TEAL)
	_ellipsoid(at + Vector3(0.0, 0.0, -15.3) * size, Vector3(2.4, 2.1, 1.8) * size, BRASS)
	for x in [-2.0, 2.0]:
		_bar(at + Vector3(x, -3.5, -3.0) * size, at + Vector3(x * 0.6, -6.2, -2.0) * size, 0.07 * size, PETROL)
		_bar(at + Vector3(x, -3.5, 3.0) * size, at + Vector3(x * 0.6, -6.2, 2.0) * size, 0.07 * size, PETROL)
	_box(at + Vector3(0.0, -6.0, 0.0) * size, Vector3(3.4, 1.7, 7.0) * size, TEAL)
	_box(at + Vector3(0.0, -5.8, -3.55) * size, Vector3(2.7, 0.75, 0.25) * size, CREAM)
	for window in 6:
		_box(at + Vector3(-1.73, -5.8, -2.6 + float(window) * 1.0) * size, Vector3(0.06, 0.6, 0.55) * size, CREAM)
		_box(at + Vector3(1.73, -5.8, -2.6 + float(window) * 1.0) * size, Vector3(0.06, 0.6, 0.55) * size, CREAM)
	for side in [-1.0, 1.0]:
		var pod := at + Vector3(side * 3.1, -5.4, 1.6) * size
		_bar(at + Vector3(side * 1.7, -5.7, 1.6) * size, pod, 0.11 * size, BRASS)
		_ellipsoid(pod, Vector3(0.85, 0.85, 2.1) * size, PETROL)
		_box(pod + Vector3(0.0, 0.0, 1.15) * size, Vector3(0.14, 2.3, 0.08) * size, BRASS)
		_box(pod + Vector3(0.0, 0.0, 1.15) * size, Vector3(2.3, 0.14, 0.08) * size, BRASS)
	_box(at + Vector3(0.0, 2.8, 12.5) * size, Vector3(0.22, 7.0, 5.8) * size, TEAL)
	_box(at + Vector3(0.0, 0.0, 12.5) * size, Vector3(12.0, 0.22, 5.8) * size, TEAL)
	_box(at + Vector3(0.0, 3.9, 13.4) * size, Vector3(0.25, 3.0, 1.3) * size, CORAL)
	_box(at + Vector3(0.0, 4.5, 12.2) * size, Vector3(0.28, 0.85, 3.4) * size, YELLOW)

func _lighthouse(at: Vector3, size: float) -> void:
	_ellipsoid(at + Vector3(0.0, -0.7, 0.0), Vector3(22.0, 6.0, 19.0) * size, Color("#617e78"))
	for level in 6:
		var radius := (3.0 - float(level) * 0.19) * size
		_cylinder(at + Vector3(0.0, (float(level) * 4.0 + 2.0) * size, 0.0), radius, radius - 0.19 * size, 4.0 * size, IVORY if level % 2 == 0 else CORAL)
	_cylinder(at + Vector3(0.0, 24.2 * size, 0.0), 2.9 * size, 2.9 * size, 0.35 * size, PETROL)
	_ring(at + Vector3(0.0, 24.75 * size, 0.0), Vector2.ONE * (2.82 * size), 0.12 * size, BRASS)
	_cylinder(at + Vector3(0.0, 25.5 * size, 0.0), 1.6 * size, 1.6 * size, 2.3 * size, YELLOW)
	_ellipsoid(at + Vector3(0.0, 25.5 * size, 0.0), Vector3(2.2, 1.8, 2.2) * size, CREAM)
	_ring(at + Vector3(0.0, 25.5 * size, 0.0), Vector2.ONE * (1.88 * size), 0.10 * size, BRASS)
	for i in 8:
		var angle := float(i) * TAU / 8.0
		_box(at + Vector3(cos(angle) * 1.65, 25.5, sin(angle) * 1.65) * size, Vector3(0.13, 2.6, 0.13) * size, PETROL)
	_cylinder(at + Vector3(0.0, 27.3 * size, 0.0), 3.0 * size, 0.0, 1.5 * size, PETROL)
	_ellipsoid(at + Vector3(0.0, 28.2 * size, 0.0), Vector3(0.85, 0.85, 0.85) * size, BRASS)
	_bar(at + Vector3(0.0, 28.0, 0.0) * size, at + Vector3(0.0, 31.0, 0.0) * size, 0.10 * size, BRASS)
	_ellipsoid(at + Vector3(0.0, 31.1 * size, 0.0), Vector3(0.45, 0.45, 0.45) * size, YELLOW)

func _crate(at: Vector3, size: Vector3) -> void:
	_box(at, size, DECK)
	for side in [-1.0, 1.0]:
		_box(at + Vector3(side * size.x * 0.3, 0.0, 0.0), Vector3(0.09, size.y + 0.035, size.z + 0.035), PETROL)
	_box(at + Vector3(0.0, size.y * 0.2, size.z * 0.505), Vector3(size.x * 0.3, size.y * 0.26, 0.02), CREAM)
	_box(at + Vector3(0.0, size.y * 0.2, size.z * 0.52), Vector3(size.x * 0.19, 0.07, 0.02), CORAL)

func _windsock(at: Vector3, size: float, yaw := 0.0, crosswind := false) -> void:
	_bar(at, at + Vector3(0.0, 5.0, 0.0) * size, 0.08 * size, CORAL if crosswind else BRASS)
	var rotation := Basis(Vector3.UP, yaw)
	for band in 6:
		var radius := (0.38 - float(band) * 0.041) * size
		var pose := Transform3D(rotation * Basis(Vector3.BACK, -PI * 0.5 + 0.12), at + rotation * Vector3(0.2 + float(band) * 0.35, 4.8 - float(band) * 0.045, 0.0) * size)
		var tint := YELLOW if band % 2 == 0 else PETROL
		if not crosswind:
			tint = CORAL if band % 2 == 0 else CREAM
		_part("pipe", pose.scaled_local(Vector3(radius * 2.0, 0.36 * size, radius * 2.0)), tint)

func _seaplane(at: Vector3) -> void:
	_ellipsoid(at, Vector3(1.45, 1.5, 8.0), CORAL)
	_ellipsoid(at + Vector3(0.0, 0.12, 0.1), Vector3(1.52, 0.34, 6.8), YELLOW)
	_ellipsoid(at + Vector3(0.0, 0.55, 0.25), Vector3(0.95, 0.7, 1.9), PETROL)
	_box(at + Vector3(0.0, 0.76, -0.65), Vector3(0.88, 0.32, 0.08), CREAM)
	for y in [-0.7, 1.0]:
		_box(at + Vector3(0.0, y, -0.35), Vector3(11.5, 0.14, 2.1), IVORY)
		for side in [-1.0, 1.0]:
			_box(at + Vector3(side * 4.75, y + 0.015, -0.35), Vector3(0.75, 0.17, 2.11), CORAL)
			_box(at + Vector3(side * 3.7, y + 0.02, -0.35), Vector3(0.42, 0.16, 1.55), TEAL)
			_box(at + Vector3(side * 3.7, y + 0.025, -0.35), Vector3(0.18, 0.165, 0.75), YELLOW)
	for side in [-1.0, 1.0]:
		for z in [-1.1, 0.4]:
			_bar(at + Vector3(side * 4.0, -0.7, z), at + Vector3(side * 4.0, 1.0, z), 0.075, PETROL)
		_bar(at + Vector3(side * 1.2, -1.8, 0.0), at + Vector3(side * 0.4, -0.5, -0.4), 0.085, BRASS)
		_bar(at + Vector3(side * 1.2, -1.8, -1.4), at + Vector3(side * 0.4, -0.5, -1.1), 0.075, BRASS)
		_ellipsoid(at + Vector3(side * 1.2, -2.0, -0.35), Vector3(0.65, 0.6, 4.9), PETROL)
	_bar(at + Vector3(-1.2, -1.9, -0.4), at + Vector3(1.2, -1.9, -0.4), 0.07, BRASS)
	_box(at + Vector3(0.0, 0.3, 3.1), Vector3(3.5, 0.12, 1.25), IVORY)
	_box(at + Vector3(0.0, 0.95, 3.0), Vector3(0.12, 1.5, 1.35), TEAL)
	_box(at + Vector3(0.0, 1.1, 3.35), Vector3(0.15, 1.1, 0.42), YELLOW)
	_ellipsoid(at + Vector3(0.0, 0.0, -3.7), Vector3(1.2, 1.2, 0.75), PETROL)
	_ellipsoid(at + Vector3(0.0, 0.0, -4.18), Vector3(0.42, 0.42, 0.42), CORAL)
	_box(at + Vector3(0.0, 0.0, -4.15), Vector3(0.13, 3.2, 0.08), BRASS)
	_box(at + Vector3(0.0, 0.0, -4.15), Vector3(3.2, 0.13, 0.08), BRASS)

func _turbine(at: Vector3, scale_factor: float) -> void:
	_box(at, Vector3(5.0, 0.5, 5.0) * scale_factor, PETROL)
	_cylinder(at + Vector3(0.0, 5.0, 0.0) * scale_factor, 0.8 * scale_factor, 0.48 * scale_factor, 10.0 * scale_factor, TEAL)
	var hub := at + Vector3(0.0, 11.0, 0.0) * scale_factor
	_ellipsoid(hub, Vector3(1.5, 1.5, 1.5) * scale_factor, YELLOW)
	for blade in 3:
		var angle := float(blade) * TAU / 3.0 + 0.3
		var blade_pose := Transform3D(Basis(Vector3.BACK, angle), hub)
		_part("box", blade_pose.translated_local(Vector3(0.0, 3.0, 0.0) * scale_factor).scaled_local(Vector3(0.58, 5.7, 0.2) * scale_factor), IVORY)
		_part("box", blade_pose.translated_local(Vector3(0.0, 5.4, 0.0) * scale_factor).scaled_local(Vector3(0.64, 0.8, 0.23) * scale_factor), CORAL)

func _signal_tower(at: Vector3) -> void:
	_box(at, Vector3(7.0, 0.7, 7.0), PETROL)
	for side in [-1.0, 1.0]:
		_bar(at + Vector3(side * 2.8, 0.0, 0.0), at + Vector3(side * 1.2, 17.0, 0.0), 0.3, TEAL)
		for level in 5:
			var y := float(level) * 3.0
			var spread := 2.8 - y * 0.09
			_bar(at + Vector3(side * spread, y, 0.0), at + Vector3(-side * (spread - 0.27), y + 3.0, 0.0), 0.11, BRASS)
	_box(at + Vector3(0.0, 9.2, 0.0), Vector3(4.2, 0.24, 2.6), TEAL)
	_ring(at + Vector3(0.0, 9.7, 0.0), Vector2(2.1, 1.35), 0.08, BRASS)
	_box(at + Vector3(0.0, 16.8, 0.0), Vector3(4.5, 0.3, 3.0), CORAL)
	var dish := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.32), at + Vector3(0.0, 18.7, 0.0))
	_part("drum", dish.scaled_local(Vector3(6.0, 0.3, 6.0)), IVORY)
	_ring(at + Vector3(0.0, 17.3, 0.0), Vector2(2.3, 1.55), 0.09, BRASS)
	_bar(at + Vector3(0.0, 18.7, 0.0), at + Vector3(0.0, 19.8, 3.0), 0.12, PETROL)
	_ellipsoid(at + Vector3(0.0, 19.8, 3.0), Vector3(0.7, 0.7, 0.7), YELLOW)
	_bar(at + Vector3(0.0, 16.8, -0.8), at + Vector3(0.0, 22.8, -0.8), 0.14, BRASS)
	_box(at + Vector3(0.0, 21.6, -0.8), Vector3(3.4, 0.1, 0.1), CREAM)
	_ellipsoid(at + Vector3(0.0, 23.0, -0.8), Vector3(0.52, 0.52, 0.52), CORAL)
	_windsock(at + Vector3(2.0, 17.0, 0.0), 0.8)

func _cloud_bank(at: Vector3, scale_factor := 1.0) -> void:
	_ellipsoid(at + Vector3(0.0, -0.45, 0.0) * scale_factor, Vector3(9.5, 2.2, 6.2) * scale_factor, Color("#b8ccc8"))
	_ellipsoid(at, Vector3(7.6, 3.2, 5.4) * scale_factor, IVORY)
	_ellipsoid(at + Vector3(-2.6, 0.55, 0.4) * scale_factor, Vector3(5.2, 2.8, 4.4) * scale_factor, CREAM)
	_ellipsoid(at + Vector3(2.4, 0.75, -0.3) * scale_factor, Vector3(5.6, 3.1, 4.6) * scale_factor, CREAM)
	_ellipsoid(at + Vector3(0.3, 1.35, 0.1) * scale_factor, Vector3(4.2, 2.5, 3.8) * scale_factor, CREAM)

func _environment() -> void:
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = preload("res://art/world/airmail-bay.jpg")
	sky_material.energy_multiplier = 1.05
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d2e6e4")
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#bdd8d4")
	environment.fog_light_energy = 0.76
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "CoastalDaylight"
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "LateAfternoonSun"
	sun.rotation_degrees = Vector3(-37.0, -32.0, 0.0)
	sun.light_color = Color("#ffecc8")
	sun.light_energy = 0.74
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 52.0
	sun.shadow_bias = 0.25
	sun.shadow_normal_bias = 4.0
	add_child(sun)

func _begin() -> void:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_builder.set_material(_material)

func _finish(parent: Node3D, mesh_name: String, distance: float, shadows: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = _builder.commit()
	instance.visibility_range_end = distance
	instance.visibility_range_end_margin = 15.0 if distance > 0.0 else 0.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _box(at: Vector3, size: Vector3, color: Color) -> void:
	_part("box", Transform3D(Basis.IDENTITY.scaled(size), at), color)

func _ellipsoid(at: Vector3, size: Vector3, color: Color) -> void:
	_part("sphere", Transform3D(Basis.IDENTITY.scaled(size), at), color)

func _cylinder(at: Vector3, bottom: float, top: float, height: float, color: Color) -> void:
	var key := "cylinder_%.3f_%.3f" % [bottom, top]
	if not _primitives.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = bottom
		mesh.top_radius = top
		mesh.height = 1.0
		mesh.radial_segments = 12
		mesh.rings = 0
		_primitives[key] = mesh.get_mesh_arrays()
	_part(key, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, height, 1.0)), at), color)

func _ring(at: Vector3, radius: Vector2, thickness: float, color: Color) -> void:
	_part("ring", Transform3D(Basis.IDENTITY.scaled(Vector3(radius.x * 2.0, thickness / 0.04, radius.y * 2.0)), at), color)

func _bar(first: Vector3, second: Vector3, width: float, color: Color) -> void:
	var direction := second - first
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
	_part("pipe", Transform3D(basis.scaled_local(Vector3(width, direction.length(), width)), (first + second) * 0.5), color)

func _arrow(at: Vector3, size: float, color: Color, yaw: float) -> void:
	_builder.set_color(color.srgb_to_linear())
	_builder.set_normal(Vector3.UP)
	for vertex in [Vector3(-size, 0.0, size * 0.45), Vector3(0.0, 0.0, -size * 0.7), Vector3(0.0, 0.0, -size * 0.2), Vector3(0.0, 0.0, -size * 0.2), Vector3(0.0, 0.0, -size * 0.7), Vector3(size, 0.0, size * 0.45)]:
		_builder.add_vertex(at + Basis(Vector3.UP, yaw) * vertex)

func _part(primitive: String, pose: Transform3D, color: Color) -> void:
	if not _primitives.has(primitive):
		match primitive:
			"box":
				var mesh := BoxMesh.new()
				mesh.size = Vector3.ONE
				_primitives[primitive] = mesh.get_mesh_arrays()
			"sphere":
				var mesh := SphereMesh.new()
				mesh.radius = 0.5
				mesh.height = 1.0
				mesh.radial_segments = 12
				mesh.rings = 5
				_primitives[primitive] = mesh.get_mesh_arrays()
			"drum":
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.5
				mesh.bottom_radius = 0.5
				mesh.height = 1.0
				mesh.radial_segments = 24
				mesh.rings = 0
				_primitives[primitive] = mesh.get_mesh_arrays()
			"ring":
				var mesh := TorusMesh.new()
				mesh.inner_radius = 0.46
				mesh.outer_radius = 0.5
				mesh.rings = 24
				mesh.ring_segments = 4
				_primitives[primitive] = mesh.get_mesh_arrays()
			"pipe":
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.5
				mesh.bottom_radius = 0.5
				mesh.height = 1.0
				mesh.radial_segments = 8
				mesh.rings = 0
				_primitives[primitive] = mesh.get_mesh_arrays()
	var arrays: Array = _primitives[primitive]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := pose.basis.inverse().transposed()
	_builder.set_color(color.srgb_to_linear())
	for index in indices:
		_builder.set_normal((normal_basis * normals[index]).normalized())
		_builder.add_vertex(pose * vertices[index])

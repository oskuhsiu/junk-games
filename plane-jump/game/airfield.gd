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
const Course := preload("res://course.gd")
const LAVA_SHADER := preload("res://fx/lava_sea.gdshader")
const OBSIDIAN := Color("211f2d")
const BASALT := Color("393141")
const COPPER := Color("bb6d45")
const PUMICE := Color("d2c8be")
const AMBER := Color("ffb653")
const AQUA := Color("63f6e3")
const EMBER := Color("ff642d")
const VIOLET := Color("b897f1")

var _material: StandardMaterial3D
var _primitives: Dictionary = {}
var _builder: SurfaceTool
var _course: Node3D
var _sector_nodes: Dictionary = {}
var _pad_visuals: Dictionary = {}
var _pending: Array[int] = []
var _belts: Dictionary = {}
var _hot_visuals: Dictionary = {}
var _current_sector := -1
var _magma := false
var _glass: StandardMaterial3D
var _luminous: StandardMaterial3D
var _lava: MeshInstance3D
var _embers: MultiMeshInstance3D
var _streaks: MultiMeshInstance3D
var _puffs: MultiMeshInstance3D
var _rush_travel := 0.0
var _ember_travel := 0.0

func dress(course: Node3D, initial_sector := 0) -> void:
	_course = course
	_magma = course.route == &"magma"
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = false
	_material.roughness = 0.72
	_material.metallic_specular = 0.42
	if _magma:
		_glass = _material.duplicate()
		_glass.roughness = 0.16
		_glass.metallic = 0.38
		_luminous = _material.duplicate()
		_luminous.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_environment()
	_build_air_effects()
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
				_hot_visuals.erase(index)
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
		var axis: int = tread.get_meta("axis")
		for marker: Node3D in tread.get_children():
			marker.position[axis] = fposmod(marker.position[axis] + speed * delta + span * 0.5, span) - span * 0.5
	for index: int in _hot_visuals:
		var node: Node3D = _hot_visuals[index]
		var pad: PhysicsBody3D = _course.pads[index]
		match pad.get_meta(&"kind"):
			&"geyser":
				_update_vent_visual(pad, node)
			&"scorch":
				var heat: float = pad.get_meta(&"heat")
				var hot := smoothstep(0.0, 0.65, heat)
				var white := smoothstep(0.68, 1.0, heat)
				var plate: StandardMaterial3D = node.material_override
				plate.albedo_color = Color("352f3b").lerp(EMBER, hot).lerp(Color("fff4d1"), white)
				plate.emission_energy_multiplier = hot * 1.25 + white
				node.position.x = sin(heat * 57.0) * white * 0.042
			&"spinner":
				node.rotation.y = _course.spinner_heading(pad)

func _dress_index(index: int) -> void:
	var pad: PhysicsBody3D = _course.pads[index]
	var sector: int = pad.get_meta("sector")
	_dress_pad(pad)
	if pad.get_meta("kind") in [&"shuttle", &"lift", &"orbit", &"ferry", &"tilt"]:
		_begin()
		_fixed_guides(pad)
		_finish(_sector_nodes[sector], "PlatformGuide%03d" % index, 145.0, false)

func _dress_landmark(sector: int, context: Node3D) -> void:
	if _magma:
		_dress_caldera(sector, context)
		return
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
	if _magma:
		_dress_magma_pad(pad)
		return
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
		_dress_tread(pad, visual, YELLOW)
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
	var footprint: Vector2 = pad.get_meta("local_footprint")
	var basis := Basis(Vector3.UP, float(pad.get_meta("course_yaw")))
	if kind == &"tilt":
		var axle := Transform3D(basis * Basis(Vector3.BACK, PI * 0.5), rest - Vector3.UP * 0.83)
		_part("pipe", axle.scaled_local(Vector3(0.47, footprint.x + 1.0, 0.47)), COPPER)
		for side in [-1.0, 1.0]:
			var foundation := rest + basis * Vector3(side * (footprint.x * 0.5 + 0.34), -1.1, 0.0)
			_box(foundation, Vector3(0.48, 1.2, 0.80), OBSIDIAN)
			_ellipsoid(foundation + Vector3.UP * 0.27, Vector3(0.36, 0.37, 0.42), AMBER)
		return
	var amplitude: float = pad.get_meta("motion_amplitude")
	if kind == &"ferry":
		var reach := amplitude + footprint.y * 0.5 + 0.45
		for side in [-1.0, 1.0]:
			var rail := rest + basis * Vector3(side * footprint.x * 0.36, -0.66, 0.0)
			_bar(rail + basis.z * reach, rail - basis.z * reach, 0.13, COPPER)
			for end in [-1.0, 1.0]:
				_box(rail + basis.z * reach * end - Vector3.UP * 0.13, Vector3(0.34, 0.4, 0.34), AQUA)
		for tie in range(-3, 4):
			var center := rest + basis.z * reach * float(tie) / 3.0 - Vector3.UP * 0.79
			_bar(center - basis.x * footprint.x * 0.5, center + basis.x * footprint.x * 0.5, 0.12, BASALT)
		return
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
	sky_material.panorama = preload("res://art/world/magma-caldera.jpg") if _magma else preload("res://art/world/airmail-bay.jpg")
	sky_material.energy_multiplier = 1.03 if _magma else 1.05
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	if _magma:
		environment.sky_rotation.y = PI
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d4c7df") if _magma else Color("#d2e6e4")
	environment.ambient_light_energy = 0.55 if _magma else 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("77413c") if _magma else Color("#bdd8d4")
	environment.fog_light_energy = 0.82 if _magma else 0.76
	environment.fog_density = 0.0045 if _magma else 0.0016
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "CalderaTwilight" if _magma else "CoastalDaylight"
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "LateAfternoonSun"
	sun.rotation_degrees = Vector3(-37.0, -32.0, 0.0)
	sun.light_color = Color("ffdac0") if _magma else Color("#ffecc8")
	sun.light_energy = 0.62 if _magma else 0.74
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

func _cylinder(at: Vector3, bottom: float, top: float, height: float, color: Color, sides := 12) -> void:
	var key := "cylinder_%.3f_%.3f_%d" % [bottom, top, sides]
	if not _primitives.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = bottom
		mesh.top_radius = top
		mesh.height = 1.0
		mesh.radial_segments = sides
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

func _dress_tread(pad: PhysicsBody3D, visual: Node3D, accent: Color) -> void:
	var footprint: Vector2 = pad.get_meta(&"local_footprint")
	var index: int = pad.get_meta(&"index")
	var sideways: bool = pad.get_meta(&"kind") == &"crossbelt"
	var axis := 0 if sideways else 2
	var span: float = (footprint.x if sideways else footprint.y) * 0.68
	var speed := float(pad.get_meta(&"belt_speed"))
	var direction := (-PI * 0.5 if speed > 0.0 else PI * 0.5) if sideways else (0.0 if speed > 0.0 else PI)
	var tread := Node3D.new()
	tread.name = "BeltTread"
	tread.rotation.y = float(pad.get_meta(&"course_yaw"))
	tread.set_meta(&"axis", axis)
	tread.set_meta(&"span", span)
	tread.set_meta(&"speed", speed if sideways else -speed)
	visual.add_child(tread)
	for marker_index in 3:
		_begin()
		_arrow(Vector3(0.0, 0.066, 0.0), minf(minf(footprint.x * 0.25, footprint.y * 0.13), 0.57), accent, direction)
		var marker := _finish(tread, "Tread%02d" % marker_index, 145.0, false)
		marker.position[axis] = (float(marker_index) - 1.0) * span / 3.0
		if _magma:
			marker.material_override = _luminous
	_belts[index] = tread
	_pad_visuals[index].append(tread)

func _dress_magma_pad(pad: PhysicsBody3D) -> void:
	var kind: StringName = pad.get_meta(&"kind")
	var index: int = pad.get_meta(&"index")
	var sector: int = pad.get_meta(&"sector")
	var yaw: float = pad.get_meta(&"course_yaw")
	var heading := float(pad.get_meta(&"heading")) - yaw
	var footprint: Vector2 = pad.get_meta(&"local_footprint")
	var w := footprint.x
	var depth := footprint.y
	var visual := pad.get_node(^"Visual") as Node3D
	var ash := PUMICE.lerp(Color("e9e4df"), float(sector % 9) / 14.0)
	var accent := COPPER
	match kind:
		&"bounce", &"spring", &"spinner", &"checkpoint", &"finish":
			accent = AMBER
		&"ferry", &"catapult", &"geyser", &"crossbelt", &"shuttle", &"lift":
			accent = AQUA
		&"slide", &"orbit", &"pulse":
			accent = VIOLET
		&"scorch", &"sinker", &"crumble":
			accent = EMBER
	_begin()
	if kind == &"drum":
		_part("drum", Transform3D(Basis.IDENTITY.scaled(Vector3(w, 0.60, w)), Vector3(0.0, -0.37, 0.0)), OBSIDIAN)
		_part("drum", Transform3D(Basis.IDENTITY.scaled(Vector3(w, 0.09, w)), Vector3(0.0, -0.045, 0.0)), ash)
		_ring(Vector3(0.0, 0.012, 0.0), Vector2.ONE * w * 0.43, 0.08, COPPER)
		_ring(Vector3(0.0, 0.019, 0.0), Vector2.ONE * w * 0.27, 0.058, BASALT)
		_cylinder(Vector3(0.0, -1.2, 0.0), w * 0.21, w * 0.36, 1.0, BASALT)
	else:
		_box(Vector3(0.0, -0.35, 0.0), Vector3(w, 0.62, depth), OBSIDIAN)
		_box(Vector3(0.0, -0.052, 0.0), Vector3(w * 0.94, 0.105, depth * 0.936), ash)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (w * 0.5 - 0.09), -0.17, 0.0), Vector3(0.16, 0.13, depth * 0.86), BASALT)
			_box(Vector3(side * w * 0.42, 0.012, -depth * 0.38), Vector3(0.10, 0.028, depth * 0.14), accent)
			_box(Vector3(side * w * 0.42, 0.012, depth * 0.38), Vector3(0.10, 0.028, depth * 0.14), accent)
			_box(Vector3(0.0, 0.014, side * depth * 0.45), Vector3(w * 0.82, 0.034, 0.047), accent)
		var ribs := maxi(2, int(depth / 1.1))
		for i in range(1, ribs):
			var z := depth * (float(i) / ribs - 0.5)
			_box(Vector3(0.0, 0.002, z), Vector3(w * 0.89, 0.008, 0.02), ash.darkened(0.19))
	if kind not in [&"bounce", &"slide", &"catapult", &"geyser", &"spinner", &"scorch", &"belt", &"crossbelt"]:
		_arrow(Vector3(0.0, 0.027, -depth * 0.26), minf(w * 0.26, 0.58), OBSIDIAN, heading)
	match kind:
		&"checkpoint", &"finish":
			_magma_post(w, depth, kind == &"finish")
		&"bounce", &"spring":
			_box(Vector3(0.0, 0.012, 0.0), Vector3(w * 0.72, 0.065, depth * 0.70), COPPER if kind == &"bounce" else OBSIDIAN)
			for side in [-1.0, 1.0]:
				for coil in 3:
					_ring(Vector3(side * w * 0.29, -0.64 - float(coil) * 0.20, 0.0), Vector2.ONE * 0.44, 0.11, AMBER)
		&"catapult":
			var ramp := Transform3D(Basis(Vector3.RIGHT, 0.092), Vector3(0.0, 0.12, 0.0))
			_part("box", ramp.scaled_local(Vector3(w * 0.76, 0.10, depth * 0.74)), Color("234653"))
			_box(Vector3(0.0, -0.8, -depth * 0.16), Vector3(w * 0.72, 0.45, depth * 0.55), BASALT)
		&"geyser":
			_part("drum", Transform3D(Basis.IDENTITY.scaled(Vector3(w * 0.61, 0.17, w * 0.61)), Vector3(0.0, 0.025, 0.0)), OBSIDIAN)
			_ring(Vector3(0.0, 0.12, 0.0), Vector2.ONE * w * 0.28, 0.095, AQUA)
			_ring(Vector3(0.0, 0.13, 0.0), Vector2.ONE * w * 0.19, 0.075, COPPER)
			for i in 6:
				var point := Vector3.RIGHT.rotated(Vector3.UP, float(i) * TAU / 6.0) * w * 0.35
				_box(point + Vector3.UP * 0.07, Vector3(0.17, 0.12, 0.17), AQUA)
		&"sinker", &"crumble":
			_box(Vector3(0.0, -0.67, 0.0), Vector3(w * 0.79, 0.42, depth * 0.82), BASALT)
			for side: float in [-1.0, 1.0]:
				var x := side * w * 0.40
				_bar(Vector3(x, -0.59, -depth * 0.36), Vector3(x, -0.81, -depth * 0.04), 0.12, EMBER)
				_bar(Vector3(x, -0.81, -depth * 0.04), Vector3(x, -0.57, depth * 0.34), 0.12, AMBER)
			for i in 4:
				var p := Vector3((float(i) - 1.5) * w * 0.24, 0.014, -depth * 0.19 * pow(-1.0, i))
				_bar(p, p + Vector3(w * 0.10, 0.0, depth * 0.38 * pow(-1.0, i)), 0.048, BASALT)
		&"tilt":
			_box(Vector3(0.0, 0.021, 0.0), Vector3(w * 0.91, 0.038, 0.31), COPPER)
			_box(Vector3(0.0, -0.56, 0.0), Vector3(w * 0.92, 0.29, 0.52), BASALT)
		&"scorch":
			_box(Vector3(0.0, 0.007, 0.0), Vector3(w * 0.84, 0.04, depth * 0.79), OBSIDIAN)
		&"spinner":
			_ring(Vector3(0.0, 0.021, 0.0), Vector2.ONE * float(pad.get_meta(&"sweep_radius")), 0.12, AMBER)
			_cylinder(Vector3(0.0, 0.20, 0.0), 0.29, 0.21, 0.44, OBSIDIAN)
		&"belt", &"crossbelt":
			_box(Vector3(0.0, 0.022, 0.0), Vector3(w * 0.86, 0.045, depth * 0.87), BASALT)
			for i in range(-3, 4):
				var seam := Vector3(0.0, 0.05, depth * float(i) * 0.12)
				if kind == &"crossbelt":
					seam = Vector3(w * float(i) * 0.12, 0.05, 0.0)
				_box(seam, Vector3(0.025, 0.012, depth * 0.86) if kind == &"crossbelt" else Vector3(w * 0.86, 0.012, 0.025), ash.darkened(0.35))
		&"pulse":
			for i in range(-2, 3):
				_box(Vector3(0.0, 0.024, float(i) * depth * 0.16), Vector3(w * 0.79, 0.04, 0.08), VIOLET)
		&"ferry", &"shuttle", &"lift", &"orbit":
			for side in [-1.0, 1.0]:
				_box(Vector3(side * w * 0.40, -0.56, 0.0), Vector3(0.29, 0.32, depth * 0.87), BASALT)
				_ellipsoid(Vector3(side * w * 0.41, -0.61, depth * 0.24), Vector3(0.25, 0.21, 0.56), accent)
		&"beam":
			_box(Vector3(0.0, -0.58, 0.0), Vector3(w * 0.47, 0.42, depth * 0.96), BASALT)
	if pad.has_meta(&"crosswind"):
		var wind: Vector3 = pad.get_meta(&"crosswind")
		var side := signf(wind.rotated(Vector3.UP, -yaw).x)
		_windsock(Vector3(side * (w * 0.5 + 0.46), 0.0, 0.0), 0.72, 0.0 if side > 0.0 else PI, true)
	var base_mesh := _finish(visual, "CalderaDeck", 175.0, true)
	base_mesh.rotation.y = yaw
	_pad_visuals[index] = [base_mesh]
	match kind:
		&"slide":
			_begin()
			_box(Vector3(0.0, 0.025, 0.0), Vector3(w * 0.76, 0.068, depth * 0.90), Color("234553"))
			for i in 7:
				var x := (float(i) / 6.0 - 0.5) * w * 0.63
				var z := (float(i % 3) - 1.0) * depth * 0.12
				_box(Vector3(x, 0.063, z), Vector3(0.045, 0.019, depth * (0.44 + 0.12 * float(i % 3))), VIOLET if i % 2 == 0 else AQUA)
			var glass := _finish(visual, "Fireglass", 175.0, false)
			glass.rotation.y = yaw
			glass.material_override = _glass
			_pad_visuals[index].append(glass)
		&"pulse":
			_begin()
			for side in [-1.0, 1.0]:
				_box(Vector3(side * (w * 0.5 + 0.24), -0.53, 0.0), Vector3(0.13, 0.18, depth + 0.49), VIOLET)
				_box(Vector3(0.0, -0.53, side * (depth * 0.5 + 0.24)), Vector3(w + 0.49, 0.18, 0.13), BASALT)
			var frame := _finish(pad, "ColdFrame", 175.0, false)
			frame.rotation.y = yaw
			_pad_visuals[index].append(frame)
			_begin()
			_ellipsoid(Vector3(w * 0.5 + 0.25, 0.23, 0.0), Vector3(0.5, 0.72, 0.5), EMBER)
			var lamp := _finish(visual, "PulseBeacon", 175.0, false)
			lamp.rotation.y = yaw
			lamp.material_override = _luminous
			lamp.visible = bool(pad.get_meta(&"pulse_warning"))
			_pad_visuals[index].append(lamp)
		&"belt", &"crossbelt":
			_dress_tread(pad, visual, accent)
		&"bounce", &"spring", &"catapult":
			_begin()
			if kind == &"bounce":
				for i in [0.11, 0.22, 0.33]:
					_ring(Vector3(0.0, 0.055, 0.0), Vector2(w, depth) * i, 0.07, AMBER)
			else:
				for i: float in [-0.23, 0.02, 0.25]:
					var y := 0.18 - i * depth * 0.092 if kind == &"catapult" else 0.055
					_arrow(Vector3(0.0, y, i * depth), minf(w * 0.29, 0.80), accent, heading)
			var lights := _finish(visual, "LaunchMarks", 175.0, false)
			lights.rotation.y = yaw
			lights.material_override = _luminous
			_pad_visuals[index].append(lights)
		&"scorch":
			_begin()
			for i in range(-4, 5):
				_box(Vector3(w * float(i) * 0.087, 0.037, 0.0), Vector3(w * 0.05, 0.033, depth * 0.74), Color.WHITE)
			var bars := _finish(visual, "ForgeGrate", 175.0, false)
			var hot := StandardMaterial3D.new()
			hot.albedo_color = Color("352f3b")
			hot.emission_enabled = true
			hot.emission = Color("ff983e")
			hot.emission_energy_multiplier = 0.0
			bars.rotation.y = yaw
			bars.material_override = hot
			_pad_visuals[index].append(bars)
			_hot_visuals[index] = bars
		&"spinner":
			_begin()
			var reach: float = pad.get_meta(&"sweep_radius")
			_box(Vector3.UP * Course.SWEEPER_HEIGHT, Vector3(2.0 * reach, 0.13, 0.15), EMBER)
			_box(Vector3.UP * (Course.SWEEPER_HEIGHT + 0.038), Vector3(2.0 * reach, 0.08, 0.065), AMBER)
			for side in [-1.0, 1.0]:
				_ellipsoid(Vector3(reach * side, Course.SWEEPER_HEIGHT, 0.0), Vector3(0.25, 0.22, 0.24), Color("fff0ad"))
			var bar := _finish(visual, "Sweeper", 175.0, false)
			bar.material_override = _luminous
			bar.rotation.y = _course.spinner_heading(pad)
			_pad_visuals[index].append(bar)
			_hot_visuals[index] = bar
		&"geyser":
			_dress_vent(pad, visual, index)

func _magma_post(w: float, depth: float, finish: bool) -> void:
	var height := 6.0 if finish else 3.4
	var sign_width := w * 0.46
	var z := depth * 0.13
	for side in [-1.0, 1.0]:
		var foot := Vector3(side * sign_width, 0.0, z)
		var tip := Vector3(side * sign_width * 0.84, height, z)
		_bar(foot, tip, 0.62 if finish else 0.42, BASALT)
		_bar(foot + Vector3(0.0, 0.28, 0.27), tip + Vector3(0.0, -0.08, 0.27), 0.083, AMBER)
		_cylinder(foot - Vector3.UP * 1.05, 0.50, 0.8, 1.9, OBSIDIAN)
		_ellipsoid(tip + Vector3.UP * 0.18, Vector3(0.48, 0.74, 0.52), AMBER)
	_box(Vector3(0.0, height, z), Vector3(sign_width * 1.7, 0.58, 0.52), OBSIDIAN)
	_box(Vector3(0.0, height - 0.2, z + 0.28), Vector3(sign_width * 1.6, 0.10, 0.05), AMBER)
	_part("ring", Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled_local(Vector3(1.7, 1.7, 1.7) * (1.55 if finish else 1.0)), Vector3(0.0, height + 0.13, z + 0.32)), AQUA if finish else COPPER)
	_ellipsoid(Vector3(0.0, height + 0.13, z + 0.46), Vector3(0.43, 0.43, 0.30), AMBER)

func _dress_vent(pad: PhysicsBody3D, visual: Node3D, index: int) -> void:
	var root := Node3D.new()
	root.name = "VentCycle"
	visual.add_child(root)
	_begin()
	_ring(Vector3(0.0, 0.15, 0.0), Vector2.ONE * 1.29, 0.11, Color("d7ffef"))
	var warning := _finish(root, "VentWarning", 120.0, false)
	warning.material_override = _luminous
	var steam := StandardMaterial3D.new()
	steam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.vertex_color_use_as_albedo = true
	steam.albedo_color = Color(1.0, 1.0, 1.0, 0.24)
	_begin()
	_cylinder(Vector3.UP * 2.45, 0.67, 0.21, 4.9, Color("ebffff"))
	_cylinder(Vector3.UP * 1.85, 1.00, 0.60, 3.7, AQUA)
	for i in 4:
		_ring(Vector3.UP * (0.6 + float(i) * 0.96), Vector2.ONE * (0.85 - 0.13 * float(i)), 0.17, Color("9efff7"))
	var plume := _finish(root, "SteamColumn", 120.0, false)
	plume.material_override = steam
	_pad_visuals[index].append(root)
	_hot_visuals[index] = root
	_update_vent_visual(pad, root)

func _update_vent_visual(pad: PhysicsBody3D, vent: Node3D) -> void:
	var phase: float = _course.fixture_phase(pad)
	var warning := vent.get_node(^"VentWarning") as Node3D
	var plume := vent.get_node(^"SteamColumn") as Node3D
	warning.visible = phase >= Course.GEYSER_WARNING
	plume.visible = phase >= Course.GEYSER_ERUPTION
	if warning.visible:
		var pulse := 0.91 + 0.09 * cos(phase * 90.0)
		warning.scale = Vector3(pulse, 1.0, pulse)
	if plume.visible:
		var flow := smoothstep(Course.GEYSER_ERUPTION, 0.79, phase) * (1.0 - smoothstep(0.95, 1.0, phase))
		plume.scale.y = lerpf(0.15, 1.1, flow)
		plume.rotation.y = phase * TAU

func _dress_caldera(sector: int, context: Node3D) -> void:
	var post: PhysicsBody3D = _course.pads[_course.checkpoints[sector]]
	var anchor := Node3D.new()
	anchor.name = "VolcanicLandmark%02d" % (sector + 1)
	anchor.position = post.position
	anchor.rotation.y = float(post.get_meta(&"course_yaw"))
	context.add_child(anchor)
	var side := -1.0 if sector % 2 == 0 else 1.0
	var at := Vector3(side * (14.0 + float(sector % 3) * 3.5), -4.0, -19.0)
	var zone := sector / 8
	_begin()
	for i in 6:
		var peak := 12.0 + float((sector * 3 + i * 7) % 24)
		var base := Vector3(-side * (17.0 + float(i % 3) * 4.4), -23.0 + peak * 0.47, -11.0 - float(i) * 6.3)
		var rock := BASALT.lerp(OBSIDIAN, 0.12 * float(i))
		_cylinder(base, 2.6 + float(i % 3), 1.25 + float(i % 2) * 0.48, peak, rock, 6)
		_cylinder(base + Vector3.UP * (peak * 0.5 + 1.2), 1.25 + float(i % 2) * 0.48, 0.16, 2.7, rock, 6)
		var fissure := base + Vector3(side * 1.6, 0.0, 0.6)
		_bar(fissure - Vector3.UP * peak * 0.36, fissure + Vector3.UP * peak * 0.39, 0.13, EMBER)
	match zone:
		0, 3:
			var arch_height := 15.0 + float(sector % 3) * 3.0
			var foot := at + Vector3(0.0, -10.0, 0.0)
			var previous := foot + Vector3.RIGHT * 8.5
			for i in range(1, 9):
				var angle := float(i) * PI / 8.0
				var height := sin(angle) * arch_height + sin(angle * 3.0) * 1.2
				var next := foot + Vector3(cos(angle) * 8.5, height, -float(i) * 0.4)
				_bar(previous, next, 4.15 - float(i % 3) * 0.29, BASALT if i % 3 == 0 else OBSIDIAN)
				_ellipsoid(next, Vector3(3.25, 3.1, 3.5), OBSIDIAN)
				previous = next
			for arch_side: float in [-1.0, 1.0]:
				var pillar := foot + Vector3(arch_side * 8.5, -4.1, -1.6 + 1.6 * arch_side)
				_cylinder(pillar, 3.3, 2.16, 10.2, OBSIDIAN, 6)
		1, 4:
			for i in 3:
				var tower := at + Vector3(float(i - 1) * 6.8, float((i + sector) % 3) * 2.0, -float(i) * 5.5)
				_cylinder(tower, 3.15, 2.4, 15.0, OBSIDIAN)
				_cylinder(tower + Vector3.UP * 8.2, 2.5, 1.4, 3.1, BASALT)
				_ring(tower + Vector3.UP * 9.6, Vector2.ONE * 1.65, 0.44, AMBER)
				_bar(tower + Vector3(0.0, 7.6, 2.4), tower + Vector3(0.0, -21.0, 3.5), 0.80, EMBER)
				_bar(tower + Vector3(0.0, 7.6, 2.82), tower + Vector3(0.0, -21.0, 3.95), 0.32, AMBER)
		2:
			for i in 4:
				var pylon := at + Vector3(side * float(i % 2) * 7.3, 0.0, -float(i) * 7.0)
				_cylinder(pylon, 1.75, 0.85, 12.0 + float(i % 3) * 2.0, BASALT)
				_ring(pylon + Vector3.UP * 6.6, Vector2.ONE * 1.65, 0.36, AQUA)
				_cylinder(pylon + Vector3.UP * 8.5, 0.79, 0.36, 4.4, COPPER)
		5:
			for i in 5:
				var needle := at + Vector3(side * float(i % 3) * 3.2, 3.0, -float(i) * 5.1)
				_cylinder(needle, 2.75, 0.73, 20.0 + float(i % 3) * 3.0, OBSIDIAN)
				for n in 2:
					_ring(needle + Vector3.UP * (3.6 + float(n) * 6.4), Vector2.ONE * 1.65, 0.28, AQUA if i % 2 == 0 else EMBER)
	if sector % 3 != 1:
		var skimmer := Vector3(side * 32.0, 8.4 + float(sector % 4) * 2.6, -38.0)
		_ellipsoid(skimmer, Vector3(5.6, 4.4, 17.5), BASALT)
		_ellipsoid(skimmer + Vector3.UP * 1.1, Vector3(3.7, 3.8, 15.0), OBSIDIAN)
		_box(skimmer + Vector3.DOWN * 1.6, Vector3(13.6, 0.42, 4.5), BASALT)
		for wing in [-1.0, 1.0]:
			_ellipsoid(skimmer + Vector3(wing * 4.65, -1.48, 0.0), Vector3(2.3, 1.65, 6.2), COPPER)
			_ellipsoid(skimmer + Vector3(wing * 4.65, -1.48, 3.0), Vector3(1.42, 1.29, 0.64), AQUA)
	for i in 3:
		var cloud := Vector3(side * (32.0 + float(i) * 7.0), 9.0 + float((i + sector) % 3) * 5.0, -28.0 - float(i) * 17.0)
		_ellipsoid(cloud, Vector3(24.0, 3.7, 10.2), Color("685667"))
		_ellipsoid(cloud + Vector3(5.0, 1.6, -1.0), Vector3(15.6, 5.0, 7.8), Color("867071"))
	_finish(anchor, "CalderaSilhouette", 270.0, false)
	if sector == _course.checkpoints.size() - 1:
		var final_pad: PhysicsBody3D = _course.pads.back()
		var beacon := Transform3D(Basis(Vector3.UP, float(final_pad.get_meta(&"course_yaw"))), final_pad.position)
		_begin()
		for wing in [-1.0, 1.0]:
			var spire := beacon * Vector3(7.8 * wing, 1.0, -4.0)
			_cylinder(spire, 2.75, 1.3, 21.0, OBSIDIAN)
			_ellipsoid(spire + Vector3.UP * 10.8, Vector3(1.9, 2.8, 1.9), AMBER)
		var eye := beacon * Vector3(0.0, 13.1, -4.0)
		for i in 3:
			var ring := Transform3D(beacon.basis * Basis(Vector3.RIGHT, PI * 0.5), eye)
			_part("ring", ring.scaled_local(Vector3.ONE * (5.6 + float(i) * 2.5)), AQUA if i % 2 == 0 else COPPER)
		_ellipsoid(eye, Vector3(1.91, 1.91, 1.91), Color("fff6c9"))
		_finish(context, "ObsidianBeacon", 340.0, false)

func _build_air_effects() -> void:
	var streak := CylinderMesh.new()
	streak.height = 1.0
	streak.bottom_radius = 0.42
	streak.top_radius = 0.08
	streak.radial_segments = 4
	streak.rings = 0
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo = true
	_streaks = _scatter("EmberRush" if _magma else "SkySlipstream", 48, streak, glow)
	_streaks.hide()
	if _magma:
		_embers = _scatter("DriftingEmbers", 52, streak, glow)
		var sea := PlaneMesh.new()
		sea.size = Vector2(3200.0, 3200.0)
		var molten := ShaderMaterial.new()
		molten.shader = LAVA_SHADER
		molten.render_priority = -6
		LAVA_SHADER.get_shader_uniform_list()
		_lava = MeshInstance3D.new()
		_lava.name = "LavaSea"
		_lava.mesh = sea
		_lava.material_override = molten
		_lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lava)
	else:
		var soft := Gradient.new()
		soft.offsets = PackedFloat32Array([0.0, 0.28, 0.59, 1.0])
		soft.colors = PackedColorArray([Color("f6ffff"), Color("edfbff"), Color(0.75, 0.89, 0.95, 0.62), Color(0.72, 0.85, 0.92, 0.0)])
		var texture := GradientTexture2D.new()
		texture.width = 96
		texture.height = 96
		texture.gradient = soft
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2.ONE * 0.5
		texture.fill_to = Vector2(1.0, 0.5)
		var vapor := glow.duplicate() as StandardMaterial3D
		vapor.albedo_texture = texture
		vapor.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		vapor.billboard_keep_scale = true
		var puff := QuadMesh.new()
		puff.size = Vector2.ONE
		_puffs = _scatter("PassingClouds", 36, puff, vapor)
		_puffs.hide()

func _scatter(node_name: String, count: int, primitive: Mesh, material: Material) -> MultiMeshInstance3D:
	var scatter := MultiMesh.new()
	scatter.transform_format = MultiMesh.TRANSFORM_3D
	scatter.use_colors = true
	scatter.mesh = primitive
	scatter.instance_count = count
	scatter.custom_aabb = AABB(Vector3(-55.0, -53.0, -55.0), Vector3(110.0, 106.0, 110.0))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = scatter
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func follow_view(view: Vector3, deck_height: float, intensity: float, delta: float) -> void:
	if _magma:
		var sea_level := Vector3(view.x, deck_height - 22.0, view.z)
		_lava.position = sea_level if delta == 0.0 else _lava.position.lerp(sea_level, 1.0 - exp(-4.0 * delta))
		_embers.position = _lava.position
		_ember_travel += delta * 2.1
		for i in _embers.multimesh.instance_count:
			var angle := float(i) * 2.39996
			var radius := 4.5 + fposmod(float(i) * 13.97, 36.0)
			var height := fposmod(float(i) * 7.73 + _ember_travel * (0.63 + float(i % 7) * 0.12), 35.0)
			var pos := Vector3(cos(angle) * radius + sin(height * 0.23 + angle) * 1.15, height, sin(angle) * radius)
			var width := 0.048 + float(i % 4) * 0.031
			var spark := Basis.IDENTITY.scaled(Vector3(width, 0.21 + float(i % 5) * 0.13, width))
			_embers.multimesh.set_instance_transform(i, Transform3D(spark, pos))
			_embers.multimesh.set_instance_color(i, Color(AMBER if i % 3 == 0 else EMBER, sin(height / 35.0 * PI) * 0.81))
	var rushing := intensity > 0.027
	_streaks.visible = rushing
	if not _magma:
		_puffs.visible = rushing
	if not rushing:
		_rush_travel = 0.0
		return
	var eye := view + Vector3.UP * 1.57
	_streaks.position = eye
	_rush_travel += delta * lerpf(15.0, 58.0 if not _magma else 42.0, intensity)
	for i in _streaks.multimesh.instance_count:
		var angle := float(i) * 2.39996 + 0.09 * sin(_rush_travel * 0.12 + float(i))
		var radius := 1.75 + fposmod(float(i) * 3.373, 8.0)
		var height := fposmod(float(i) * 6.717 + _rush_travel * (0.88 + float(i % 7) * 0.057), 27.0)
		var position := Vector3(cos(angle) * radius, height - 13.0, sin(angle) * radius)
		var width := (0.028 if _magma else 0.012) + float(i % 3) * 0.014
		var length := lerpf(0.32, 2.0 if _magma else 3.7, intensity) * (0.56 + float(i % 5) * 0.2)
		var shape := Basis(Vector3.FORWARD, 0.10 * sin(angle)).scaled_local(Vector3(width, length, width))
		_streaks.multimesh.set_instance_transform(i, Transform3D(shape, position))
		var tint := (AMBER if i % 2 == 0 else EMBER) if _magma else Color("c0ebff")
		_streaks.multimesh.set_instance_color(i, Color(tint, intensity * smoothstep(0.0, 0.32, sin(height * PI / 27.0)) * 0.72))
	if not _magma:
		_puffs.position = eye
		for i in _puffs.multimesh.instance_count:
			var group := i / 3
			var layer := i % 3
			var angle := float(group) * 2.39996 + 0.17 * float(layer)
			var radius := 5.8 + fposmod(float(group) * 2.743, 10.7) + float(layer) * 1.5
			var height := fposmod(float(group) * 7.373 + _rush_travel * (0.91 + float(group % 4) * 0.069), 49.0)
			var position := Vector3(cos(angle) * radius, height - 24.0 + float(layer) * 0.77, sin(angle) * radius)
			var width := 7.2 + float((group * 3 + layer) % 6) * 1.05
			var shape := Basis.IDENTITY.scaled(Vector3(width, width * 0.48, 1.0))
			_puffs.multimesh.set_instance_transform(i, Transform3D(shape, position))
			var alpha := intensity * smoothstep(0.0, 0.48, sin(height * PI / 49.0)) * (0.18 + float(layer) * 0.053)
			_puffs.multimesh.set_instance_color(i, Color(0.87, 0.95, 1.0, alpha))

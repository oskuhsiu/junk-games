extends RefCounted

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const INK := Color("26393f")
const GOLD := Color("f4b84c")
const MINT := Color("5bd9af")
const IVORY := Color("fff0cd")
const SNOW := Color("e2f3f6")
const BLUE := Color("5c9fb2")
const RUST := Color("c5623b")
const TAR := Color("51464b")
const COMPACT := Color("343c42")
const CARGO_COLORS := [Color("ef9957"), Color("64c5bc")]
const CRATE_FOOTPRINTS := [Vector2(1.12, 1.12), Vector2(0.91, 1.56)]
const OUTLINE_MARGIN := Vector2(0.38, 0.38)
const FORM_LENGTHS := [2.3, 3.15]
const LAMP_HEIGHTS := [3.25, 4.65]

var bays: Array[Node3D] = []
var cells: Array[Node3D] = []
var marks: Array[Node3D] = []
var snow: Array[Node3D] = []
var shuttle: Node3D
var lamps: Array[MeshInstance3D] = []
var glows: Array[OmniLight3D] = []
var cargo: Array[Node3D] = []
var pads: Array[Node3D] = []
var forms: Array[Node3D] = []
var fill_surfaces: Array[Node3D] = []
var concrete_stream: MeshInstance3D


func group(parent: Node3D, point := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = point
	return node


func sign_text(parent: Node3D, point: Vector3, value: String, color: Color) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.font_size = 48
	sign.pixel_size = 0.0055
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = color
	sign.outline_size = 7
	parent.add_child(sign)
	sign.position = point


func build_strip(bay: Node3D, leaves: bool) -> void:
	bays.append(bay)
	for step in 8:
		var cell := group(bay, Vector3(0, 0, 5.25 - step * 1.5))
		cells.append(cell)
		if leaves:
			for piece in 6:
				var x := 0.30 * sin(piece * 2.5 + step * 0.9)
				var z := -0.53 + piece * 0.20
				var leaf := Parts.cylinder(cell, Vector3(x, 0.10, z), 0.20, 0.032, [GOLD, RUST, Color("b68443")][(piece + step) % 3], 5)
				leaf.scale.z = 0.53
				leaf.rotation.y = piece * 2.0 + step
		else:
			var patch := Parts.block(cell, Vector3(0, 0.08, 0), Vector3(1.82, 0.07, 1.48), TAR)
			for side: float in [-1, 1]:
				Parts.block(cell, Vector3(side * 0.64, 0.13, 0), Vector3(0.18, 0.028, 1.08), Color("8c7b77"))
			marks.append(patch)


func paint_roller_cell(index: int, missed: bool) -> void:
	var patch := marks[index] as MeshInstance3D
	(patch.material_override as StandardMaterial3D).albedo_color = RUST if missed else COMPACT
	for mark in range(1, cells[index].get_child_count()):
		cells[index].get_child(mark).visible = missed


func build_snow_lane(bay: Node3D, drifts: Vector2) -> void:
	bays.append(bay)
	for side: float in [-1, 1]:
		Parts.block(bay, Vector3(side * 3.8, 0.10, 0), Vector3(1.3, 0.10, 24), BLUE)
		for at in 5:
			Parts.cylinder(bay, Vector3(side * 4.55, 0.48, at * 5 - 10), 0.075, 0.96, IVORY, 8)
			Parts.cylinder(bay, Vector3(side * 4.55, 0.74, at * 5 - 10), 0.083, 0.24, RUST, 8)
	for z: float in [drifts.x, drifts.y]:
		var ridge := group(bay, Vector3(0, 0, z))
		snow.append(ridge)
		for lump in 5:
			var ice := SphereMesh.new()
			ice.radial_segments = 10
			ice.rings = 4
			var drift := Parts.part(ridge, Vector3(lump * 0.59 - 1.18, 0.17, sin(lump * 1.7) * 0.20), ice, Parts.material(SNOW if lump % 2 else Color("c6e5ed")))
			drift.scale = Vector3(1.4, 0.9 + 0.24 * sin(lump), 1.65)
	shuttle = group(bay, Vector3(0, 0, 14))
	Parts.block(shuttle, Vector3(0, 0.69, 0), Vector3(1.78, 0.72, 3.14), MINT)
	Parts.block(shuttle, Vector3(0, 1.33, 0.15), Vector3(1.62, 0.73, 2.20), INK)
	Parts.block(shuttle, Vector3(0, 1.73, 0.15), Vector3(1.77, 0.13, 2.31), IVORY)
	for side: float in [-1, 1]:
		for z: float in [-0.95, 0.93]:
			var tire := Parts.cylinder(shuttle, Vector3(side * 0.84, 0.35, z), 0.35, 0.22, INK, 12)
			tire.rotation.z = PI / 2
		Parts.block(shuttle, Vector3(side * 0.64, 0.78, -1.58), Vector3(0.30, 0.17, 0.06), IVORY)


func evening_environment(daylight: Environment) -> Environment:
	var evening := daylight.duplicate() as Environment
	var sky_color := ProceduralSkyMaterial.new()
	sky_color.sky_top_color = Color("18233f")
	sky_color.sky_horizon_color = Color("bd8181")
	sky_color.ground_horizon_color = sky_color.sky_horizon_color
	sky_color.ground_bottom_color = Color("363c51")
	sky_color.sun_angle_max = 0
	evening.sky = Sky.new()
	evening.sky.sky_material = sky_color
	evening.ambient_light_color = Color("8ea5c8")
	evening.ambient_light_energy = 0.30
	evening.fog_light_color = Color("947d90")
	evening.tonemap_exposure = 0.54
	return evening


func build_lamp(bay: Node3D, index: int) -> void:
	bays.append(bay)
	var height: float = LAMP_HEIGHTS[index]
	var pole := group(bay, Vector3(2.1, 0, 0.50))
	Parts.cylinder(pole, Vector3(0, 0.15, 0), 0.36, 0.30, INK, 12)
	Parts.cylinder(pole, Vector3(0, height * 0.5, 0), 0.11, height, BLUE, 12)
	Parts.block(pole, Vector3(-0.32, height, 0), Vector3(0.84, 0.15, 0.18), INK)
	var lens := Parts.cylinder(pole, Vector3(-0.69, height - 0.09, 0), 0.36, 0.17, Color("5a625b"), 12)
	add_faulty_lamp(lens, pole)
	sign_text(pole, Vector3(0.4, height + 0.65, 0), "%.1f m" % height, GOLD)


func add_faulty_lamp(lens: MeshInstance3D, light_parent: Node3D) -> void:
	var material := lens.material_override as StandardMaterial3D
	material.albedo_color = Color("5a625b")
	material.emission_enabled = false
	lamps.append(lens)
	var glow := OmniLight3D.new()
	light_parent.add_child(glow)
	glow.global_position = lens.global_position - Vector3.UP * 0.09
	glow.light_color = GOLD
	glow.light_energy = 1.4
	glow.omni_range = 8.0
	glow.hide()
	glows.append(glow)


func light_lamp(index: int) -> void:
	var material := lamps[index].material_override as StandardMaterial3D
	material.albedo_color = IVORY
	material.emission_enabled = true
	material.emission = GOLD
	material.emission_energy_multiplier = 2.2
	glows[index].show()


func build_cargo(bay: Node3D, pivot_z: float, reach: float) -> void:
	bays.append(bay)
	for index in 2:
		var pickup_angle := [-0.96, 0.92][index] as float
		var drop_angle := [-2.20, 2.16][index] as float
		var pivot := Vector3(0, 0, pivot_z)
		var crate := group(bay, pivot + Vector3.FORWARD.rotated(Vector3.UP, pickup_angle) * reach)
		cargo.append(crate)
		var tint: Color = CARGO_COLORS[index]
		var footprint: Vector2 = CRATE_FOOTPRINTS[index]
		Parts.block(crate, Vector3(0, 0.46, 0), Vector3(footprint.x, 0.86, footprint.y), tint)
		for side: float in [-1, 1]:
			Parts.block(crate, Vector3(side * footprint.x * 0.31, 0.91, 0), Vector3(0.09, 0.045, footprint.y), INK)
		Parts.block(crate, Vector3(0, 0.95, 0), Vector3(0.25, 0.14, 0.20), IVORY)
		var pad := group(bay, pivot + Vector3.FORWARD.rotated(Vector3.UP, drop_angle) * reach)
		pads.append(pad)
		var span := footprint + OUTLINE_MARGIN
		for side: float in [-1, 1]:
			Parts.block(pad, Vector3(side * span.x * 0.5, 0.10, 0), Vector3(0.10, 0.08, span.y), tint)
			Parts.block(pad, Vector3(0, 0.10, side * span.y * 0.5), Vector3(span.x, 0.08, 0.10), tint)
		sign_text(pad, Vector3(0, 0.63, 1.0), "SQUARE" if index == 0 else "LONG", tint)


func over_cargo_pad(index: int, tip: Vector3) -> bool:
	var offset := pads[index].to_local(tip)
	var half_size: Vector2 = (CRATE_FOOTPRINTS[index] + OUTLINE_MARGIN) * 0.5
	return absf(offset.x) <= half_size.x and absf(offset.z) <= half_size.y


func build_form(bay: Node3D, index: int, limits: Vector2) -> void:
	bays.append(bay)
	var form := group(bay, Vector3(0, 0, 2.60))
	forms.append(form)
	var length: float = FORM_LENGTHS[index]
	for side: float in [-1, 1]:
		Parts.block(form, Vector3(0, 0.33, side * 0.79), Vector3(length, 0.60, 0.13), RUST)
		Parts.block(form, Vector3(side * length * 0.5, 0.33, 0), Vector3(0.13, 0.60, 1.64), RUST)
	var surface := Parts.block(form, Vector3(0, 0.07, 0), Vector3(length - 0.16, 0.06, 1.42), Color("a2a8a5"))
	fill_surfaces.append(surface)
	for tick in 5:
		Parts.block(form, Vector3(length * 0.5, tick * 0.115 + 0.12, 0.85), Vector3(0.22, 0.035, 0.10), IVORY)
	sign_text(form, Vector3(0, 1.23, 0.95), "%d–%d%%" % [roundi(limits.x * 100.0), roundi(limits.y * 100.0)], GOLD)
	if index == 0:
		concrete_stream = Parts.cylinder(bay, Vector3.ZERO, 0.11, 1.0, Color("a9b5ac"), 8)
		concrete_stream.hide()

extends Node3D

const INK := Color("#17343d")
const IVORY := Color("#fff1cd")
const TEAL := Color("#168d95")
const MINT := Color("#8dead2")
const RED := Color("#d53428")
const GOLD := Color("#ffc04b")
const CORAL := Color("#ef7256")
const TARGET_OFFSET := Vector3(0, 1.35, -7.0)
const FIRE_AIM_TOLERANCE := 1.25
const FLAME_HEIGHTS := [1.6, 2.1, 1.4]

var _flames: Array[Node3D] = []
var _fire_remaining: Array[float] = []
var _fire_positions: Array[Vector3] = []
var _patient: Node3D
var _handoff: Node3D
var _water: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _primitives: Dictionary = {}
var _elapsed := 0.0


func setup_fire_sites(poses: Array[Transform3D]) -> void:
	for index in poses.size():
		var station := _node(self, Vector3.ZERO)
		station.global_transform = poses[index]
		_build_fire(station, index)
	_build_stream()


func setup_medical_sites(pickup: Transform3D, hospital: Transform3D, hospital_name: String) -> void:
	var pickup_site := _node(self, Vector3.ZERO)
	pickup_site.global_transform = pickup
	_build_pickup(pickup_site)
	var hospital_site := _node(self, Vector3.ZERO)
	hospital_site.global_transform = hospital
	_build_clinic(hospital_site, hospital_name)


func set_fire(index: int, remaining: float) -> void:
	_fire_remaining[index] = clampf(remaining, 0.0, 1.0)
	_flames[index].visible = remaining > 0.0


func stop_stream() -> void:
	for droplet in _water:
		droplet.hide()


func spray_from(car: ArcadeCar, fire_index: int, assist_angle: float, max_distance: float) -> bool:
	var forward := -car.global_basis.z
	var origin := car.global_position + forward * 2.35 + Vector3.UP * 1.15
	var target := _fire_positions[fire_index] - origin
	var flat_forward := Vector2(forward.x, forward.z).normalized()
	var flat_target := Vector2(target.x, target.z)
	if not flat_target.is_zero_approx() and absf(flat_forward.angle_to(flat_target)) <= assist_angle:
		flat_forward = flat_target.normalized()
	var aim := Vector3(flat_forward.x, target.y / maxf(flat_target.length(), 0.1), flat_forward.y).normalized()
	var across := aim.cross(Vector3.UP)
	var droplet_basis := Basis.looking_at(aim, Vector3.UP)
	var hit_distance := target.dot(aim)
	var spray_distance := clampf(hit_distance, 0.5, max_distance) if hit_distance > 0.0 and target.slide(aim).length() < FIRE_AIM_TOLERANCE else max_distance
	for index in _water.size():
		var droplet := _water[index]
		var offset := (float(index) + fposmod(_elapsed * 18.0, 1.0)) / _water.size() * spray_distance
		var drift := sin(index * 2.4 + _elapsed * 18.0) * offset * 0.021
		droplet.show()
		droplet.global_transform = Transform3D(droplet_basis.scaled_local(Vector3(0.17 + offset * 0.018, 0.16, spray_distance * 0.13)), origin + aim * offset + across * drift)
	return hit_distance <= max_distance and flat_forward.dot(flat_target) > 0.0 \
		and absf(flat_forward.cross(flat_target)) <= FIRE_AIM_TOLERANCE


func _process(delta: float) -> void:
	_elapsed += delta
	for fire_index in _flames.size():
		var flame := _flames[fire_index]
		if not flame.visible:
			continue
		var remaining := _fire_remaining[fire_index]
		for index in flame.get_child_count():
			var tongue := flame.get_child(index) as MeshInstance3D
			var pulse := sin(_elapsed * (7.0 + index * 0.31) + index * 2.2)
			var strength := 0.33 + remaining * 0.67
			if index < 6:
				var height: float = FLAME_HEIGHTS[index % 3]
				tongue.scale.y = height * (1.0 + pulse * 0.22) * strength
				tongue.position.y = 0.45 + tongue.scale.y * 0.30
				tongue.rotation.z = sin(_elapsed * 8.0 + index) * 0.21
			else:
				var rise := fposmod(_elapsed * 0.67 + index * 0.63, 1.0)
				tongue.position.y = 1.75 + rise * 1.72
				tongue.position.x = (index - 7) * 0.55 + sin(rise * 3.5 + index) * rise * 0.68
				tongue.scale = Vector3.ONE * (0.44 + rise * 0.50) * strength


func _build_fire(station: Node3D, index: int) -> void:
	_fire_positions.append(station.to_global(TARGET_OFFSET))
	var base := _node(station, Vector3(0, 0, TARGET_OFFSET.z))
	var wood := Color("#91654f")
	var crate := Color("#ac7d5c")
	_part(base, "box", Vector3(0, 0.20, 0), Vector3(2.02, 0.37, 1.44), INK)
	if index == 0:
		for x: float in [-0.50, 0.50]:
			_part(base, "box", Vector3(x, 0.64, 0), Vector3(0.91, 0.75, 1.18), crate)
			for rail_x: float in [-0.34, 0.34]:
				_part(base, "box", Vector3(x + rail_x, 0.64, 0.60), Vector3(0.13, 0.77, 0.10), wood)
			var brace := _part(base, "box", Vector3(x, 0.66, 0.65), Vector3(0.12, 1.03, 0.08), wood)
			brace.rotation.z = 0.76
	else:
		_part(base, "box", Vector3(0, 0.56, 0), Vector3(1.86, 0.41, 1.28), TEAL)
		for x: float in [-0.83, 0.83]:
			for z: float in [-0.54, 0.54]:
				var wheel := _part(base, "cylinder", Vector3(x, 0.24, z), Vector3(0.43, 0.2, 0.43), INK)
				wheel.rotate_object_local(Vector3.BACK, PI * 0.5)
			_part(base, "cylinder", Vector3(x * 0.56, 0.92, 0), Vector3(0.63, 0.56, 0.63), wood)
		_part(base, "box", Vector3(0, 0.57, -0.79), Vector3(0.16, 0.16, 0.95), INK)
	for side: float in [-1.0, 1.0]:
		_part(base, "box", Vector3(side * 2.25, 0.04, 0.0), Vector3(0.30, 0.03, 3.35), RED)
		for index_mark in 3:
			var hazard_stripe := _part(base, "box", Vector3(side * 2.25, 0.063, index_mark * 0.90 - 0.92), Vector3(0.37, 0.025, 0.26), GOLD)
			hazard_stripe.rotation.y = 0.61
	var fire := _node(base, Vector3(0, 0.40, 0))
	for i in 6:
		var x := (i % 3 - 1) * 0.42
		var z := -0.26 if i < 3 else 0.26
		var color: Color = [RED, Color("#ff7626"), GOLD][i % 3]
		var height: float = FLAME_HEIGHTS[i % 3]
		_part(fire, "flame", Vector3(x, 0.87, z), Vector3(0.63, height, 0.64), color, true)
	for i in 3:
		_part(fire, "sphere", Vector3(i * 0.48 - 0.48, 2.15, -0.2), Vector3.ONE * (0.43 + i * 0.11), Color("#627576"))
	_flames.append(fire)
	_fire_remaining.append(1.0)


func _build_stream() -> void:
	for index in 10:
		var color := Color("#bffaff") if index % 3 == 0 else Color("#37cfff")
		_water.append(_part(self, "sphere", Vector3.ZERO, Vector3.ONE, color, true))
	stop_stream()


func _build_pickup(station: Node3D) -> void:
	var tent := _node(station, Vector3(-5.05, 0, -1.55))
	for x: float in [-1.22, 1.22]:
		for z: float in [-1.66, 1.66]:
			_part(tent, "box", Vector3(x, 1.06, z), Vector3(0.10, 2.12, 0.10), INK)
	for side: float in [-1.0, 1.0]:
		var roof := _part(tent, "box", Vector3(side * 0.67, 2.18, 0), Vector3(1.5, 0.14, 3.63), TEAL)
		roof.rotation.z = side * -0.30
	_part(tent, "box", Vector3(0, 1.98, 1.72), Vector3(2.59, 0.34, 0.13), TEAL)
	_label(tent, "MEDICAL", Vector3(0, 1.99, 1.81), 0.007)
	_patient = _node(tent, Vector3(0.2, 0, 0.54))
	_build_stretcher(_patient)


func _build_stretcher(patient: Node3D) -> void:
	_part(patient, "box", Vector3(0, 0.65, 0), Vector3(0.85, 0.16, 2.04), INK)
	_part(patient, "box", Vector3(0, 0.76, 0), Vector3(0.76, 0.12, 1.84), IVORY)
	for x: float in [-0.36, 0.36]:
		for z: float in [-0.76, 0.76]:
			_part(patient, "box", Vector3(x, 0.36, z), Vector3(0.09, 0.62, 0.09), INK)
			_part(patient, "sphere", Vector3(x, 0.10, z), Vector3(0.19, 0.19, 0.19), INK)
	_part(patient, "sphere", Vector3(0, 0.93, 0.55), Vector3(0.36, 0.29, 0.39), Color("#b78060"))
	_part(patient, "sphere", Vector3(0, 0.88, -0.17), Vector3(0.59, 0.30, 1.29), MINT)


func _build_clinic(station: Node3D, caption: String) -> void:
	var clinic := _node(station, Vector3(13.0, 0, -7.25))
	clinic.rotation.y = -0.53
	_part(clinic, "box", Vector3(0, 1.74, 0), Vector3(5.4, 3.48, 4.3), IVORY)
	_part(clinic, "box", Vector3(0, 3.52, 0), Vector3(5.7, 0.36, 4.66), TEAL)
	_part(clinic, "box", Vector3(0, 0.27, 0), Vector3(5.47, 0.54, 4.36), TEAL)
	for side: float in [-1, 1]:
		_part(clinic, "box", Vector3(side * 1.71, 1.56, 2.18), Vector3(1.24, 1.10, 0.09), INK)
		_part(clinic, "box", Vector3(side * 1.71, 1.56, 2.24), Vector3(1.04, 0.9, 0.07), Color("#84c5bb"))
	_part(clinic, "box", Vector3(0, 1.04, 2.22), Vector3(1.48, 2.08, 0.13), TEAL)
	_part(clinic, "box", Vector3(0, 2.36, 2.46), Vector3(5.16, 0.20, 0.78), TEAL)
	_part(clinic, "box", Vector3(0, 2.99, 2.18), Vector3(4.0, 0.69, 0.11), INK)
	_label(clinic, caption, Vector3(0, 2.99, 2.26), 0.010)
	_cross(clinic, Vector3(0, 4.12, 0.85))
	var side_sign := _node(clinic, Vector3(-2.75, 2.68, 0.55))
	side_sign.rotation.y = -PI * 0.5
	_cross(side_sign, Vector3.ZERO)
	_handoff = _node(clinic, Vector3(0.7, 0, 3.35))
	_handoff.hide()


func _cross(parent: Node3D, point: Vector3) -> void:
	_part(parent, "box", point, Vector3(1.22, 1.22, 0.16), TEAL)
	_part(parent, "box", point + Vector3(0, 0, 0.09), Vector3(0.29, 0.92, 0.06), IVORY)
	_part(parent, "box", point + Vector3(0, 0, 0.13), Vector3(0.92, 0.29, 0.06), IVORY)


func _node(parent: Node3D, point: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = point
	return node


func _material(color: Color, lit: bool) -> StandardMaterial3D:
	var key := color.to_html() + str(lit)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.86
		material.emission_enabled = lit
		material.emission = color
		material.emission_energy_multiplier = 0.55
		_materials[key] = material
	return _materials[key]


func _part(parent: Node3D, kind: String, point: Vector3, size: Vector3, color: Color, lit := false) -> MeshInstance3D:
	if not _primitives.has(kind):
		match kind:
			"box":
				_primitives[kind] = BoxMesh.new()
			"sphere":
				var sphere := SphereMesh.new()
				sphere.radial_segments = 12
				sphere.rings = 6
				_primitives[kind] = sphere
			"flame":
				_primitives[kind] = _flame_mesh()
			_:
				var cylinder := CylinderMesh.new()
				cylinder.radial_segments = 10
				cylinder.rings = 0
				cylinder.height = 1.0
				_primitives[kind] = cylinder
	var part := MeshInstance3D.new()
	part.mesh = _primitives[kind]
	part.material_override = _material(color, lit)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = point
	part.scale = size
	return part


func _flame_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := PackedVector3Array([
		Vector3(0.0, -0.50, 0.26),
		Vector3(-0.07, -0.24, 0.48),
		Vector3(0.09, 0.03, 0.31),
		Vector3(0.19, 0.27, 0.17),
		Vector3(0.05, 0.54, 0.015)
	])
	var rings: Array[PackedVector3Array] = []
	for row in profile:
		var ring := PackedVector3Array()
		for point in 8:
			var angle := TAU * point / 8.0
			ring.append(Vector3(row.x + sin(angle) * row.z, row.y, cos(angle) * row.z))
		rings.append(ring)
	for index in rings.size() - 1:
		for point in 8:
			var next := (point + 1) % 8
			for vertex in [rings[index][point], rings[index + 1][point], rings[index][next], rings[index][next], rings[index + 1][point], rings[index + 1][next]]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


func _label(parent: Node3D, value: String, point: Vector3, scale_value: float) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.font_size = 54
	sign.pixel_size = scale_value
	sign.modulate = IVORY
	sign.outline_size = 3
	parent.add_child(sign)
	sign.position = point
	return sign

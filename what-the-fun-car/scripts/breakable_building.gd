extends StaticBody3D

const COLLAPSE := {
	"home": 65000.0, "shop": 76000.0, "barn": 54000.0, "cannery": 100000.0,
	"market_hall": 105000.0, "hangar": 88000.0, "water_tower": 86000.0,
	"grain_silo": 95000.0, "lodge": 62000.0, "lookout": 50000.0,
	"scale_house": 70000.0, "headframe": 110000.0, "ore_hoppers": 90000.0
}
const OPEN_FRAMES := ["water_tower", "grain_silo", "lookout", "headframe", "ore_hoppers"]
const CRACKS := [
	[Vector2(-0.16, -0.06), Vector2(-0.53, 0.18), Vector2(-0.69, 0.11), Vector2(-1.16, 0.51)],
	[Vector2(-0.05, -0.06), Vector2(0.18, -0.31), Vector2(0.30, -0.29), Vector2(0.53, -0.79)],
	[Vector2(0.07, 0.06), Vector2(0.35, 0.24), Vector2(0.47, 0.19), Vector2(0.91, 0.58)],
	[Vector2(0.35, 0.24), Vector2(0.38, 0.49), Vector2(0.61, 0.71)]
]

class BatchSpan extends RefCounted:
	var batch: MeshInstance3D
	var arrays: Array
	var first_vertex: int
	var end_vertex: int
	var first_index: int
	var end_index: int

	func show_intact(visible: bool) -> void:
		var positions: PackedVector3Array
		if visible:
			positions = arrays[Mesh.ARRAY_VERTEX].slice(first_vertex, end_vertex)
		else:
			positions.resize(end_vertex - first_vertex)
		var mesh := batch.mesh as ArrayMesh
		mesh.surface_update_vertex_region(0, first_vertex * 12, positions.to_byte_array())

static var _unit_box := BoxMesh.new()

var kind: String
var size: Vector3
var paint: Color
var damage_stage := 0
var spans: Dictionary[Vector3i, BatchSpan] = {}
var damage_art: Node3D
var _ruin_hulls: Array[CollisionShape3D] = []
var _displayed_stage := 0
var _wreck_builder: SurfaceTool


func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> void:
	var ratio := strength / float(COLLAPSE[kind])
	var stage := 3 if ratio >= 1.0 else (2 if ratio >= 0.56 else int(ratio >= 0.08))
	if stage <= damage_stage:
		return
	damage_stage = stage
	_show_damage.call_deferred(stage, to_local(point), global_basis.inverse() * -direction)


func _show_damage(stage: int, contact: Vector3, normal: Vector3) -> void:
	if damage_stage != stage:
		return
	_clear_damage()
	damage_art = Node3D.new()
	damage_art.name = ["Intact", "Cracked", "PartialCollapse", "Ruins"][stage]
	add_child(damage_art)
	var outward := Vector3(signf(normal.x), 0, 0) if absf(normal.x) > absf(normal.z) else Vector3(0, 0, signf(normal.z))
	if stage == 2 and kind in OPEN_FRAMES:
		if absf(contact.x) / size.x > absf(contact.z) / size.z:
			outward = Vector3.RIGHT * signf(contact.x)
		else:
			outward = Vector3.BACK * signf(contact.z)
	if outward == Vector3.ZERO:
		outward = Vector3.BACK
	var frame := Basis(Vector3.UP.cross(outward), Vector3.UP, outward)
	var width := absf(size.dot(frame.x))
	var depth := absf(size.dot(outward))
	var cut := clampf(contact.dot(outward) - depth * 0.30, -depth * 0.29, depth * 0.22)
	if stage == 1:
		_add_cracks(contact, normal.normalized())
	else:
		for span: BatchSpan in spans.values():
			if _displayed_stage < 2:
				span.show_intact(false)
			if stage == 2:
				_add_cut_mesh(span, Plane(outward, cut))
		for child in get_children():
			if child is Label3D:
				child.visible = stage == 2 and outward.dot(child.position) < cut - 0.6
			elif child is CollisionShape3D:
				if stage == 2:
					_cut_hull(child, Plane(outward, cut))
				else:
					child.disabled = true
		_wreck_builder = SurfaceTool.new()
		_wreck_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		if stage == 2:
			_broken_bay(frame, width, depth, cut)
		else:
			_collapsed_sides(frame, width, depth, contact.dot(frame.x))
		var wreck := MeshInstance3D.new()
		wreck.name = "FallenStructure"
		wreck.mesh = _wreck_builder.commit()
		wreck.material_override = spans.values()[0].batch.material_override
		damage_art.add_child(wreck)
		_wreck_builder = null
	_displayed_stage = stage
	get_parent().spawn_crash_debris(to_global(contact), global_basis * -outward, paint, [0.0, 0.16, 0.38, 0.53][stage])


func _clear_damage() -> void:
	if damage_art != null:
		damage_art.free()
		damage_art = null
	for hull in _ruin_hulls:
		hull.free()
	_ruin_hulls.clear()


func reset() -> void:
	if damage_stage == 0:
		return
	damage_stage = 0
	_clear_damage()
	if _displayed_stage >= 2:
		for span: BatchSpan in spans.values():
			span.show_intact(true)
		for child in get_children():
			if child is Label3D:
				child.show()
			elif child is CollisionShape3D:
				child.set_deferred("disabled", false)
	_displayed_stage = 0


func _add_cracks(contact: Vector3, normal: Vector3) -> void:
	var tangent := Vector3.UP.cross(normal).normalized()
	if tangent.length_squared() < 0.1:
		tangent = Vector3.RIGHT
	var frame := Basis(tangent, normal.cross(tangent).normalized(), normal)
	var marks: Array[PackedVector2Array] = [PackedVector2Array([
		Vector2(-0.36, 0.03), Vector2(-0.18, -0.17), Vector2(0.21, -0.11),
		Vector2(0.33, 0.04), Vector2(0.08, 0.15), Vector2(-0.17, 0.10)
	])]
	for branch: Array in CRACKS:
		for i in range(1, branch.size()):
			var a: Vector2 = branch[i - 1]
			var b: Vector2 = branch[i]
			var edge := (b - a).orthogonal().normalized() * (0.066 / i)
			marks.append(PackedVector2Array([a - edge, b - edge * 0.39, b + edge * 0.39, a + edge]))
	var art := SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mark_from_local := Transform3D(frame, contact).affine_inverse()
	var drawn := false
	for span: BatchSpan in spans.values():
		var to_mark := mark_from_local * global_transform.affine_inverse() * span.batch.global_transform
		var points: PackedVector3Array = span.arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = span.arrays[Mesh.ARRAY_INDEX]
		for i in range(span.first_index, span.end_index, 3):
			var a := to_mark * points[indices[i]]
			var b := to_mark * points[indices[i + 1]]
			var c := to_mark * points[indices[i + 2]]
			var facet := (c - a).cross(b - a).normalized()
			if facet.z < 0.45 or minf(a.z, minf(b.z, c.z)) > 0.69 or maxf(a.z, maxf(b.z, c.z)) < -0.58:
				continue
			var face := PackedVector2Array([Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y)])
			if not Rect2(face[0], Vector2.ZERO).expand(face[1]).expand(face[2]).grow(0.01).intersects(Rect2(-1.2, -0.9, 2.3, 1.8)):
				continue
			for j in marks.size():
				for patch: PackedVector2Array in Geometry2D.intersect_polygons(face, marks[j]):
					for k in range(1, patch.size() - 1):
						for vertex: Vector2 in [patch[0], patch[k], patch[k + 1]]:
							var z := a.z - (facet.x * (vertex.x - a.x) + facet.y * (vertex.y - a.y)) / facet.z
							art.set_color(Color("bc9570") if j == 0 else Color("473a34"))
							art.set_normal(frame * facet)
							art.add_vertex(contact + frame * Vector3(vertex.x, vertex.y, z + 0.014 + 0.002 * mini(j, 1)))
							drawn = true
	if drawn:
		var scar := MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		scar.mesh = art.commit()
		scar.material_override = material
		damage_art.add_child(scar)


func _add_cut_mesh(span: BatchSpan, plane: Plane) -> void:
	var art := SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	var local := global_transform.affine_inverse() * span.batch.global_transform
	var positions: PackedVector3Array = span.arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = span.arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = span.arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = span.arrays[Mesh.ARRAY_INDEX]
	var drawn := false
	for i in range(span.first_index, span.end_index, 3):
		var face := PackedVector3Array([local * positions[indices[i]], local * positions[indices[i + 1]], local * positions[indices[i + 2]]])
		if plane.is_point_over(face[0]) or plane.is_point_over(face[1]) or plane.is_point_over(face[2]):
			face = Geometry3D.clip_polygon(face, plane)
		for k in range(1, face.size() - 1):
			for vertex: Vector3 in [face[0], face[k], face[k + 1]]:
				art.set_normal(local.basis * normals[indices[i]])
				art.set_color(colors[indices[i]])
				art.add_vertex(vertex)
				drawn = true
	if drawn:
		var remaining := MeshInstance3D.new()
		remaining.mesh = art.commit()
		remaining.material_override = span.batch.material_override
		remaining.visibility_range_end = span.batch.visibility_range_end
		damage_art.add_child(remaining)


func _cut_hull(hull: CollisionShape3D, plane: Plane) -> void:
	var vertices := PackedVector3Array()
	if hull.shape is BoxShape3D:
		var half: Vector3 = hull.shape.size * 0.5
		for x: float in [-half.x, half.x]:
			for y: float in [-half.y, half.y]:
				for z: float in [-half.z, half.z]:
					vertices.append(Vector3(x, y, z))
	elif hull.shape is CylinderShape3D:
		for i in 12:
			var angle := i * TAU / 12.0
			for end: float in [-0.5, 0.5]:
				vertices.append(Vector3(cos(angle) * hull.shape.radius, end * hull.shape.height, sin(angle) * hull.shape.radius))
	else:
		vertices = (hull.shape as ConvexPolygonShape3D).points
	var kept := PackedVector3Array()
	var lost := PackedVector3Array()
	for p in vertices:
		var local := hull.transform * p
		if plane.is_point_over(local):
			lost.append(local)
		else:
			kept.append(local)
	hull.disabled = not lost.is_empty()
	if kept.is_empty() or lost.is_empty():
		return
	var corners := kept.duplicate()
	for a in kept:
		for b in lost:
			var t := plane.distance_to(a) / (plane.distance_to(a) - plane.distance_to(b))
			corners.append(a.lerp(b, t))
	var cut := ConvexPolygonShape3D.new()
	cut.points = corners
	var remnant := CollisionShape3D.new()
	remnant.shape = cut
	add_child(remnant)
	_ruin_hulls.append(remnant)


func _broken_bay(frame: Basis, width: float, depth: float, cut: float) -> void:
	if kind not in OPEN_FRAMES:
		var timber := Color("927154")
		_piece(frame, Vector3(0, size.y * 0.49, cut - 0.06), Vector3(width - 0.12, size.y * 0.98, 0.12), paint.darkened(0.36))
		for side: float in [-1.0, 1.0]:
			_piece(frame, Vector3(side * width * 0.43, size.y * 0.48, cut + 0.10), Vector3(0.22, size.y * 0.96, 0.27), timber)
		_piece(frame, Vector3(0, size.y * 0.90, cut + 0.11), Vector3(width * 0.91, 0.23, 0.27), timber)
		var yaw := Basis(Vector3.BACK, -0.22)
		_piece(frame, Vector3(-width * 0.20, size.y * 0.67, cut + 0.19), Vector3(width * 0.49, 0.17, 0.24), timber.lightened(0.15), yaw)
	var roof_size := Vector3(width * 0.30, 0.28, depth * 0.37)
	_piece(frame, Vector3(width * 0.29, 0.56, cut + depth * 0.15), roof_size, _roof_color(), Basis(Vector3.RIGHT, -0.22), true)
	_piece(frame, Vector3(width * 0.38, 0.70, cut + depth * 0.20), Vector3(width * 0.15, 1.4, 0.48), paint, Basis(Vector3.BACK, -0.12), true)


func _collapsed_sides(frame: Basis, width: float, depth: float, strike: float) -> void:
	var gap := clampf(width * 0.25, 2.15, 4.5)
	var center := clampf(strike, -width * 0.5 + gap, width * 0.5 - gap)
	for side: float in [-1.0, 1.0]:
		var edge := side * width * 0.5
		var inner := center + side * gap
		var span := absf(edge - inner)
		if span < 0.65:
			continue
		var x := (edge + inner) * 0.5
		var rise := clampf(size.y * 0.25, 1.1, 2.9)
		var length := minf(depth * 0.65, 9.0)
		if kind in OPEN_FRAMES:
			_fallen_frame(frame, x, side, span, length)
			continue
		_piece(frame, Vector3(x, rise * 0.46, side * depth * 0.21), Vector3(span * 0.78, rise, length * 0.68), paint, Basis(Vector3.RIGHT, side * 0.11), true)
		_piece(frame, Vector3(x, rise * 0.19, -side * depth * 0.19), Vector3(span * 0.87, rise * 0.4, length * 0.67), paint.lightened(0.17), Basis(Vector3.RIGHT, -side * 0.09), true)
		var tilt := Basis(Vector3.RIGHT, -side * 0.24) * Basis(Vector3.BACK, side * 0.13)
		var roof_pos := Vector3(x, rise * 0.65, side * depth * 0.07)
		_piece(frame, roof_pos, Vector3(span * 0.94, 0.25, length), _roof_color(), tilt, true)
		for rib: float in [-0.34, 0.32]:
			_piece(frame, roof_pos + tilt * Vector3(rib * span, 0.15, 0), Vector3(0.10, 0.10, length * 0.98), _roof_color().lightened(0.19), tilt)
		_piece(frame, Vector3(x, 0.23, -side * depth * 0.34), Vector3(span * 0.62, 0.28, 1.15), Color("846548"), Basis(Vector3.UP, side * 0.18), true)


func _fallen_frame(frame: Basis, x: float, side: float, span: float, length: float) -> void:
	var girder := Color("79604a") if kind == "lookout" else Color("48555b")
	var deck := Color("ae865b") if kind == "lookout" else paint
	_piece(frame, Vector3(x + side * span * 0.21, 0.32, -length * 0.11), Vector3(0.34, 0.42, length * 1.32), girder, Basis(Vector3.RIGHT, side * 0.08), true)
	var skew := atan2(span * 0.54, length)
	_piece(frame, Vector3(x, 0.39, length * 0.05), Vector3(0.34, 0.40, length), girder.lightened(0.12), Basis(Vector3.UP, side * skew) * Basis(Vector3.RIGHT, -0.13), true)
	if kind in ["grain_silo", "water_tower", "ore_hoppers"]:
		var panel_width := span * 0.23
		for i in 4:
			var bend := i - 1.5
			var panel := Vector3(x + bend * panel_width, 0.68 + (1.5 - absf(bend)) * panel_width * 0.36, side * length * 0.09)
			var fold := Basis(Vector3.RIGHT, side * 0.12) * Basis(Vector3.BACK, -bend * 0.44)
			_piece(frame, panel, Vector3(panel_width * 1.09, 0.15, length * 0.79), paint, fold, true)
			for band: float in [-0.25, 0.23]:
				_piece(frame, panel + fold * Vector3(0, 0.093, band * length), Vector3(panel_width * 1.13, 0.10, 0.14), girder, fold)
	else:
		var deck_pos := Vector3(x, 0.77, length * side * 0.14)
		var slope := Basis(Vector3.RIGHT, -side * 0.16) * Basis(Vector3.BACK, side * 0.12)
		_piece(frame, deck_pos, Vector3(span * 0.87, 0.31, length * 0.67), deck, slope, true)
		for end: float in [-1.0, 1.0]:
			var post := Vector3(side * span * 0.38, 0.62, end * length * 0.27)
			_piece(frame, deck_pos + slope * post, Vector3(0.15, 1.0, 0.16), girder, slope)
		var rail := Vector3(side * span * 0.38, 1.07, 0)
		_piece(frame, deck_pos + slope * rail, Vector3(0.17, 0.15, length * 0.62), girder, slope, true)


func _roof_color() -> Color:
	return Color("535e62") if kind in ["hangar", "scale_house", "headframe", "ore_hoppers", "water_tower"] else Color("794a40")


func _piece(frame: Basis, center: Vector3, dimensions: Vector3, tint: Color, orientation := Basis.IDENTITY, solid := false) -> void:
	var pose := Transform3D(frame * orientation, frame * center)
	get_parent()._prop_geometry(_wreck_builder, _unit_box, pose.scaled_local(dimensions), tint)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = dimensions
		var hull := CollisionShape3D.new()
		hull.shape = shape
		hull.transform = pose
		add_child(hull)
		_ruin_hulls.append(hull)

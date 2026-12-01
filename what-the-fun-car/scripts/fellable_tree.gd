class_name FellableTree
extends StaticBody3D

enum Stage { UPRIGHT, FALLING, FALLEN }

class Stand:
	var track: Node3D
	var cell_size: float
	var cells := {}
	var orchard_meshes: Dictionary[Color, CylinderMesh] = {}

	func _init(destination: Node3D, spacing: float) -> void:
		track = destination
		cell_size = spacing

	func orchard_part(tree: FellableTree, kind: int, tint: Color, center: Vector3, size: Vector3, draw_range: float) -> void:
		if not orchard_meshes.has(tint):
			var mesh := CylinderMesh.new()
			mesh.radial_segments = 8
			mesh.rings = 0
			mesh.top_radius = 0.37 if kind == 2 else 0.5
			mesh.bottom_radius = 0.5
			mesh.height = 1.0
			var paint := StandardMaterial3D.new()
			paint.albedo_color = tint
			paint.roughness = 0.94
			mesh.material = paint
			orchard_meshes[tint] = mesh
		add_art(tree, orchard_meshes[tint], Transform3D(Basis.from_scale(size), center - tree.position), draw_range)

	func add_art(tree: FellableTree, mesh: Mesh, local_pose: Transform3D, draw_range := 0.0) -> void:
		var cell_index := Vector2i(floori(tree.position.x / cell_size), floori(tree.position.z / cell_size))
		var key := [cell_index, mesh]
		if not cells.has(key):
			var batch := MultiMeshInstance3D.new()
			batch.name = "%sStand_%d_%d" % [tree.species, cell_index.x, cell_index.y]
			batch.position = Vector3((cell_index.x + 0.5) * cell_size, 0, (cell_index.y + 0.5) * cell_size)
			batch.visibility_range_end = draw_range
			batch.visibility_range_end_margin = 15.0 if draw_range > 0.0 else 0.0
			batch.multimesh = MultiMesh.new()
			batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			batch.multimesh.mesh = mesh
			track.add_child(batch)
			cells[key] = {"batch": batch, "poses": []}
		var cell: Dictionary = cells[key]
		tree.batches.append(cell.batch)
		tree.slots.append(cell.poses.size())
		tree.art_poses.append(local_pose)
		var pose: Transform3D = tree.transform * local_pose
		pose.origin -= cell.batch.position
		cell.poses.append(pose)

	func finish() -> void:
		for cell: Dictionary in cells.values():
			var instances: MultiMesh = cell.batch.multimesh
			instances.instance_count = cell.poses.size()
			for slot in cell.poses.size():
				instances.set_instance_transform(slot, cell.poses[slot])


var species: StringName
var stage := Stage.UPRIGHT
var break_threshold: float
var batches: Array[MultiMeshInstance3D] = []
var slots := PackedInt32Array()
var art_poses: Array[Transform3D] = []
var _standing: Transform3D
var _fall_axis: Vector3
var _fall_angle: float
var _root_depth: float
var _trunk_height: float
var _radius: float
var _fall: Tween


func plant(track: Node3D, kind: StringName, origin: Vector3, diameter: float, trunk_height: float, resistance: float) -> void:
	species = kind
	break_threshold = resistance
	_radius = diameter * 0.5
	_trunk_height = trunk_height
	position = origin
	_standing = transform
	track.add_child(self)
	add_to_group(&"free_drive_trees")
	var trunk := CylinderShape3D.new()
	trunk.radius = _radius
	trunk.height = trunk_height
	var collider := CollisionShape3D.new()
	collider.shape = trunk
	collider.position = Vector3.UP * trunk_height * 0.5
	add_child(collider)


func apply_crash_impact(strength: float, direction: Vector3, point: Vector3) -> StringName:
	var track := get_parent_node_3d()
	var flash_pose := global_transform.translated_local(Vector3.UP * (_trunk_height * 0.5))
	var flash_size := Vector3(_radius * 2.4, _trunk_height, _radius * 2.4)
	if stage != Stage.UPRIGHT or strength < break_threshold:
		if track != null and track.has_method(&"spawn_impact_feedback"):
			track.spawn_impact_feedback(point, -direction, false, self if stage == Stage.UPRIGHT else null, flash_size if stage == Stage.UPRIGHT else Vector3.ZERO, flash_pose)
		return &"trunk_hit"
	var push := (track.global_basis.inverse() * direction).slide(Vector3.UP)
	if push.length_squared() < 0.0001:
		push = (position - track.to_local(point)).slide(Vector3.UP)
	if push.length_squared() < 0.0001:
		push = Vector3.FORWARD
	push = push.normalized()
	_fall_axis = Vector3.UP.cross(push)
	var foot := Vector2(position.x, position.z)
	var run := Vector2(push.x, push.z)
	var surface_offset: float = track.ISLAND_SURFACE_Y if species == &"orchard" else 0.0
	_root_depth = _radius - surface_offset + 0.04
	var tip_radius := _radius if species == &"orchard" else _radius * 0.80
	_fall_angle = PI * 0.5
	for iteration in 3:
		var reach := _trunk_height * sin(_fall_angle)
		var grade := -INF
		for sample_index in range(1, 5):
			var fraction := sample_index / 4.0
			var distance := reach * fraction
			var clearance := tip_radius if sample_index == 4 else -_radius * (1.0 - fraction)
			var surface: float = track.ground_height(foot + run * distance) + surface_offset
			grade = maxf(grade, (surface + clearance - (position.y - _root_depth)) / distance)
		_fall_angle = PI * 0.5 - atan(grade)
	stage = Stage.FALLING
	track.road_objects_reset.connect(reset, CONNECT_ONE_SHOT)
	var tint := Color("678764") if species == &"saguaro" else Color("936846")
	track.spawn_crash_debris(point, direction, tint, clampf(_radius * 0.55, 0.12, 0.23))
	if track.has_method(&"spawn_impact_feedback"):
		track.spawn_impact_feedback(point, -direction, true, self, flash_size, flash_pose)
	_fall = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_fall.tween_interval(0.04)
	_fall.tween_method(_tip, 0.0, 1.0, 0.38 + 0.055 * _trunk_height).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall.tween_callback(_settle)
	return &"trunk_break"


func _tip(fraction: float) -> void:
	transform = Transform3D(Basis(_fall_axis, _fall_angle * fraction), _standing.origin + Vector3.DOWN * (_root_depth * fraction))
	_sync_art()


func _settle() -> void:
	stage = Stage.FALLEN
	_fall = null


func reset() -> void:
	if _fall != null:
		_fall.kill()
		_fall = null
	stage = Stage.UPRIGHT
	transform = _standing
	_sync_art()


func _sync_art() -> void:
	for i in batches.size():
		var pose := transform * art_poses[i]
		pose.origin -= batches[i].position
		batches[i].multimesh.set_instance_transform(slots[i], pose)

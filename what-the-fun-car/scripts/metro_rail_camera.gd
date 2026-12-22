extends RefCounted

const CAMERA_MASK := 1 << 19
const APPROACH_MARGIN := 35.0
const RELEASE_MARGIN := 12.0
const FADE_OUT_SECONDS := 0.12
const FADE_IN_SECONDS := 0.16

var chase_position := Vector3.ZERO
var effective_cab := true
var constrained := false
var clearance_safe := true
var fade_amount := 0.0
var compression := 0.0
var _fade: ColorRect
var _target_cab := true
var _switching := false
var _unsafe := false
var _footprint := SphereShape3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_ray_query.collision_mask = CAMERA_MASK
	_shape_query.shape = _footprint
	_shape_query.collision_mask = CAMERA_MASK


func setup(fade: ColorRect) -> void:
	_fade = fade
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.025, 0.04, 0.045, 0.0)
	_fade.visible = false


func sample_clearance(network: RefCounted, camera: Camera3D, stock: Node3D, reverse: bool, chase_zoom: float, chase_offset: Vector3, camera_bounds: AABB) -> void:
	var leading: Transform3D = stock.tail_car.global_transform if reverse else stock.locomotive.global_transform
	var trailing: Transform3D = stock.locomotive.global_transform if reverse else stock.tail_car.global_transform
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var occupied := false
	var normal_offset := Vector3(chase_offset.x, chase_offset.y, -chase_offset.z if reverse else chase_offset.z) * chase_zoom
	chase_position = trailing * normal_offset
	if not network.is_single_line:
		var margin := APPROACH_MARGIN + (RELEASE_MARGIN if constrained else 0.0)
		var entrance: float = network.METRO_OVERPASS_START
		var exit: float = network.METRO_OVERPASS_END
		var closest := INF
		if network.route_uses_metro():
			var segments := ceili((network.rear_extent + network.front_extent) / 4.0)
			for index in range(segments + 1):
				var offset: float = lerpf(-network.rear_extent, network.front_extent, float(index) / segments)
				var location: Vector2 = network.location_at(offset)
				if int(location.x) == network.METRO_EDGE:
					occupied = occupied or (location.y >= entrance - margin and location.y <= exit + margin)
					closest = minf(closest, minf(absf(location.y - entrance), absf(location.y - exit)))
		compression = 1.0 - smoothstep(APPROACH_MARGIN, 110.0, closest)
		var close_offset := Vector3(0.5, 4.6, -8.0 if reverse else 8.0)
		chase_position = trailing * normal_offset.lerp(close_offset, compression)
		var eye_metres: float = network.metro_mileage(chase_position)
		if eye_metres >= 0.0:
			var eye_frame: Transform3D = network.edge_frame(network.METRO_EDGE, eye_metres)
			var local_eye := eye_frame.affine_inverse() * chase_position
			var eye_in_corridor := absf(local_eye.x) < 5.0 and absf(local_eye.z) < 5.0 and local_eye.y > -1.0 and local_eye.y < 6.0
			occupied = occupied or (eye_in_corridor and eye_metres >= entrance - margin and eye_metres <= exit + margin)
		if occupied and effective_cab:
			_unsafe = false
			clearance_safe = true
			constrained = true
			return
	var anchor := trailing.origin + Vector3.UP * 3.8
	var focus := trailing.origin.lerp(leading.origin, 0.5) + Vector3.UP * 2.0
	var radius := maxf(0.35, camera.near * tan(deg_to_rad(camera.fov) * 0.5) * aspect + 0.1)
	if camera_bounds.has_volume():
		var pad := Vector3.ONE * (radius + 0.5)
		var lo := focus.min(anchor).min(chase_position) - pad
		var hi := focus.max(anchor).max(chase_position) + pad
		if not camera_bounds.intersects(AABB(lo, hi - lo)):
			_unsafe = false
			clearance_safe = true
			constrained = occupied
			return
	var space := camera.get_world_3d().direct_space_state
	_ray_query.from = focus
	_ray_query.to = chase_position
	var sight_blocked := not space.intersect_ray(_ray_query).is_empty()
	if _footprint.radius != radius:
		_footprint.radius = radius
	_shape_query.transform = Transform3D(Basis.IDENTITY, chase_position)
	_shape_query.motion = Vector3.ZERO
	var eye_blocked := not space.intersect_shape(_shape_query, 1).is_empty()
	_shape_query.transform.origin = anchor
	_shape_query.motion = chase_position - anchor
	var sweep: PackedFloat32Array = space.cast_motion(_shape_query)
	var sweep_blocked := sweep[0] < 1.0
	if sweep_blocked:
		chase_position = anchor + _shape_query.motion * maxf(0.0, sweep[0] - 0.03)
	_unsafe = eye_blocked or sight_blocked or sweep_blocked
	clearance_safe = not _unsafe
	constrained = occupied or _unsafe


func update(delta: float, preferred_cab: bool, immediate := false) -> void:
	var desired_cab := preferred_cab or constrained
	if immediate:
		effective_cab = desired_cab
		_target_cab = desired_cab
		_switching = false
		fade_amount = 0.0
	elif _unsafe and not effective_cab:
		effective_cab = true
		_target_cab = true
		_switching = false
		fade_amount = 1.0
	else:
		if desired_cab != _target_cab:
			_target_cab = desired_cab
			_switching = _target_cab != effective_cab
		if _switching:
			fade_amount = move_toward(fade_amount, 1.0, delta / FADE_OUT_SECONDS)
			if fade_amount == 1.0:
				effective_cab = _target_cab
				_switching = false
		else:
			fade_amount = move_toward(fade_amount, 0.0, delta / FADE_IN_SECONDS)
	if _fade != null:
		if _fade.color.a != fade_amount:
			_fade.color.a = fade_amount
		var visible_fade := fade_amount > 0.001
		if _fade.visible != visible_fade:
			_fade.visible = visible_fade

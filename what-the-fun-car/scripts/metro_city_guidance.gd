class_name MetroCityGuidance
extends Node3D

const Actors = preload("res://scripts/metro_city_actors.gd")
const Transit = preload("res://scripts/metro_city_transit.gd")
const CHEVRON_CAPACITY := 36
const CHEVRON_SPACING := 4.5
const FIRST_CHEVRON := 5.0
const CHEVRON_RANGE := 150.0
const CHEVRON_HEIGHT := 0.08
const CURB_HEIGHT := 0.09
const QUEUE_OFFSET := 2.1
const QUEUE_FRONT := 1.6
const TRANSFER_OFFSET := 0.75
const WAVE_DISTANCE := 35.0
const HIGHLIGHT_GOLD := Color("ffd477")
const HIGHLIGHT_CORAL := Color("ff9967")
const TAXI_TIER_COLORS := {
	"short": Color("4ad682"), "cross": Color("f8c23a"), "vip": Color("ff7e47"),
}
const TAXI_DROPOFF_COLORS := [Color("f8c23a"), Color("28d8c8")]
const TAXI_RING_HEIGHT := 0.12

var _chevrons: MultiMeshInstance3D
var _destination: Node3D
var _ring_material: StandardMaterial3D
var _beacon_material: StandardMaterial3D
var _beacon_texture: GradientTexture2D
var _path := PackedVector2Array()
var _color := Color.WHITE
var _phase := 0.0
var _bus_visuals: Dictionary[String, Dictionary] = {}
var _bus_walker: Dictionary
var _passenger_coats: Array[StandardMaterial3D] = []
var _passenger_skins: Array[StandardMaterial3D] = []
var _passenger_pants := StandardMaterial3D.new()
var _passenger_hair := StandardMaterial3D.new()
var _bus_next_material: StandardMaterial3D
var _bus_dropoff_material: StandardMaterial3D
var _bus_rush_material: StandardMaterial3D
var _bus_elapsed := 0.0
var _taxi_root: Node3D
var _taxi_hailers: Array[Dictionary] = []
var _taxi_dropoff: Node3D
var _taxi_dropoff_beacon: MeshInstance3D
var _taxi_walker: Dictionary
var _rules_signs: Node3D


func _ready() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = road_chevron_mesh()
	multimesh.instance_count = CHEVRON_CAPACITY
	_chevrons = MultiMeshInstance3D.new()
	_chevrons.name = "RouteChevrons"
	_chevrons.multimesh = multimesh
	_chevrons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chevrons)
	_build_passenger_materials()
	_build_destination()
	reset_guidance()


func set_route_visual(polyline: PackedVector2Array, color: Color, enabled: bool, surface_height := 0.0) -> void:
	_path = polyline if enabled else PackedVector2Array()
	_color = color
	_chevrons.position.y = 0.0 if _path.is_empty() else maxf(0.0, surface_height - MetroCityRoads.ground_height(_path[-1]))
	if _path.size() < 2:
		_chevrons.multimesh.visible_instance_count = 0
		_chevrons.hide()


func set_destination_marker(pos: Vector2, color: Color, active: bool) -> void:
	_destination.visible = active
	if active:
		_destination.position = Vector3(pos.x, MetroCityRoads.ground_height(pos), pos.y)
		_ring_material.albedo_color = Color(color, 0.68)
		_beacon_material.albedo_color = Color(color, 0.30)


func step_guidance(delta: float, approach_points: int) -> void:
	_phase = fposmod(_phase + delta * TAU * 0.85, TAU)
	if _path.size() < 2:
		return
	var batch := _chevrons.multimesh
	var next_distance := FIRST_CHEVRON
	var covered := 0.0
	var count := 0
	var dim := _color.darkened(0.34)
	var bright := _color.lightened(0.24)
	for i in range(1, _path.size()):
		var a := _path[i - 1]
		var b := _path[i]
		var length := a.distance_to(b)
		var segment_end := covered + length
		if length > 0.0 and next_distance <= segment_end:
			var direction := a.direction_to(b)
			var lift := CHEVRON_HEIGHT
			if approach_points > 0 and i <= _path.size() - approach_points:
				lift -= _chevrons.position.y
			while next_distance <= minf(segment_end, CHEVRON_RANGE) and count < CHEVRON_CAPACITY:
				var point := a.lerp(b, (next_distance - covered) / length)
				var height := MetroCityRoads.ground_height(point)
				var grade := MetroCityRoads.ground_height(point + direction) - height
				var basis := Basis.looking_at(Vector3(direction.x, grade, direction.y))
				var wave := 0.5 + 0.5 * sin(next_distance * TAU / 24.0 - _phase)
				var pulse := lerpf(0.82, 1.10, wave)
				var pose := Transform3D(basis.scaled_local(Vector3(pulse, 1.0, pulse)), Vector3(point.x, height + lift, point.y))
				batch.set_instance_transform(count, pose)
				batch.set_instance_color(count, dim.lerp(bright, wave))
				count += 1
				next_distance += CHEVRON_SPACING
		if next_distance > CHEVRON_RANGE or count == CHEVRON_CAPACITY:
			break
		covered = segment_end
	batch.visible_instance_count = count
	_chevrons.visible = count > 0


func build_rules_signs(camera_ids: Array) -> void:
	_rules_signs = Node3D.new()
	_rules_signs.name = "RulesSigns"
	add_child(_rules_signs)
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 3.0, 0.12)
	var steel := Actors.Parts.material(Color("42595b"))
	for crossing in MetroCityRoads.signal_intersections():
		var icon := DrivingHud.rules_icon(crossing.id in camera_ids)
		for approach: Dictionary in crossing.approaches:
			var direction: Vector2 = approach.dir
			var point: Vector2 = approach.post_pos + direction * 6.0
			var sign := Sprite3D.new()
			sign.name = crossing.id + "_" + approach.edge_id
			sign.texture = icon
			sign.pixel_size = 1.55 / icon.get_width()
			sign.position = Vector3(point.x, 3.55, point.y)
			sign.rotation.y = atan2(direction.x, direction.y)
			sign.double_sided = false
			sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sign.visibility_range_end = 180.0
			sign.visibility_range_end_margin = 15.0
			_rules_signs.add_child(sign)
			var sign_post := _guidance_mesh(sign, "Post", post, steel, -2.0)
			sign_post.position.z = -0.08
			sign_post.visibility_range_end = 180.0
			sign_post.visibility_range_end_margin = 15.0


func reset_guidance() -> void:
	if _rules_signs != null:
		_rules_signs.free()
		_rules_signs = null
	_phase = 0.0
	set_route_visual(PackedVector2Array(), Color.WHITE, false)
	_destination.hide()
	_bus_elapsed = 0.0
	for visual in _bus_visuals.values():
		visual.highlight.hide()
		visual.accent.hide()
		for figure: Dictionary in visual.queue:
			figure.node.position.y = figure.standing_height
			figure.right_arm.rotation.z = 0.0
	if not _bus_walker.is_empty():
		_bus_walker.node.hide()
	if _taxi_root != null:
		_taxi_root.hide()
		_taxi_dropoff.hide()
		_taxi_walker.node.hide()


func _build_passenger_materials() -> void:
	for color: Color in Actors.COAT_COLORS:
		var coat := StandardMaterial3D.new()
		coat.albedo_color = color
		coat.roughness = 0.82
		_passenger_coats.append(coat)
	for color: Color in Actors.SKIN_COLORS:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = color
		skin.roughness = 0.78
		_passenger_skins.append(skin)
	_passenger_pants.albedo_color = Color("293a48")
	_passenger_pants.roughness = 0.88
	_passenger_hair.albedo_color = Color("302620")
	_passenger_hair.roughness = 0.85


func _make_passenger_figure(actors: Actors, parent: Node3D, figure_name: String) -> Dictionary:
	var figure := actors.make_pedestrian_figure(parent, figure_name, _passenger_pants, _passenger_coats[0], _passenger_skins[0], _passenger_hair)
	figure.passenger_id = -1
	return figure


func _queue_mesh(actors: Actors) -> ArrayMesh:
	var palette := Image.create_empty(_passenger_coats.size() * _passenger_skins.size(), 4, false, Image.FORMAT_RGBA8)
	for coat in _passenger_coats.size():
		for skin in _passenger_skins.size():
			var index := coat * _passenger_skins.size() + skin
			palette.set_pixel(index, 0, _passenger_pants.albedo_color)
			palette.set_pixel(index, 1, _passenger_coats[coat].albedo_color)
			palette.set_pixel(index, 2, _passenger_skins[skin].albedo_color)
			palette.set_pixel(index, 3, _passenger_hair.albedo_color)
	return actors.waiting_passenger_mesh(palette)


func _sidewalk_position(point: Vector2) -> Vector3:
	return Vector3(point.x, MetroCityRoads.ground_height(point) + CURB_HEIGHT, point.y)


func build_bus_stops(anchors: Array, actors: Actors) -> void:
	var root := Node3D.new()
	root.name = "BusTransit"
	add_child(root)
	_bus_next_material = _highlight_material()
	_bus_dropoff_material = _highlight_material()
	_bus_rush_material = _highlight_material()
	var frame := _bus_highlight_mesh()
	var queue_mesh := _queue_mesh(actors)
	for anchor: Dictionary in anchors:
		var stop := Node3D.new()
		stop.name = "Stop_" + String(anchor.id)
		root.add_child(stop)
		var direction: Vector2 = anchor.dir
		var right := MetroCityRoads.right_of(direction)
		var queue: Array[Dictionary] = []
		var batch := MultiMeshInstance3D.new()
		var bodies := MultiMesh.new()
		bodies.transform_format = MultiMesh.TRANSFORM_3D
		bodies.use_custom_data = true
		bodies.mesh = queue_mesh
		bodies.instance_count = Transit.BusService.RUSH_QUEUE_CAP
		bodies.visible_instance_count = 0
		batch.multimesh = bodies
		stop.add_child(batch)
		for slot in Transit.BusService.RUSH_QUEUE_CAP:
			var figure := actors.make_waiting_passenger(stop, slot, _passenger_coats[0])
			var point: Vector2 = anchor.curb_pos + right * QUEUE_OFFSET + direction * (QUEUE_FRONT - slot * 1.15)
			figure.node.position = _sidewalk_position(point)
			figure.standing_height = figure.node.position.y
			figure.node.rotation.y = atan2(right.x, right.y)
			figure.node.hide()
			bodies.set_instance_transform(slot, figure.node.transform)
			queue.append(figure)
		var highlight := _bus_highlight(stop, "BayHighlight", anchor, frame, _bus_next_material)
		var accent := _bus_highlight(stop, "BayAccent", anchor, frame, _bus_dropoff_material)
		accent.scale = Vector3(0.85, 1.0, 0.95)
		_bus_visuals[anchor.id] = {"queue": queue, "bodies": bodies, "highlight": highlight, "accent": accent}
	_bus_walker = _make_passenger_figure(actors, root, "TransferWalker")
	_bus_walker.node.hide()


func sync_bus_stops(service: Transit.BusService, player_pose: Transform3D, markers: Dictionary, delta: float) -> void:
	_bus_elapsed += delta
	var transfer := service.transfer_snapshot()
	var bus_position := Vector2(player_pose.origin.x, player_pose.origin.z)
	var bus_active := not markers.is_empty()
	var pulse := 0.5 + 0.5 * sin(_bus_elapsed * TAU * 0.80)
	_bus_dropoff_material.albedo_color = Color(HIGHLIGHT_CORAL, lerpf(0.38, 0.60, pulse))
	_bus_rush_material.albedo_color = Color(HIGHLIGHT_CORAL.lerp(HIGHLIGHT_GOLD, pulse), lerpf(0.46, 0.70, pulse))
	for stop in service.all_stops():
		var stop_id: String = stop.anchor.id
		var visual := _bus_visuals[stop_id]
		var marker: Dictionary = markers.get(stop_id, {})
		var next: bool = not marker.is_empty() and marker.kind == "bus_next"
		var highlight: MeshInstance3D = visual.highlight
		highlight.visible = next
		if next:
			var color: Color = marker.color
			_bus_next_material.albedo_color = Color(color.lerp(HIGHLIGHT_GOLD, 0.12 + pulse * 0.24), lerpf(0.50, 0.86, pulse))
		var accent: MeshInstance3D = visual.accent
		accent.visible = not marker.is_empty() and (marker.dropoffs > 0 or marker.rush)
		if accent.visible:
			accent.material_override = _bus_rush_material if marker.rush else _bus_dropoff_material
		var waving := bus_active and bus_position.distance_squared_to(stop.anchor.pos) <= WAVE_DISTANCE * WAVE_DISTANCE
		var bodies: MultiMesh = visual.bodies
		var visible_count := 0
		for slot in visual.queue.size():
			var figure: Dictionary = visual.queue[slot]
			var node: Node3D = figure.node
			node.visible = slot < stop.waiting.size() and not (slot == 0 and transfer.stop_id == stop_id and transfer.phase == Transit.BusService.Phase.BOARDING)
			if node.visible:
				var passenger := stop.waiting[slot]
				var sleeve: MeshInstance3D = figure.sleeve
				if sleeve.material_override != _passenger_coats[passenger.coat_idx]:
					sleeve.material_override = _passenger_coats[passenger.coat_idx]
				var idle := _bus_elapsed * 4.4 + passenger.id * 0.71
				node.position.y = figure.standing_height + 0.018 * (1.0 + sin(idle))
				figure.right_arm.rotation.z = 2.35 + 0.34 * sin(idle * 2.1) if waving else 0.0
				var palette_index := passenger.coat_idx * _passenger_skins.size() + passenger.skin_idx
				bodies.set_instance_transform(visible_count, node.transform)
				bodies.set_instance_custom_data(visible_count, Actors.pedestrian_instance_data(palette_index))
				visible_count += 1
		bodies.visible_instance_count = visible_count
	_sync_transfer_walker(service, transfer, player_pose, bus_active)


func _sync_transfer_walker(service: Transit.BusService, transfer: Dictionary, player_pose: Transform3D, bus_active: bool) -> void:
	var walker: Node3D = _bus_walker.node
	walker.visible = bus_active and transfer.passenger != null
	if not walker.visible:
		return
	var passenger: Transit.BusService.BusPassenger = transfer.passenger
	_dress_passenger(_bus_walker, passenger.id, passenger.coat_idx, passenger.skin_idx)
	var anchor := service.stop_state(transfer.stop_id).anchor
	var direction: Vector2 = anchor.dir
	var right := MetroCityRoads.right_of(direction)
	var door := player_pose.origin + player_pose.basis.x * 1.45
	var walkway: Vector2 = anchor.curb_pos + right * TRANSFER_OFFSET
	if transfer.phase == Transit.BusService.Phase.BOARDING:
		var head: Vector3 = _bus_visuals[transfer.stop_id].queue[0].node.position
		var exit := _sidewalk_position(walkway + direction * QUEUE_FRONT)
		var from := head.lerp(exit, smoothstep(0.0, 0.25, transfer.progress))
		_pose_transfer_walker(_bus_walker, from, door, transfer.progress)
	else:
		_pose_transfer_walker(_bus_walker, door, _sidewalk_position(walkway + direction * 2.6), transfer.progress)


func _pose_transfer_walker(figure: Dictionary, from: Vector3, to: Vector3, progress: float) -> void:
	var walker: Node3D = figure.node
	var step_swing := sin(progress * TAU * 2.0)
	var point := from.lerp(to, progress)
	point.y = maxf(point.y, MetroCityRoads.ground_height(Vector2(point.x, point.z)))
	walker.position = point + Vector3.UP * (0.07 * absf(step_swing))
	walker.rotation.y = atan2(from.x - to.x, from.z - to.z)
	figure.left_leg.rotation.x = step_swing * 0.58
	figure.right_leg.rotation.x = -step_swing * 0.58
	figure.left_arm.rotation.x = -step_swing * 0.39
	figure.right_arm.rotation.x = step_swing * 0.39


func _dress_passenger(figure: Dictionary, passenger_id: int, coat_idx: int, skin_idx: int) -> void:
	if figure.passenger_id == passenger_id:
		return
	figure.passenger_id = passenger_id
	for part: MeshInstance3D in figure.coat_parts:
		part.material_override = _passenger_coats[coat_idx]
	figure.head.material_override = _passenger_skins[skin_idx]


func build_taxi_visuals(actors: Actors) -> void:
	_taxi_root = Node3D.new()
	_taxi_root.name = "TaxiTransit"
	_taxi_root.hide()
	add_child(_taxi_root)
	var pickup_ring := _taxi_ring_mesh(Transit.TaxiService.PICKUP_RADIUS, 0.24, 1)
	for slot in Transit.TaxiService.ACTIVE_HAILERS:
		var root := Node3D.new()
		root.name = "TaxiHailer_%d" % slot
		_taxi_root.add_child(root)
		var figure := _make_passenger_figure(actors, root, "Hailer")
		var ring := _guidance_mesh(root, "PickupRing", pickup_ring, _highlight_material(), TAXI_RING_HEIGHT)
		var beacon := _make_beacon(root, Vector2(3.2, 11.0))
		_taxi_hailers.append({"root": root, "figure": figure, "ring": ring, "beacon": beacon})
	_taxi_dropoff = Node3D.new()
	_taxi_dropoff.name = "TaxiDropoffZone"
	_taxi_dropoff.hide()
	_taxi_root.add_child(_taxi_dropoff)
	var checkers := _highlight_material()
	checkers.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	checkers.vertex_color_use_as_albedo = true
	checkers.vertex_color_is_srgb = true
	var dropoff_ring := _taxi_ring_mesh(Transit.TaxiService.DROPOFF_RADIUS, 0.78, 2)
	_guidance_mesh(_taxi_dropoff, "CheckeredRing", dropoff_ring, checkers, TAXI_RING_HEIGHT)
	_taxi_dropoff_beacon = _make_beacon(_taxi_dropoff, Vector2(5.5, 18.0))
	_taxi_walker = _make_passenger_figure(actors, _taxi_root, "TaxiTransferWalker")
	_taxi_walker.node.hide()


func sync_taxi(service: Transit.TaxiService, player_pose: Transform3D, active: bool, _delta: float) -> void:
	_taxi_root.visible = active
	if not active:
		return
	var player_pos := Vector2(player_pose.origin.x, player_pose.origin.z)
	var transfer := service.transfer_snapshot()
	var occupied := service.is_occupied()
	for slot in _taxi_hailers.size():
		var visual := _taxi_hailers[slot]
		visual.root.visible = slot < service.hailers.size()
		if not visual.root.visible:
			continue
		var hailer := service.hailers[slot]
		var point: Vector2 = hailer.pickup.pos
		visual.root.position = Vector3(point.x, MetroCityRoads.ground_height(point), point.y)
		visual.ring.visible = not occupied
		visual.beacon.visible = not occupied
		var color: Color = TAXI_TIER_COLORS[hailer.tier]
		visual.ring.material_override.albedo_color = Color(color, 0.92)
		visual.beacon.material_override.albedo_color = Color(color, 0.82)
		var figure: Dictionary = visual.figure
		figure.node.visible = hailer != transfer.hailer
		if not figure.node.visible:
			continue
		_dress_passenger(figure, hailer.id, hailer.coat_idx, hailer.skin_idx)
		var near := player_pos.distance_squared_to(point) <= Transit.TaxiService.HORN_RADIUS * Transit.TaxiService.HORN_RADIUS
		var eagerness := 2.0 if hailer.excited_timer > 0.0 else (1.0 if near else 0.0)
		var wave := service.elapsed * (6.0 + 5.0 * eagerness) + hailer.id * 0.83
		var curb := _taxi_curb(hailer.pickup)
		var hop := absf(sin(wave * 0.5)) * (0.015 + 0.06 * eagerness)
		figure.node.position = _sidewalk_position(curb) - visual.root.position + Vector3.UP * hop
		figure.node.rotation.y = atan2(curb.x - point.x, curb.y - point.y)
		figure.right_arm.rotation.z = 2.34 + sin(wave) * (0.32 + 0.09 * eagerness)
	_taxi_dropoff.visible = occupied
	if occupied:
		var point: Vector2 = service.active_fare.destination.pos
		_taxi_dropoff.position = Vector3(point.x, MetroCityRoads.ground_height(point), point.y)
		var pulse := 0.5 + 0.5 * sin(service.elapsed * TAU * 1.1)
		_taxi_dropoff_beacon.material_override.albedo_color = Color(TAXI_DROPOFF_COLORS[0], lerpf(0.60, 0.96, pulse))
	_taxi_walker.node.visible = transfer.hailer != null
	if transfer.hailer != null:
		var hailer: Transit.TaxiService.TaxiHailer = transfer.hailer
		_dress_passenger(_taxi_walker, hailer.id, hailer.coat_idx, hailer.skin_idx)
		var door := player_pose.origin + player_pose.basis.x * 1.15
		var boarding: bool = transfer.phase == Transit.TaxiService.Phase.BOARDING
		var curb := _taxi_curb(hailer.pickup if boarding else hailer.destination)
		var sidewalk := _sidewalk_position(curb)
		if boarding:
			_pose_transfer_walker(_taxi_walker, sidewalk, door, transfer.progress)
		else:
			_pose_transfer_walker(_taxi_walker, door, sidewalk, transfer.progress)


func _taxi_curb(anchor: Dictionary) -> Vector2:
	var curb: Vector2 = anchor.curb_pos
	var road: Vector2 = anchor.pos
	return curb + road.direction_to(curb) * 0.55


func _taxi_ring_mesh(radius: float, width: float, rows: int) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 64:
		var angle := TAU * segment / 64.0
		var next := angle + TAU / 64.0
		var a := Vector3(cos(angle), 0.0, sin(angle))
		var b := Vector3(cos(next), 0.0, sin(next))
		for row in rows:
			var outer := radius - width * row / rows
			var inner := outer - width / rows
			surface.set_color(TAXI_DROPOFF_COLORS[(segment + row) % 2] if rows == 2 else Color.WHITE)
			for vertex: Vector3 in [a * outer, b * outer, b * inner, a * outer, b * inner, a * inner]:
				surface.add_vertex(vertex)
	return surface.commit()


func _highlight_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _bus_highlight_mesh() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outside := Transit.BAY_SIZE * 0.5 + Vector2(0.13, 0.13)
	var inside := outside - Vector2(0.22, 0.22)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in corners.size():
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		for point: Vector2 in [a * outside, b * outside, b * inside, a * outside, b * inside, a * inside]:
			surface.add_vertex(Vector3(point.x, 0.0, point.y))
	return surface.commit()


func _bus_highlight(parent: Node3D, node_name: String, anchor: Dictionary, mesh: Mesh, material: Material) -> MeshInstance3D:
	var frame := MeshInstance3D.new()
	var direction: Vector2 = anchor.dir
	frame.name = node_name
	frame.mesh = mesh
	frame.material_override = material
	frame.transform = MetroCityRoads.road_pose(anchor.pos, direction, Transit.BAY_SIZE.y * 0.5).translated(Vector3.UP * 0.046)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.hide()
	parent.add_child(frame)
	return frame


static func add_work_direction(bay: Node3D, depths: Array[float], color: Color) -> Node3D:
	var direction := Node3D.new()
	direction.name = "WorkDirection"
	bay.add_child(direction)
	var mesh := road_chevron_mesh()
	var paint := mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	paint.albedo_color = color
	for depth in depths:
		var arrow := MeshInstance3D.new()
		arrow.name = "Arrow"
		arrow.mesh = mesh
		arrow.material_override = paint
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow.position = Vector3(0.0, 0.045, depth)
		arrow.scale = Vector3(1.4, 1.0, 1.4)
		direction.add_child(arrow, true)
	return direction


static func road_chevron_mesh() -> Mesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var tip := Vector3(0.0, 0.0, -1.12)
	var notch := Vector3(0.0, 0.0, -0.50)
	var left := Vector3(-0.99, 0.0, 0.52)
	var left_inner := Vector3(-0.70, 0.0, 0.82)
	var right := Vector3(0.99, 0.0, 0.52)
	var right_inner := Vector3(0.70, 0.0, 0.82)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for vertex: Vector3 in [tip, left, left_inner, tip, left_inner, notch, tip, notch, right_inner, tip, right_inner, right]:
		surface.add_vertex(vertex)
	return surface.commit()


func light_entrance(bay: Node3D, caption: String, color: Color) -> void:
	var marker := Node3D.new()
	marker.name = "Entrance"
	bay.add_child(marker)
	var beacon := _make_beacon(marker, Vector2(4.5, 10.0))
	beacon.material_override.albedo_color = Color(color, 0.6)
	var sign := Label3D.new()
	sign.name = "Caption"
	sign.font = AppLocale.body_font()
	sign.text = AppLocale.t(caption)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = 0.013
	sign.position.y = 3.4
	sign.modulate = color
	sign.outline_modulate = Color("163842")
	marker.add_child(sign)


func _build_destination() -> void:
	_destination = Node3D.new()
	_destination.name = "DestinationMarker"
	add_child(_destination)
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var torus := TorusMesh.new()
	torus.inner_radius = 2.9
	torus.outer_radius = 3.18
	torus.rings = 48
	torus.ring_segments = 8
	torus.material = _ring_material
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = torus
	ring.position.y = 0.16
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_destination.add_child(ring)
	_beacon_material = _make_beacon(_destination, Vector2(5.5, 14.0)).material_override


func _make_beacon(parent: Node3D, size: Vector2) -> MeshInstance3D:
	if _beacon_texture == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_beacon_texture = GradientTexture2D.new()
		_beacon_texture.gradient = gradient
		_beacon_texture.fill = GradientTexture2D.FILL_RADIAL
		_beacon_texture.fill_from = Vector2(0.5, 0.75)
		_beacon_texture.fill_to = Vector2(0.5, 0.25)
	var material := _highlight_material()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.albedo_texture = _beacon_texture
	var column := QuadMesh.new()
	column.size = size
	return _guidance_mesh(parent, "Beacon", column, material, size.y * 0.5)


func _guidance_mesh(parent: Node3D, node_name: String, mesh: Mesh, material: Material, height: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position.y = height
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

extends RefCounted

const Parts = preload("res://assets/cars/rally_bodywork.gd")
const Works = preload("res://scripts/works_scenery.gd")
const DOCK_CENTER := Vector3(3.6, 0.40, 0.0)
const DOCK_SIZE := Vector3(2.3, 0.80, 5.4)
const DOCK_HALF_SIZE := Vector2(DOCK_SIZE.x, DOCK_SIZE.z) * 0.5
const DOCK_FOOTPRINT := Rect2(Vector2(DOCK_CENTER.x, DOCK_CENTER.z) - DOCK_HALF_SIZE, DOCK_HALF_SIZE * 2.0)
const INK := Color("243b44")
const IVORY := Color("ffebca")
const RED := Color("db6748")
const TEAL := Color("438f96")
const GOLD := Color("e6af58")
const STEEL := Color("849da0")
const COLORS := [GOLD, TEAL, RED]


static func build_warehouse(parent: Node3D, site: Dictionary, builder: RefCounted) -> void:
	var anchors: Dictionary = site.anchors
	var door: Vector3 = site.door
	builder.box(parent, Vector3(0, 5.4, -34.9), Vector3(41, 10.8, 8.6), site.facade, "WarehouseHall")
	builder.box(parent, Vector3(0, 10.96, -34.8), Vector3(42, 0.48, 9.6), site.roof, "WarehouseRoof")
	for x: float in [anchors.rack_a.x, anchors.rack_b.x, door.x, 14]:
		builder.box(parent, Vector3(x, 8.92, -30.55), Vector3(8.4, 1.92, 0.22), INK)
		for pane in 4:
			builder.box(parent, Vector3(x + (pane - 1.5) * 2, 8.92, -30.41), Vector3(1.84, 1.64, 0.1), STEEL)
		builder.box(parent, Vector3(x, 3.14, -30.54), Vector3(7.4, 6.28, 0.28), INK)
		for slat in 12:
			builder.box(parent, Vector3(x, 0.34 + slat * 0.5, -30.37), Vector3(6.9, 0.45, 0.14), STEEL)
	builder.box(parent, door + Vector3(0, 6.8, 0), Vector3(11, 1.88, 0.7), INK)
	builder.location_sign(parent, "FreightSign", "FREIGHT", door + Vector3(0, 6.8, 0.38), 0.022)
	var dock_center: Vector3 = anchors.dock + Vector3.UP * DOCK_CENTER.y
	builder.box(parent, dock_center, DOCK_SIZE, STEEL, "LoadingDock")
	builder.box(parent, dock_center + Vector3(0, 0, 2.72), Vector3(2.3, 0.72, 0.08), INK)
	for stripe in 5:
		builder.box(parent, dock_center + Vector3((stripe - 2) * 0.45, 0, 2.77), Vector3(0.22, 0.68, 0.08), GOLD, "", Basis(Vector3.BACK, -0.36))
	for index in 2:
		var rack: Vector3 = [anchors.rack_a, anchors.rack_b][index]
		var pallet: Vector3 = [anchors.pallet_a, anchors.pallet_b][index]
		var accent: Color = [RED, TEAL][index]
		var letter: String = ["A", "B"][index]
		for center: Vector3 in [pallet, rack]:
			builder.mark_bay(parent, Rect2(center.x - 1.75, center.z - 2.65, 3.5, 5.3), accent)
		for post in Works.RACK_POSTS.size():
			builder.box(parent, rack + Works.RACK_POSTS[post], Works.RACK_POST_SIZE, INK, "Rack%sPost%d" % [letter, post])
		for level in Works.RACK_DECKS.size():
			var shelf: Vector3 = rack + Works.RACK_DECKS[level] - Vector3.UP * Works.RACK_DECK_SIZE.y * 0.5
			var rear_beam := shelf + Vector3.FORWARD * (Works.RACK_DECK_SIZE.z * 0.5)
			builder.box(parent, rear_beam, Vector3(Works.RACK_DECK_SIZE.x, Works.RACK_DECK_SIZE.y, 0.3), accent, "Rack" + letter + ["Low", "High"][level])
			for side: float in [-1, 1]:
				builder.box(parent, shelf + Vector3.RIGHT * side * 1.29, Vector3(0.32, 0.15, 2), accent)
				builder.box(parent, shelf + Vector3.RIGHT * side * 1.05, Vector3(0.16, 0.15, 2), STEEL)
		builder.box(parent, rack + Vector3(0, 3.87, -2.96), Vector3(3.2, 0.68, 0.26), INK)
		builder.location_sign(parent, "RackSign" + letter, letter, rack + Vector3(0, 3.87, -2.8), 0.009)
	var recovery: Vector3 = anchors.recovery
	var handover: Vector3 = anchors.handover
	builder.mark_bay(parent, Rect2(recovery.x - 2.15, recovery.z - 2.65, 4.3, 5.3), IVORY)
	builder.mark_bay(parent, Rect2(handover.x - 1.85, handover.z - 2.45, 3.7, 4.9), GOLD)
	builder.location_sign(parent, "RecoveryMark", "Recovery Bay", recovery + Vector3.UP * 0.16, 0.008).rotation.x = -PI * 0.5
	builder.location_sign(parent, "HandoverMark", "Handover", handover + Vector3.UP * 0.16, 0.008).rotation.x = -PI * 0.5


static func group(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node


static func mark(parent: Node3D, index: int, pos: Vector3, size: float) -> void:
	var badge := group(parent, pos)
	badge.scale = Vector3.ONE * size
	Parts.block(badge, Vector3.ZERO, Vector3(0.96, 0.68, 0.045), INK)
	var ink: Color = COLORS[index]
	match index:
		0:
			Parts.cylinder(badge, Vector3(0, 0, 0.048), 0.21, 0.06, ink, 12).rotation.x = PI / 2
		1:
			for i in 4:
				var wave := Parts.block(badge, Vector3((i - 1.5) * 0.16, 0, 0.052), Vector3(0.22, 0.09, 0.07), ink)
				wave.rotation.z = 0.54 if i % 2 == 0 else -0.54
		2:
			for side: float in [-1.0, 1.0]:
				var slope := Parts.block(badge, Vector3(side * 0.13, 0, 0.052), Vector3(0.11, 0.44, 0.07), ink)
				slope.rotation.z = side * 0.68


static func dock(bay: Node3D, index: int, fixed: bool) -> void:
	if not fixed:
		Parts.block(bay, DOCK_CENTER, DOCK_SIZE, STEEL)
	Parts.block(bay, Vector3(4.65, 1.52, -1.2), Vector3(0.17, 2.2, 0.17), INK)
	if index >= 0:
		mark(bay, index, Vector3(4.64, 2.65, -1.2), 1.8)


static func parcel(parent: Node3D, pos: Vector3, index: int) -> Node3D:
	var item := group(parent, pos)
	Parts.block(item, Vector3(0, 0.49, 0), Vector3(1.03, 0.92, 0.91), COLORS[index])
	for x: float in [-0.42, 0.42]:
		Parts.block(item, Vector3(x, 0.51, 0), Vector3(0.055, 0.97, 0.96), IVORY)
	mark(item, index, Vector3(0, 0.50, 0.47), 0.63)
	return item


static func refuse_bin(bay: Node3D, index: int) -> Node3D:
	var bin := group(bay, Vector3(1.50, 0, 2.9))
	var body := Parts.block(bin, Vector3(0, 0.65, 0), Vector3(0.78, 0.95, 0.68), COLORS[index])
	body.rotation.x = -0.05
	Parts.block(bin, Vector3(0, 1.15, 0), Vector3(0.88, 0.12, 0.80), INK)
	for x: float in [-0.31, 0.31]:
		Parts.cylinder(bin, Vector3(x, 0.18, 0.24), 0.17, 0.12, INK, 12).rotation.z = PI / 2
	return bin


static func hopper(bay: Node3D) -> void:
	Parts.block(bay, Vector3(3.4, 0.34, 2.2), Vector3(2.9, 0.67, 3.5), INK)
	for side: float in [-1.0, 1.0]:
		Parts.block(bay, Vector3(3.4, 1.11, 2.2 + side * 1.65), Vector3(2.9, 1.23, 0.14), TEAL)
	Parts.block(bay, Vector3(4.78, 1.1, 2.2), Vector3(0.15, 1.2, 3.4), TEAL)

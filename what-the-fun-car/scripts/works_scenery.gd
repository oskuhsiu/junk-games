extends "res://scripts/dispatch_scenery.gd"

const SOIL := Color("#88553d")
const STEEL := Color("#46737b")
const WOOD := Color("#b98656")
const PALLET_HALF_DEPTH := 0.74
const PALLET_DECK_BOTTOM := 0.225
const RACK_POSTS := [Vector3(-1.4, 1.9, -3.1), Vector3(-1.4, 1.9, -1.2), Vector3(1.4, 1.9, -3.1), Vector3(1.4, 1.9, -1.2)]
const RACK_POST_SIZE := Vector3(0.13, 3.8, 0.15)
const RACK_DECKS := [Vector3(0, 0.65, -2.1), Vector3(0, 2.20, -2.1)]
const RACK_DECK_SIZE := Vector3(2.9, 0.15, 2)
const EQUIPMENT_HEIGHT := 0.34
const RECYCLING_HEIGHT := 0.20


static func build_terminal(parent: Node3D, site: Dictionary, builder: RefCounted) -> void:
	var anchors: Dictionary = site.anchors
	var claim: Vector3 = anchors.claim
	var side_door: Vector3 = anchors.side_door
	builder.box(parent, Vector3(-5, 4.6, -32.1), Vector3(34, 9.2, 10.4), site.facade, "TerminalHall")
	builder.box(parent, Vector3(-13.5, 2.4, -26.3), Vector3(17, 4.8, 1.2), site.facade, "WestLobby")
	builder.box(parent, Vector3(8.5, 2.4, -26.3), Vector3(7, 4.8, 1.2), site.facade, "EastLobby")
	builder.box(parent, Vector3(-5, 7, -26.3), Vector3(34, 4.4, 1.2), site.facade, "UpperHall")
	builder.box(parent, Vector3(-5, 9.4, -31), Vector3(35, 0.48, 13.2), site.roof, "TerminalRoof")
	builder.box(parent, Vector3(-5, 6.95, -25.65), Vector3(33, 2.72, 0.22), STEEL)
	for pane in 11:
		var x := -20.0 + pane * 3.0
		builder.box(parent, Vector3(x, 7.4, -25.48), Vector3(2.84, 1.43, 0.13), MINT)
		builder.box(parent, Vector3(x + 1.45, 6.95, -25.4), Vector3(0.17, 3.2, 0.55), IVORY)
		if absf(x) > 6.0:
			builder.box(parent, Vector3(x, 2.4, -25.62), Vector3(2.66, 3.72, 0.24), INK)
			builder.box(parent, Vector3(x, 3.1, -25.46), Vector3(2.5, 2.0, 0.12), STEEL)
	builder.box(parent, claim + Vector3(0, 2.38, -1.86), Vector3(10, 4.76, 0.12), INK)
	builder.box(parent, claim + Vector3(0, 0.45, -0.88), Vector3(9.8, 0.9, 0.86), STEEL, "ClaimMouth")
	for roller in 24:
		builder.box(parent, claim + Vector3(roller * 0.4 - 4.6, 0.93, -0.88), Vector3(0.33, 0.06, 0.76), IVORY)
	builder.box(parent, claim + Vector3(0, 4.86, 1.5), Vector3(14.6, 0.46, 5), TEAL, "ClaimCanopy")
	builder.box(parent, claim + Vector3(0, 5.62, 3.9), Vector3(12.6, 1.78, 0.36), INK)
	builder.location_sign(parent, "TransitSign", "Baggage claim", claim + Vector3(0, 5.62, 4.1), 0.019)
	builder.box(parent, side_door + Vector3(-0.58, 1.63, 0), Vector3(0.08, 3.26, 2.6), INK, "SideDoor")
	builder.box(parent, side_door + Vector3(-0.52, 1.84, 0), Vector3(0.06, 1.4, 2.28), MINT)
	builder.box(parent, side_door + Vector3(-0.47, 1.18, 0), Vector3(0.08, 0.15, 2.32), GOLD)
	builder.box(parent, side_door + Vector3(0.3, 3.43, 0), Vector3(2, 0.25, 3.4), TEAL, "SideAwning")
	for pickup: Vector3 in [anchors.pickup_a, anchors.pickup_b]:
		builder.mark_bay(parent, Rect2(pickup.x - 3, pickup.z - 5, 6, 10), IVORY)
	var crane: Vector3 = anchors.crane
	builder.mark_bay(parent, Rect2(crane.x - 1.8, crane.z - 3.9, 3.6, 7.8), GOLD)
	builder.box(parent, anchors.equipment + Vector3.UP * EQUIPMENT_HEIGHT * 0.5, Vector3(1.46, EQUIPMENT_HEIGHT, 1.38), STEEL, "EquipmentBase")
	builder.box(parent, anchors.recycle + Vector3.UP * RECYCLING_HEIGHT * 0.5, Vector3(1.59, RECYCLING_HEIGHT, 1.55), TEAL, "RecyclingPad")
	for pad: Vector3 in [anchors.equipment, anchors.staging, anchors.recycle]:
		builder.mark_bay(parent, Rect2(pad.x - 0.89, pad.z - 0.87, 1.78, 1.74), MINT)


static func build_transfer(parent: Node3D, site: Dictionary, builder: RefCounted) -> void:
	builder.box(parent, site.door + Vector3(0, 3.5, -2.3), Vector3(15.6, 7, 3.4), site.facade, "TransferHall")
	builder.box(parent, site.door + Vector3(0, 2.6, -0.54), Vector3(8.4, 5.2, 0.18), INK)
	for rib in 9:
		builder.box(parent, site.door + Vector3(0, 0.38 + rib * 0.54, -0.41), Vector3(8.2, 0.47, 0.16), STEEL)
	builder.box(parent, Vector3(0, 7.32, -13.4), Vector3(16.4, 0.64, 16.1), site.roof, "DumpCanopy")
	builder.box(parent, Vector3(0, 7.34, -5.28), Vector3(16.5, 1.64, 0.22), TEAL)
	builder.location_sign(parent, "TransferSign", "Transfer Station", Vector3(0, 7.34, -5.14), 0.019)
	for side: float in [-1, 1]:
		var post := Vector3(side * 7.42, 3.5, -6.6)
		builder.box(parent, post, Vector3(0.62, 7, 0.72), STEEL, "LeftPost" if side < 0 else "RightPost")
		for stripe in 4:
			builder.box(parent, post + Vector3(0, stripe * 0.5 - 3.2, 0), Vector3(0.66, 0.25, 0.76), GOLD)
		builder.box(parent, Vector3(side * 4.3, 6.92, -12), Vector3(0.38, 0.15, 9), IVORY)
	var hopper: Vector3 = site.anchors.hopper
	builder.box(parent, hopper + Vector3.UP * 0.34, Vector3(2.9, 0.67, 3.5), INK, "Hopper")
	for side: float in [-1, 1]:
		builder.box(parent, hopper + Vector3(0, 1.11, side * 1.65), Vector3(2.9, 1.23, 0.14), TEAL, "RearLip" if side < 0 else "FrontLip")
		builder.box(parent, hopper + Vector3(0, 1.72, side * 1.65), Vector3(2.94, 0.14, 0.22), GOLD)
	builder.box(parent, hopper + Vector3(1.38, 1.11, 0), Vector3(0.15, 1.23, 3.4), TEAL, "HopperBack")


func drain(bay: Node3D, side: float) -> Array[Node3D]:
	_part(bay, "box", Vector3(0, 0.065, -2.0), Vector3(6.0, 0.06, 2.4), TEAL)
	for z: float in [-3.25, -0.75]:
		_part(bay, "box", Vector3(0, 0.17, z), Vector3(6.2, 0.25, 0.21), STEEL)
	var mound := _part(bay, "sphere", Vector3(0.0, 0.36, -2.55), Vector3(2.4, 1.2, 2.2), SOIL)
	var bin := _node(bay, Vector3(side * 3.55, 0.0, 0.1))
	_part(bin, "box", Vector3(0, 0.25, 0), Vector3(2.1, 0.4, 2.1), INK)
	for s: float in [-1.0, 1.0]:
		_part(bin, "box", Vector3(s, 0.73, 0), Vector3(0.16, 0.84, 2.14), GOLD)
		_part(bin, "box", Vector3(0, 0.73, s), Vector3(1.9, 0.84, 0.16), GOLD)
	var fill := _part(bin, "sphere", Vector3(0, 0.88, 0), Vector3(1.8, 1.0, 1.8), SOIL)
	fill.hide()
	return [mound, fill]


func bucket_load(parent: Node3D) -> Node3D:
	return _part(parent, "sphere", Vector3.ZERO, Vector3(0.65, 0.43, 0.6), SOIL)


func pallet(bay: Node3D, index: int) -> Node3D:
	var load_node := _node(bay, Vector3(0, 0.05, -2.0))
	for x: float in [-0.66, 0.0, 0.66]:
		_part(load_node, "box", Vector3(x, 0.12, 0), Vector3(0.18, 0.23, PALLET_HALF_DEPTH * 2.0), WOOD)
	for z in 5:
		_part(load_node, "box", Vector3(0, PALLET_DECK_BOTTOM + 0.045, z * 0.32 - 0.64), Vector3(1.84, 0.09, 0.23), WOOD)
	_part(load_node, "box", Vector3(0, 0.75, 0), Vector3(1.62, 0.86, 1.33), [CORAL, TEAL][index])
	for x: float in [-0.53, 0.53]:
		_part(load_node, "box", Vector3(x, 0.76, 0), Vector3(0.1, 0.89, 1.35), IVORY)
	var tag := _label(load_node, ["A","B"][index], Vector3(0, 0.77, 0.68), 0.009)
	tag.modulate = IVORY
	return load_node


func rack(bay: Node3D, index: int, selected_level: int) -> Label3D:
	for post: Vector3 in RACK_POSTS:
		_part(bay, "box", post, RACK_POST_SIZE, STEEL)
	for level in RACK_DECKS.size():
		_part(bay, "box", RACK_DECKS[level] - Vector3.UP * RACK_DECK_SIZE.y * 0.5, RACK_DECK_SIZE, [CORAL, TEAL][index] if selected_level == level else STEEL)
	_part(bay, "box", Vector3(0, 3.55, -2.85), Vector3(3.2, 0.67, 0.16), INK)
	return _label(bay, ["A  /  LOW", "B  /  HIGH"][index], Vector3(0, 3.55, -2.74), 0.0065)

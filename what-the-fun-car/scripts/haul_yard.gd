extends RefCounted

const Parts = preload("res://assets/cars/rally_bodywork.gd")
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


static func dock(bay: Node3D, index: int) -> void:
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
